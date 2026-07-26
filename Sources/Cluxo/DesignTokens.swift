import SwiftUI
import AppKit

extension Color {
    /// WCAG 휘도 기준 — 밝은 색이면 검정 텍스트가 더 잘 보임.
    /// L = 0.299R + 0.587G + 0.114B (sRGB linear approx). > 0.6 = 밝은 색.
    /// 뱃지 숫자, toolbar 색 단축키 hint 등 색 위에 텍스트 얹는 모든 곳에서 사용.
    var needsDarkText: Bool {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? NSColor.gray
        let l = 0.299 * ns.redComponent + 0.587 * ns.greenComponent + 0.114 * ns.blueComponent
        return l > 0.6
    }
}

// MARK: - DesignTokens
//
// DESIGN.md의 토큰을 Swift 상수로 노출한다. UI에서 색·opacity·spacing·corner radius·motion·radial 거리를
// 하드코딩하지 말 것 — 시스템 일관성이 깨진다. 새 값이 필요하면 DESIGN.md에 토큰 먼저 추가하고 여기 반영.
//
// ringColor는 사용자가 PreferencesView에서 고르는 값이라 토큰화하지 않는다.
// 효과 view들은 `effectiveColor`를 inject받아 사용. (DESIGN.md "Color Rule — Active vs Passive")
enum Tokens {

    // MARK: Surface — 오버레이/패널 배경 (모두 검정 기반 반투명)

    /// **불투명도는 가독성 장치다.** 이 패널들은 임의의 바탕화면 위에 뜬다 — 뒤에 문서·코드처럼
    /// 글씨가 있으면 그게 회색으로 비쳐 메뉴 라벨과 섞인다. 검정 α로 덮으면 뒷배경의 명도 범위가
    /// `[0, 1-α]`로 **압축**되므로, α를 올리는 것은 대비를 높이는 동시에 뒷글씨를 눌러 없앤다:
    ///
    ///   α=0.55 → 뒷글씨가 [0, 0.45] 범위로 비침 — 중간 회색, 또렷하게 읽힘 (라벨과 경쟁)
    ///   α=0.85 → 뒷글씨가 [0, 0.15] 범위로 압축 — 거의 검정, 사실상 사라짐
    ///
    /// **텍스트를 얹는 surface는 0.78 이상**을 쓴다. 그 아래로 내리려면 blur 백드롭이 필요하다.
    enum Surface {
        /// 스포트라이트 dim 영역
        static let dim = Color.black.opacity(0.78)
        /// 키스트로크 알림·dwell 설명 등 일반 panel — 텍스트가 얹힌다
        static let panel = Color.black.opacity(0.85)
        /// radial menu 중앙 컨텍스트 capsule / wedge 외 약한 veil — 텍스트가 얹힌다
        static let veil = Color.black.opacity(0.78)
        /// 서브 wedge 비활성 배경 — **라벨 텍스트가 얹히는 최악 케이스**라 가장 진하게
        static let subtle = Color.black.opacity(0.85)
        /// 메인 wedge 비활성 배경 (아이콘만 — 텍스트 없음)
        static let mainIdle = Color.black.opacity(0.78)
    }

    // MARK: Stroke — 윤곽선/가이드

    enum Stroke {
        /// 비활성 wedge/arc 가이드선 — 존재만 알린다
        static let guideStrong = Color.white.opacity(0.30)
        static let guideMedium = Color.white.opacity(0.18)
        static let guideWeak   = Color.white.opacity(0.12)
        /// 텍스트 — 활성/비활성
        static let textActive  = Color.white.opacity(0.95)
        static let textMuted   = Color.white.opacity(0.60)
    }

    // MARK: Trail — 커서 트레일 / 코멧 테일 스트로크

