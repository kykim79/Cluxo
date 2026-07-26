import Foundation
import CoreGraphics
import SwiftUI

// MARK: - CursorRuntimeState
//
// 마우스 위치, 가시성, 모션 시멘틱(클릭 펄스/드래그/글로우), 돋보기 런타임 상태.
// cursorPosition은 60Hz로 갱신되므로 이 객체를 보는 view만 그 빈도로 재평가됨.
// 설정(CursorSettings)이나 효과(EffectsState)와 분리되어 무관한 view 재계산을 피한다.
@MainActor
final class CursorRuntimeState: ObservableObject {
    // MARK: - Cursor Position & Visibility
    @Published var cursorPosition: CGPoint = .zero
    @Published var isCursorVisible: Bool = true

    // MARK: - Spotlight / Magnifier
    @Published var isSpotlightActive: Bool = false
    @Published var isMagnifierActive: Bool = false
    @Published var isInspectorActive: Bool = false  // ⌃⌥I 토글 — cursor 옆 시스템 좌표(Quartz) 라벨 표시
    @Published var isRadialMenuActive: Bool = false  // ⌃⌥Space hold — radial menu 표시 중
    @Published var radialMenuCenter: CGPoint = .zero  // hold 시작 시 cursor 위치 고정 (Cocoa)
    @Published var radialMenuSelectedSector: Int? = nil  // 0~7 강조된 sector, nil=dead zone(cancel)
    @Published var radialMenuSelectedSubItem: Int? = nil
    @Published var radialMenuSelectedSubSubItem: Int? = nil  // 3번째 ring(branch 자식). nil이면 subSub 미진입
    @Published var radialMenuDismissing: Bool = false  // 닫는 중 — wedge가 역순으로 사라진 뒤 실제 제거  // 서브 ring(≥150pt) 도달 시 활성, 메인 영역이면 nil
    @Published var isRadialMenuVisible: Bool = false  // 150ms hold 후만 true (marking mode — 빠른 release면 시각 안 띄우고 실행)
    @Published var radialMenuShowHelp: Bool = false  // 첫 5회 hold 동안만 메뉴 하단에 사용법 한 줄 표시
    @Published var radialMenuShowDesc: Bool = false  // 항목 위 dwell(0.6s) 시 하단에 항목 설명 표시 (선택 변경 시 false)
    @Published var magnifierImage: CGImage?
    // 위 magnifierImage가 캡처된 시점의 cursor 글로벌 좌표. 렌즈를 이 위치에 그려 이미지 내용과
    // 정확히 동기화한다(렌즈는 60Hz cursor, 이미지는 캡처 fps라 어긋나면 떨림으로 보임).
    @Published var magnifierImageCenter: CGPoint = .zero
    @Published var hasScreenRecordingPermission: Bool = false

    // MARK: - Motion Semantics
    @Published var ringClickScale: CGFloat = 1.0
    // 아래 두 채널은 "버튼 뗄 때" tilt 스타일 press 전용 — 누르는 동안 **유지**된다(클릭 scale pulse와 다른 lifecycle).
    // 방향 설정(clickReleaseTiltAxis)에 따라 한쪽만 활성(접미사 X/Y가 방향).
    @Published var ringClickTiltX: Double = 0       // 상하(X축) 여닫이 press — clickReleaseTiltAxis == .vertical
    @Published var ringClickTiltY: Double = 0       // 좌우(Y축) 여닫이 press — clickReleaseTiltAxis == .horizontal
    @Published var isDragging: Bool = false
    @Published var dragAngle: Double = 0
    @Published var dragVelocity: CGFloat = 0   // pt/s, EMA smoothed (#14 Speed Glow)
    @Published var dragOrigin: CGPoint? = nil  // 드래그 시작 위치 (Cocoa 글로벌, #17 Anchored Line)
    @Published var anchoredLineVisible: Bool = false  // #17 — 거리/시간 임계 만족 시만 true
    @Published var glowMultiplier: Double = 1.0

    // #17 — 거리/시간 임계로 자동 활성. 짧은 드래그(스크롤바 등)는 line 안 보임,
    // 의도적 긴 드래그(영역 강조)는 자연스럽게 표시.
    private static let anchoredLineDistanceThreshold: CGFloat = 100  // pt
    private static let anchoredLineTimeThreshold: TimeInterval = 1.0 // seconds
    private var anchoredLineTimer: Task<Void, Never>?

    // MARK: - Drag