    /// 트레일 한 구간의 굵기·글로우. 꼬리(t=0)에서 머리(t=1)로 갈수록 굵고 진해진다.
    /// 코어 스트로크 위에 3겹 글로우를 깔아 발광하는 느낌을 만든다 (바깥→안쪽 순으로 진해짐).
    ///
    ///   width:   core ────── +inner ────── +mid ────── +outer
    ///   opacity: alpha+boost   ×0.38        ×0.13       ×0.05
    struct TrailStroke {
        /// 꼬리 끝(t=0) 코어 굵기.
        let coreBase: CGFloat
        /// 머리(t=1)에서 코어 굵기에 더해지는 양. 실제 굵기 = coreBase + coreRange * t.
        let coreRange: CGFloat
        /// 코어 굵기에 더할 글로우 3겹의 폭 (안쪽 → 바깥).
        let glowWidths: (inner: CGFloat, mid: CGFloat, outer: CGFloat)
        /// 글로우 3겹의 alpha 배율 (안쪽 → 바깥).
        let glowOpacities: (inner: Double, mid: Double, outer: Double)
        /// 코어 스트로크의 alpha 가산 — 꼬리 끝도 완전히 투명하진 않게 한다.
        let coreOpacityBoost: Double

        func coreWidth(at t: Double) -> CGFloat { coreBase + coreRange * CGFloat(t) }

        /// 일반 커서 트레일 — 얇고 은은하다. 26개 샘플 슬라이딩 윈도우.
        static let cursor = TrailStroke(
            coreBase: 1.5, coreRange: 4.5,
            glowWidths: (inner: 4, mid: 11, outer: 22),
            glowOpacities: (inner: 0.38, mid: 0.13, outer: 0.05),
            coreOpacityBoost: 0.12
        )

        /// 코멧 테일 (#18) — 드래그 중에만. 더 굵고 진하다. 14개 샘플(더 짧은 streak).
        static let comet = TrailStroke(
            coreBase: 3.0, coreRange: 7.0,
            glowWidths: (inner: 6, mid: 14, outer: 28),
            glowOpacities: (inner: 0.55, mid: 0.20, outer: 0.08),
            coreOpacityBoost: 0.25
        )
    }

    // MARK: Tilt — 커서 링 3D 기울기 (rotation3DEffect)

    /// 링을 x축으로 기울여 "바닥에 누운 원"처럼 보이게 하는 3D 효과의 각도·원근 스케일.
    ///
    ///   totalTilt = warp(설정 ON이면 32°, OFF면 0°) + click(0° → 18°/28° → 0°)
    ///
    /// totalTilt가 (사실상) 0이면 rotation3DEffect를 적용하지 않는다 — 고스트 잔상 완화책.
    /// 가설·미해결 사항은 `RingTilt`(OverlayContentView.swift)와 DESIGN.md "Tilt" 참고.
    enum Tilt {
        /// 원근 왜곡 설정 ON일 때 링에 상시 적용되는 기울기. 클릭 틸트와 합산된다.
        static let warp: Double = 32
        /// 단일 클릭 시 순간 기울기 (젤리 피드백).
        static let click: Double = 18
        /// 더블클릭 — 단일보다 깊게 눌린 느낌.
        static let doubleClick: Double = 28
        /// rotation3DEffect의 원근 강도. 낮을수록 왜곡이 약하다(0 = 직교 투영).
        static let perspective: CGFloat = 0.3
        /// 3D 레이어를 켤 최소 각도. 스프링이 정확히 0.0에 안착한다는 보장이 없어서
        /// `!= 0` 정확 비교를 쓰면 1e-9 같은 잔여값에 눌러앉아 3D 레이어가 영구 승격될 수 있다.
        /// 0.01°는 육안으로 식별 불가하므로 모션 손실 없이 잘라낸다.
        static let activationEpsilon: Double = 0.01
    }

    // MARK: Motion — DESIGN.md 모션 토큰의 Swift Animation 매핑

    enum Motion {
        // Spring (물리 이벤트)
        /// 클릭 펄스 ring 축소
        static let snap     = Animation.spring(response: 0.10, dampingFraction: 0.40)
        /// snap-back (드래그 종료 ring expand 직전)
        static let bounce   = Animation.spring(response: 0.15, dampingFraction: 0.60)
        /// 클릭/snap-back 복귀
        static let returnTo = Animation.spring(response: 0.50, dampingFraction: 0.45)
        /// 드래그 시작 — ring 살짝 적응
        static let drag     = Animation.spring(response: 0.25, dampingFraction: 0.70)
        /// 드래그 종료 ring 복귀
        static let dragEnd  = Animation.spring(response: 0.45, dampingFraction: 0.55)
        /// radial 메뉴 wedge select / ringSize 즉시 반영
        static let select   = Animation.spring(response: 0.18, dampingFraction: 0.75)
        /// 일반 spring (legacy 0.3/0.7 호출부)
        static let shrink   = Animation.spring(response: 0.30, dampingFraction: 0.70)