    func startDrag(at origin: CGPoint) {
        dragAngle = 0
        dragOrigin = origin
        anchoredLineVisible = false
        // 시간 임계 — 1초 동안 드래그 계속되면 자동 fade in
        anchoredLineTimer?.cancel()
        anchoredLineTimer = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Self.anchoredLineTimeThreshold))
            guard let self, self.isDragging else { return }
            withAnimation(.easeOut(duration: 0.3)) {
                self.anchoredLineVisible = true
            }
        }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { isDragging = true }
    }

    /// 거리 임계 — handleMouseMove에서 매 update 시 호출. 100pt 초과 시 즉시 fade in.
    func checkAnchoredLineDistance(currentPos: CGPoint) {
        guard let origin = dragOrigin, !anchoredLineVisible else { return }
        let dx = currentPos.x - origin.x
        let dy = currentPos.y - origin.y
        if dx * dx + dy * dy > Self.anchoredLineDistanceThreshold * Self.anchoredLineDistanceThreshold {
            withAnimation(.easeOut(duration: 0.3)) {
                anchoredLineVisible = true
            }
        }
    }

    func updateDragAngle(_ newAngle: Double) {
        // 이전 각도의 wrapped 값과 비교해 차이를 (-π, π] 로 정규화한 뒤 누적
        // → atan2의 ±π 불연속점이 사라져 애니메이션이 항상 짧은 방향으로 이동
        let lastWrapped = atan2(sin(dragAngle), cos(dragAngle))
        var diff = newAngle - lastWrapped
        if diff > .pi  { diff -= 2 * .pi }
        if diff < -.pi { diff += 2 * .pi }
        dragAngle += diff
    }

    /// 새 raw velocity(pt/s)를 받아 EMA로 부드럽게 누적. 매 frame jitter 회피.
    func updateDragVelocity(_ rawVelocity: CGFloat) {
        // alpha=0.3 — 새 값 30%, 이전 값 70%. 빠른 변화는 흡수, 일정 속도엔 빠르게 수렴.
        dragVelocity = dragVelocity * 0.7 + rawVelocity * 0.3
    }

    func endDrag() {
        // 다음 드래그를 위해 (-π, π]로 정규화 후 0으로 리셋
        dragAngle = atan2(sin(dragAngle), cos(dragAngle))
        withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) { isDragging = false }
        dragAngle = 0
        withAnimation(.easeOut(duration: 0.3)) { dragVelocity = 0 }
        // anchored line fade out + timer 정리
        anchoredLineTimer?.cancel()
        anchoredLineTimer = nil
        withAnimation(.easeOut(duration: 0.3)) { anchoredLineVisible = false }
        // 0.3초 fade out 후 dragOrigin 클리어 (line fade out 시간과 일치)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            self?.dragOrigin = nil
        }

        // #15 Snap Back — 드래그 종료 순간 ring이 잠깐 expand 후 spring back.
        // 만족스러운 마이크로인터랙션 ("탁! 놓았다" 피드백). ringClickScale 재사용 (click과 겹치는
        // edge case는 드물고 동시 발생해도 visual 이상 X).
        withAnimation(.spring(response: 0.15, dampingFraction: 0.6)) {
            ringClickScale = 1.12
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(110))
            withAnimation(.spring(response: 0.5, dampingFraction: 0.4)) {
                self?.ringClickScale = 1.0
            }
        }
    }

    // MARK: - Radial Menu

    /// 라디얼 메뉴를 열 때 링을 **설정 그대로의 모습**으로 되돌린다.
    ///
    /// 라디얼은 링 설정(크기·색·투명도·모양)을 바꾸는 UI다. 그런데 메뉴를 열기 직전에 커서가
    /// 멈춰 있었다면 idle이 이미 발동해 링이 페이드 아웃되고(`isCursorVisible=false`) 글로우가
    /// 세져(1.7) 있을 수 있다. 그 상태로 메뉴를 열면 **설정을 바꿔도 링이 흐리거나 과장돼 보여**
    /// 변경 효과를 확인할 수 없다.
    ///
    /// 메뉴가 떠 있는 동안 idle이 다시 발동하지 않게 막는 건 `AppDelegate.scheduleIdleAndGlow`가
    /// 맡는다. 이 함수는 **열리는 순간의 잔여 idle 상태를 청소**하는 역할이다.
    func restoreRingForRadialMenu() {
        if !isCursorVisible { isCursorVisible = true }
        if glowMultiplier != 1.0 { glowMultiplier = 1.0 }
    }

    // MARK: - Click Pulse

    func triggerClickPulse(isDouble: Bool = false) {
        // 클릭 시 링이 살짝 수축했다 복귀하는 scale pulse만 낸다 — 위아래 틸트는 없다(2026-07-26 제거).
        let scaleTarget: CGFloat = isDouble ? 0.6 : 0.75
        withAnimation(.spring(response: 0.1, dampingFraction: 0.4)) {
            ringClickScale = scaleTarget
        }
        Task {
            try? await Task.sleep(for: .milliseconds(isDouble ? 160 : 130))
            withAnimation(.spring(response: 0.5, dampingFraction: 0.45)) {
                ringClickScale = 1.0
            }
        }
    }

    // MARK: - Click Press (mouse-up 클릭 효과 모드 — 커서 링 수축→확장 / 좌우 여닫이)
    //
    // "버튼 뗄 때 표시"(clickEffectOnRelease) 모드에서 press를 **커서 링 자체**로 표현한다.
    // 표현은 `clickReleaseStyle`로 **배타 택일**: 링 축소·확대(scale) 또는 좌우 여닫이 틸트(tilt).
    // triggerClickPulse는 일시적 수축→복귀지만, press는 **누르는 동안 변형을 유지**해야 하므로
    // 복귀 Task를 걸지 않고 목표값에 세팅해 둔다 — release/drag가 명시적으로 복귀시킨다.
    // idle은 이 세 채널(ringClickScale/ringClickTiltX/ringClickTiltY)을 건드리지 않으므로(글로우/가시성만
    // 변경), 유지 중 변형이 흔들리지 않는다.
    //
    // **좌우 버튼:** 좌클릭은 정방향, 우클릭은 **좌우 미러**(아래 mirror 순수 함수)로 구분한다. 설정
    // (스타일·강도·각도·방향)은 좌우 **공유**하고, 미러 변환만 다르다. `mirrored: Bool` 인자로 경로를 가른다.
    // 상태(`isRingPressed`)는 좌/우를 구분하지 않는 **단일 플래그(마지막 press 기준)** — 커서 링은 하나뿐이라
    // 동시에 한 변형만 표현 가능하고, 모든 release/cancel 경로가 rest(scale 1.0 / tilt 0°)로 수렴하므로
    // 좌우 동시 press 같은 희귀 인터리브에서도 최종 상태는 항상 rest다(엣지: 아래 각 메서드 주석 참조).
    private var isRingPressed = false

    // MARK: 좌우 미러 (우클릭)
    //
    // 우클릭 press-release는 좌클릭과 **좌우 미러**로 구분된다. 미러는 각 채널을 rest 기준으로 **반사**한다:
    //   - scale 채널: rest 1.0 기준 반사 `2 − s` — 좌=수축(0.85)/확장 pulse(1.12) ↔ 우=확대(1.15)/수축 pulse(0.88).
    //   - tilt 채널 : rest 0° 기준 반사 `−a` — 좌=한쪽으로 열림 ↔ 우=반대쪽으로 열림.
    // 반사는 rest를 고정점으로 하는 involution이라, 미러는 **어느 채널이 활성인지는 바꾸지 않고**(rest→rest 유지)
    // 값의 방향만 뒤집는다 → 배타 XOR 불변이 보존된다. 반사 기준점 1.0/0°는 rest(항등) 값이라 디자인 토큰이
    // 아니라 수학 상수다(새 시각 토큰 불필요 — 미러는 기존 토큰의 값을 반사할 뿐). 순수 함수라 unit test.

    /// scale 배율을 rest(1.0) 기준으로 반사한다. 수축(<1) ↔ 확대(>1)를 뒤집는다. rest 1.0은 고정점.
    nonisolated static func mirrorScale(_ s: CGFloat) -> CGFloat { 2 - s }

    /// tilt 각도를 rest(0°) 기준으로 반사한다(부호 반전 = 반대 방향 열림). rest 0°는 고정점.
    nonisolated static func mirrorAngle(_ a: Double) -> Double { -a }

    /// press 유지 목표(scale, tiltX, tiltY)를 통째로 미러 반사한다. 세 채널 각각 rest 기준 반사.
    /// rest (1.0, 0, 0)은 고정점, involution(두 번 적용하면 원상복귀), 활성 채널 수 불변(XOR 보존).
    nonisolated static func mirrorTargets(_ t: (scale: CGFloat, tiltX: Double, tiltY: Double))
        -> (scale: CGFloat, tiltX: Double, tiltY: Double) {
        (mirrorScale(t.scale), mirrorAngle(t.tiltX), mirrorAngle(t.tiltY))
    }

    /// scale 스타일 강도(0~1) → (수축 배율, 확대 정점 배율). 하나의 강도가 두 배율을 **함께 비례 조정**한다:
    /// 강도가 클수록 깊게 수축·크게 확장. 매핑은 **강도 0.5를 고정 앵커로 하는 piecewise 선형**이다 —
    /// 범위(`Tokens.ClickPress`의 Min/Anchor/Max 3점)를 넓혀도 강도 0.5가 항상 legacy(0.85 / 1.12)에
    /// 정확히 고정되도록 [0,0.5]·[0.5,1] 두 구간을 각각 보간한다. 강도는 clamp.
    /// - 강도 0.5 → (Anchor, Anchor) = legacy(0.85 / 1.12), 불변 앵커.
    /// - 강도 1.0 → (pressScaleMin=0.60 더 깊은 수축, releaseScaleMax=1.30 더 큰 확대).
    /// - 강도 0.0 → (pressScaleMax=0.95 얕은 수축, releaseScaleMin=1.06 약한 확대).
    /// 순수 함수라 unit test한다(앵커 정확 일치·강/약 끝·단조성·clamp).
    nonisolated static func scaleTargets(intensity: Double) -> (press: CGFloat, release: CGFloat) {
        let t = min(1, max(0, intensity))
        // [0,0.5]는 f=t/0.5, [0.5,1]은 f=(t-0.5)/0.5로 각 구간을 0~1로 정규화해 앵커를 seam으로 잇는다.
        func piecewise(low: CGFloat, anchor: CGFloat, high: CGFloat) -> CGFloat {
            if t <= 0.5 {
                return low + (anchor - low) * CGFloat(t / 0.5)          // 약 끝 → 앵커
            } else {
                return anchor + (high - anchor) * CGFloat((t - 0.5) / 0.5) // 앵커 → 강 끝
            }
        }
        // press: 강도 0(약)=Max(얕음) → 0.5=Anchor(0.85) → 1(강)=Min(깊음). 강도↑ 이면 배율↓.
        let press = piecewise(low: Tokens.ClickPress.pressScaleMax,
                              anchor: Tokens.ClickPress.pressScaleAnchor,
                              high: Tokens.ClickPress.pressScaleMin)
        // release: 강도 0(약)=Min → 0.5=Anchor(1.12) → 1(강)=Max(큼). 강도↑ 이면 배율↑.
        let release = piecewise(low: Tokens.ClickPress.releaseScaleMin,
                                anchor: Tokens.ClickPress.releaseScaleAnchor,
                                high: Tokens.ClickPress.releaseScaleMax)
        return (press, release)
    }

    /// press "유지 상태"의 세 채널(scale, 상하 tiltX, 좌우 tiltY) 목표값.
    /// **scale과 tilt는 배타** — 정확히 한 채널만 rest에서 벗어난다(rest: scale=1.0, tilt=0°). tilt일 때
    /// 방향(축)이 tiltX(상하)/tiltY(좌우) 중 어디에 각도를 넣을지 가른다(둘 중 하나는 항상 0). 순수 함수라 test.
    /// - scaleIntensity: scale 스타일 수축 배율 계산용(0~1).
    /// - tiltAngle: tilt 스타일 열림 각도(도).
    /// - tiltAxis: tilt 방향(horizontal=좌우 Y / vertical=상하 X).
    /// - mirrored: 우클릭(true)이면 결과를 좌우 미러 반사(scale는 1.0 기준, tilt는 부호 반전). 좌클릭은 false.
    ///   미러는 활성 채널을 안 바꾸고 값 방향만 뒤집으므로 배타 XOR 불변은 좌·우 모두 성립한다.
    nonisolated static func pressHoldTargets(
        style: CursorSettings.ClickReleaseStyle,
        scaleIntensity: Double,
        tiltAngle: Double,
        tiltAxis: CursorSettings.ClickReleaseTiltAxis,
        mirrored: Bool
    ) -> (scale: CGFloat, tiltX: Double, tiltY: Double) {
        let base: (scale: CGFloat, tiltX: Double, tiltY: Double)
        switch style {
        case .scale:
            base = (scaleTargets(intensity: scaleIntensity).press, 0, 0)
        case .tilt:
            switch tiltAxis {
            case .horizontal: base = (1.0, 0, tiltAngle)   // 좌우 = Y축
            case .vertical:   base = (1.0, tiltAngle, 0)   // 상하 = X축
            }
        }
        return mirrored ? mirrorTargets(base) : base
    }

    /// 누를 때(down) — 스타일·설정에 맞는 유지 변형을 걸어 **유지**한다. 세 채널을 모두 목표값으로 세팅하므로
    /// (활성 채널만 rest에서 벗어남) 이전에 다른 스타일/방향/버튼으로 눌렸던 잔여 변형도 함께 정리된다.
    /// - mirrored: 우클릭(true)이면 좌우 미러 유지(우 scale=확대>1, 우 tilt=반대방향). 좌클릭은 false.
    func beginRingPress(
        style: CursorSettings.ClickReleaseStyle,
        scaleIntensity: Double,
        tiltAngle: Double,
        tiltAxis: CursorSettings.ClickReleaseTiltAxis,
        mirrored: Bool
    ) {
        isRingPressed = true
        let target = Self.pressHoldTargets(
            style: style, scaleIntensity: scaleIntensity, tiltAngle: tiltAngle,
            tiltAxis: tiltAxis, mirrored: mirrored
        )
        // spring.drag(0.25) — 물리 적응. snap(0.1)은 너무 빨라 수축/열림 동작이 안 보인다.
        withAnimation(Tokens.Motion.drag) {
            ringClickScale = target.scale
            ringClickTiltX = target.tiltX
            ringClickTiltY = target.tiltY
        }
    }

    /// 뗄 때(up, 제자리 클릭) — 스타일에 맞게 마무리한다.
    /// - scale: 유지 상태에서 pulse(튕겨 나오듯) 후 1.0 복귀 (드래그 snap-back과 같은 패턴).
    ///   정점은 강도(scaleIntensity)로 결정 — 깊게 눌린 만큼 크게 튀어나온다. **좌=확장 pulse(>1),
    ///   우(mirrored)=수축 pulse(<1, 1.0 기준 반사)** — 우클릭은 눌러 부풀어 오른 링이 뗄 때 수축했다 복귀.
    /// - tilt : 열려 있던 문이 0°로 **닫히며** 복귀 (press-release 대칭 — pulse 없음). 축·미러 무관 두 채널을
    ///   0으로 정리(닫힘 목표는 좌우 공통 rest 0°라 미러가 무의미 — 열림 방향만 미러였고 닫힘은 같다).
    /// - mirrored: 우클릭(true)이면 scale pulse 정점을 1.0 기준 반사(확장↔수축). tilt엔 영향 없음(0으로 닫힘).
    func releaseRingPress(
        style: CursorSettings.ClickReleaseStyle,
        scaleIntensity: Double,
        mirrored: Bool
    ) {
        isRingPressed = false
        switch style {
        case .scale:
            let peak = Self.scaleTargets(intensity: scaleIntensity).release   // 좌: 확장 정점(>1)
            let release = mirrored ? Self.mirrorScale(peak) : peak            // 우: 1.0 기준 반사(수축 pulse<1)
            withAnimation(Tokens.Motion.bounce) {   // pulse overshoot (좌 확장 / 우 수축)
                ringClickScale = release
            }
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(110))
                withAnimation(Tokens.Motion.returnTo) {   // 원래 크기로 복귀
                    self?.ringClickScale = 1.0
                }
            }
        case .tilt:
            // 닫힘 — 열림과 **대칭**으로 복귀. 열림과 같은 spring.drag(0.25/0.7)라 문이 반대로
            // 튕겨 열리는 역-overshoot 없이 깔끔히 닫힌다(scale의 확장 pulse와 성격이 다름 — 대칭 여닫이).
            // 방향을 몰라도 되게 두 축 모두 0으로(활성 아니던 축은 이미 0이라 no-op).
            withAnimation(Tokens.Motion.drag) {
                ringClickTiltX = 0
                ringClickTiltY = 0
            }
        }
    }

    /// 드래그(deadband 초과) 또는 라디얼 소비 — 확장·스윙 없이 **조용히** rest로 복귀.
    /// 스타일·미러(좌/우) 무관 보편 정리라 세 채널을 모두 rest로(각각 no-op이면 그대로) — rest는 좌우 공통이라
    /// 미러 인자가 필요 없다. 눌린 상태가 아니면 no-op이라 mouse-down 즉시 모드·중복 호출에도 안전.
    func cancelRingPress() {
        guard isRingPressed else { return }
        isRingPressed = false
        withAnimation(Tokens.Motion.easeMedium) {   // 상태 전이(조용한 페이드)
            ringClickScale = 1.0
            ringClickTiltX = 0
            ringClickTiltY = 0
        }
    }
}