        // Ease (페이드/상태 전이)
        /// radial menu marking-mode reveal
        static let easeMicro  = Animation.easeOut(duration: 0.12)
        /// arc 활성 강조 전환, 중앙 컨텍스트 변경
        static let easeShort  = Animation.easeOut(duration: 0.15)
        /// anchored line·키스트로크 페이드, dragVelocity 복귀
        static let easeMedium = Animation.easeOut(duration: 0.30)
        /// 스포트라이트·돋보기 ON/OFF 토글 (이 앱의 모션 상한)
        static let easeLong   = Animation.easeInOut(duration: 0.35)

        // Pure values — withAnimation 외 stateful onAppear에서 직접 duration이 필요할 때
        static let easeMicroDuration: Double = 0.12
        static let easeShortDuration: Double = 0.15
        static let easeMediumDuration: Double = 0.30
        static let easeLongDuration: Double = 0.35
    }

    // MARK: Radial — radial menu 거리 스케일

    enum Radial {
        /// dead zone — 안쪽이면 nil (cancel). 중심 컨텍스트 라벨 공간.
        static let deadRadius: CGFloat = 50
        /// 메인 영역 바깥 경계 — 여기까지 sector 자유 회전. 메인은 아이콘만이라 폭을 좁게(반경 압축).
        static let mainOuter: CGFloat = 102
        /// 서브 영역 바깥 경계 — sector lock 활성 (2번째 ring, sub 값). 메인이 좁아진 만큼 폭을 넉넉히.
        static let subOuter: CGFloat = 174
        /// 서브-서브 영역 바깥 경계 — branch sub 선택 후 더 drag하면 자식 값이 펼쳐지는 3번째 ring
        static let subSubOuter: CGFloat = 236
        /// 떼었을 때 이 이상 끌어야 액션 발화 (오발 방지)
        static let releaseSafety: CGFloat = 80
        /// 화면 가장자리에서 중심까지 최소 거리 (메뉴 잘림 방지)
        static let edgeClamp: CGFloat = 256
        /// 캔버스 전체 크기 (subSubOuter*2 + padding)
        static var canvasSize: CGFloat { subSubOuter * 2 + 40 }
        /// 좌클릭 hold로 라디얼 메뉴 열리는 시간 임계 — 일반 클릭과 구분되는 최소 시간
        static let longPressDuration: TimeInterval = 0.5
        /// hold 중 허용되는 cursor 이동 거리 — 초과 시 드래그로 간주, long-press cancel.
        /// 값은 `Interaction.dragDeadband`와 단일 출처를 공유한다(같은 물리 임계값 — 아래 참고).
        static let longPressDeadband: CGFloat = Interaction.dragDeadband
        /// 항목 위에 머무른(dwell) 지 이 시간이 지나면 하단에 설명 표시. 선택이 바뀌면 리셋.
        static let dwellDelay: TimeInterval = 0.6

        // 라벨 폭 — 영어 등 한글보다 긴 번역이 wedge를 벗어나지 않도록 wrap/축소시키는 최대 폭.
        // 초과하면 2줄 wrap + minimumScaleFactor로 축소 (labelScale).
        /// 메인 sector 라벨 최대 폭 (r=100, 45° wedge 안)
        static let mainLabelWidth: CGFloat = 88
        /// 서브 항목 라벨 최대 폭 (r=190 부채꼴, 인접 항목 겹침 방지)
        static let subLabelWidth: CGFloat = 84
        /// 서브-서브 항목 라벨 최대 폭 (3번째 ring 부채꼴)
        static let subSubLabelWidth: CGFloat = 76
        /// 중심 컨텍스트 라벨 최대 폭 (dead zone 지름 100pt 안)
        static let centerLabelWidth: CGFloat = 92
        /// dwell 설명 캡슐 최대 폭 — 한 줄 설명이 2~3줄로 wrap되되 메뉴 밖 화면을 넘지 않게.
        static let descWidth: CGFloat = 260
        /// 라벨이 폭을 넘을 때 허용하는 최소 축소 배율
        static let labelScale: CGFloat = 0.65

        // MARK: 강조색 — ringColor를 따르지 않는다 (고정 모노크롬)

        /// 라디얼 wedge 강조색. **ringColor와 무관하게 흰색 고정.**
        ///
        /// "모든 강조 색은 ringColor follow" 정책은 클릭 ripple·드래그·트레일 같은 **커서 효과**를
        /// 위한 것이다. 라디얼 메뉴는 UI 크롬이고, 크롬까지 사용자 색으로 물들이면 노랑·흰색·시안을
        /// 고른 순간 밝은 wedge 위에 흰 라벨이 얹혀 읽을 수 없게 된다. macOS 메뉴도 사용자
        /// 강조색을 따라 온통 물들지 않는다.
        static let accent = Color.white

        /// wedge 상태별 강조 tint. **어두운 바탕(`Surface.subtle`/`mainIdle`) 위에 얹는다** —
        /// 바탕 없이 반투명 tint만 그리면 흰 문서 위에서 옅어져 라벨이 묻힌다.
        ///
        ///   idle    : 바탕만 (어두움)            → 흰 라벨
        ///   branch  : + white 0.18 (어두움 유지) → 흰 라벨
        ///   current : + white 0.55 (밝아짐)      → **검정 라벨**
        ///   selected: + white 0.92 (거의 흼)     → **검정 라벨**
        ///
        /// 밝아지는 두 상태(current/selected)는 라벨을 뒤집어 대비를 확보한다. 강조색이 고정이라
        /// 뒤집는 조건도 고정 — `needsDarkText` 같은 런타임 판정이 필요 없다.
        enum Tint {
            /// hover/선택 중인 wedge — 가장 밝다.
            static let selected: Double = 0.92
            /// 현재 설정값인 wedge (선택 안 했어도 "지금 이거"를 알림).
            static let current: Double = 0.55
            /// branch sub — 펼칠 수 있음을 암시. 어두움을 유지해 흰 라벨을 쓴다.
            static let branch: Double = 0.18
        }

        /// tint가 밝은 wedge(current/selected)에 얹는 라벨 색. 흰 라벨은 여기서 보이지 않는다.
        static let labelOnLight = Color.black.opacity(0.88)
    }

    // MARK: Interaction — 클릭/드래그 등 포인터 제스처 판정 임계값 (시각값이 아닌 입력 임계)

    enum Interaction {
        /// press↔release 이동이 이 값 이하면 "제자리 클릭", 초과면 "드래그"로 본다.
        /// 라디얼 long-press cancel(`Radial.longPressDeadband`)과 mouse-up 클릭 효과의
        /// 클릭/드래그 구분이 같은 물리 임계값이라 단일 출처로 공유한다. 두 용도의 민감도를
        /// 나중에 분리해야 하면 그때 별도 토큰으로 쪼갠다(현재는 의도된 결합).
        static let dragDeadband: CGFloat = 5
    }

    // MARK: Radius — corner radius 스케일

    enum Radius {
        /// inline pill (드래그 각도/거리)
        static let sm: CGFloat = 4
        /// 작은 panel (인스펙터)
        static let md: CGFloat = 8
        /// 키스트로크 / 카드 (Capsule 대체)
        static let lg: CGFloat = 12
        /// 키스트로크 큰 카드 (현 기본값)
        static let xl: CGFloat = 16
    }

    // MARK: Spacing — base unit 4pt

    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    // MARK: Drawing — ⌃⌥D 그리기 도형 (펜·직선·화살표)

    enum Drawing {
        /// 기본 stroke 두께 — 발표 시 시청자 가시성 + 너무 굵지 않은 균형. [/] 키 조절 baseline.
        static let lineWidth: CGFloat = 4
        /// 두께 조절 단계 — [ ] 키로 순환. 5단계로 충분.
        static let lineWidthSteps: [CGFloat] = [2, 4, 6, 10, 14]
        /// 화살표 머리(arrowhead) 양 변 길이
        static let arrowHeadLength: CGFloat = 16
        /// 화살표 머리 양 변이 shaft에서 벌어지는 각도 (라디안). 30° = 일반적인 가독성 균형
        static let arrowHeadAngle: CGFloat = .pi / 6
        /// 형광펜 stroke 두께 — 영역 강조용. 일반 stroke의 6~7배.
        static let highlighterWidth: CGFloat = 25
        /// 형광펜 alpha — 본문이 비치는 투명도. accent color * 0.35.
        static let highlighterOpacity: Double = 0.35
        /// 번호 뱃지 원 반지름 (직경 32pt).
        static let badgeRadius: CGFloat = 16
        /// 번호 뱃지 외곽선 두께
        static let badgeBorderWidth: CGFloat = 2
        /// 번호 뱃지 텍스트 크기
        static let badgeFontSize: CGFloat = 14

        // MARK: Toolbar — 그리기 모드 좌측 하단 도구바 (v0.7.0)
        enum Toolbar {
            /// 외곽 padding (좌우/상하)
            static let padding: CGFloat = 16
            /// 모서리 radius
            static let cornerRadius: CGFloat = 14
            /// Divider 두께 / opacity
            static let dividerHeight: CGFloat = 48
            static let dividerOpacity: Double = 0.2
            /// 외곽 border opacity
            static let borderOpacity: Double = 0.18
            /// 도구 icon 원 지름 + glyph 크기 (primary visual weight)
            static let toolCircle: CGFloat = 36
            static let toolGlyph: CGFloat = 17
            /// 도구 라벨 / modifier hint 크기
            static let toolLabelSize: CGFloat = 12
            static let toolModifierSize: CGFloat = 10
            /// 두께/색 섹션 라벨 크기 (secondary)
            static let sectionLabelSize: CGFloat = 11
            static let sectionHintSize: CGFloat = 9
            /// Cheat sheet 크기 (tertiary)
            static let cheatSize: CGFloat = 9
            /// 색 dot 지름 + 클릭 영역 (둘 다 짝수 → selection ring 중심선 픽셀 정렬)
            static let colorDot: CGFloat = 16
            static let colorHitArea: CGFloat = 24
            /// 두께 dot 클릭 영역 (실제 dot 크기는 width 비례 4~12pt)
            static let thicknessHitArea: CGFloat = 24
            /// Drag handle dot 크기 / 간격
            static let dragHandleDot: CGFloat = 3
            static let dragHandleDotSpacing: CGFloat = 4
            /// 반응형 임계 — screen 너비 미만이면 cheat sheet 숨김
            static let cheatSheetHideBelow: CGFloat = 1200
            /// 첫 N회 drawing mode 켤 때 onboarding capsule 표시 (B redesign 후 정보량 늘어 5회)
            static let onboardingShowCount: Int = 5
            /// Onboarding capsule 표시 지속 시간 (초). 정보량 늘어 6초.
            static let onboardingDuration: TimeInterval = 6.0
            /// 선택 표시 ring 두께 — 도구/색/두께 모두 통일 (modern consistency).
            static let selectionRingWidth: CGFloat = 2.0
            /// 도구 그룹과 두께/색 그룹 사이 간격 — divider 대신 spacing으로 group 분리 (Sketch/Figma 패턴).
            static let groupSpacing: CGFloat = 18
        }
    }

    // MARK: Text — 시스템 폰트 역할별 토큰

    enum Text {
        /// radial menu 메인 sector 라벨용 큰 icon glyph
        static let icon       = Font.system(size: 28)
        /// 중앙 컨텍스트 icon (sector 활성 시)
        static let iconCenter = Font.system(size: 22)
        /// radial menu 메인 라벨, 키스트로크 메인
        static let label      = Font.system(size: 13, weight: .semibold)
        /// 중앙 컨텍스트 sector 라벨
        static let labelTiny  = Font.system(size: 9, weight: .semibold)
        /// radial menu sub item, 중앙 컨텍스트 현재값
        static let caption    = Font.system(size: 11, weight: .medium)
        /// radial menu 메인 wedge 안 라벨 (icon 아래)
        static let captionSmall = Font.system(size: 10, weight: .semibold)
        /// 헬프 텍스트
        static let hint       = Font.system(size: 10, weight: .medium)
        /// 인스펙터 좌표
        static let mono       = Font.system(size: 11, weight: .semibold, design: .monospaced)
    }
}
