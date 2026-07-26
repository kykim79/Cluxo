import AppKit
import Combine
import CoreGraphics
import SwiftUI

// MARK: - KeyboardHotkeyHandler
//
// 전역 키보드 단축키 핸들링:
//   ⌃⌥{S/M/K/1~6/0/=/-}  스포트라이트·돋보기·키스트로크·색상·줌 토글
//   ⌘⇧{3/4/5}            스크린샷 — 오버레이 일시 숨김 (관찰만, 통과시킴)
//   ⌘V                   클립보드 인디케이터 (관찰만, 통과시킴)
//   기타 ⌃·⌥·⌘ 조합        키스트로크 표시 (비밀번호 필드 제외, 관찰만, 통과시킴)
//
// 구현: NSEvent.addGlobalMonitorForEvents는 수동(passive) 모니터라 이벤트를
// 가로채지 못한다 → 예전엔 ⌃⌥M이 우리 핸들러와 동시에 포커스 앱에도 전달돼
// YouTube의 M(음소거)·숫자키(탐색) 등으로 새는 버그가 있었다.
// 그래서 마우스(MouseEventMonitor)와 같은 CGEventTap을 쓰되 .listenOnly가 아닌
// .defaultTap으로 만들어, 우리가 처리하는 ⌃⌥ 단축키는 nil을 반환해 삼킨다(consume).
// 나머지 키는 그대로 통과시켜 정상 타이핑/시스템 단축키에 영향 없음.
@MainActor
final class KeyboardHotkeyHandler {
    private weak var settings: CursorSettings?
    private weak var runtime: CursorRuntimeState?
    private weak var effects: EffectsState?
    private weak var keystrokeOverlay: KeystrokeOverlayState?
    weak var mouseMonitor: MouseEventMonitor?  // radial menu / 그리기 활성 동안 좌클릭 소비 제어
    weak var drawingState: DrawingState?       // ⌃⌥D 토글, ESC clear
    private let onScreenshotShortcut: () -> Void
    private let onMagnifierWithoutPermission: () -> Void

    // 백그라운드 tap 스레드 (마우스 tap과 동일한 격리 패턴)
    private nonisolated(unsafe) var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var selfPtr: UnsafeMutableRawPointer?
    private var tapThread: Thread?
    private var cancellables = Set<AnyCancellable>()

    // ⌃⌥ 조합일 때 "삼킬" keyCode 스냅샷. tap 콜백(백그라운드)이 동기로 읽어야 해서
    // nonisolated. 쓰기는 main(updateConsumableCodes)에서만, 키코드 변경은
    // 환경설정에서 드물게 발생 → 양호한 race.
    private nonisolated(unsafe) var consumableCodes: Set<Int64> = []
    // nonisolated mirror — CGEventTap이 backgroud thread에서 "menu 활성 중인가" 판단해 Space/ESC 소비.
    // main(open/commit/cancel)에서만 갱신. Bool 단일 read는 사실상 atomic이라 race tolerated.
    private nonisolated(unsafe) var radialMenuActiveFlag: Bool = false

    init(settings: CursorSettings,
         runtime: CursorRuntimeState,
         effects: EffectsState,
         keystrokeOverlay: KeystrokeOverlayState,
         onScreenshotShortcut: @escaping () -> Void,
         onMagnifierWithoutPermission: @escaping () -> Void)
    {
        self.settings = settings
        self.runtime = runtime
        self.effects = effects
        self.keystrokeOverlay = keystrokeOverlay
        self.onScreenshotShortcut = onScreenshotShortcut
        self.onMagnifierWithoutPermission = onMagnifierWithoutPermission

        updateConsumableCodes()
        // 환경설정에서 단축키 keyCode 바뀌면 소비 집합 갱신.
        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.updateConsumableCodes() }
            .store(in: &cancellables)
    }

    deinit {
        // deinit은 nonisolated — CF 객체만 정리 (main-actor 상태 미접근).
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let ptr = selfPtr {
            Unmanaged<KeyboardHotkeyHandler>.fromOpaque(ptr).release()
        }
    }

    /// ⌃⌥ 단축키로 우리가 처리(=삼킬) keyCode 집합. 고정 키 + 환경설정 가변 키.
    private func updateConsumableCodes() {
        guard let settings else { return }
        // 고정: 줌(24,27), 색상 1~6(18,19,20,21,23,22), 색상 7 흰(26), 색 순환(8=C), 모양 순환(4=H)
        var codes: Set<Int64> = [24, 27, 18, 19, 20, 21, 23, 22, 26, 8, 4]
        // 가변: 스포트라이트 / 키스트로크 / 돋보기 토글 / 인스펙터 / 라디얼 / 그리기 모드
        codes.insert(Int64(settings.spotlightKeyCode))
        codes.insert(Int64(settings.keystrokeShortcutKeyCode))
        codes.insert(Int64(settings.magnifierShortcutKeyCode))
        codes.insert(Int64(settings.inspectorKeyCode))
        codes.insert(Int64(settings.radialMenuKeyCode))
        codes.insert(Int64(settings.drawingKeyCode))
        consumableCodes = codes
    }

    func start() {
        guard AXIsProcessTrusted() else { return }
        guard eventTap == nil else { return }

        let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue) | (1 << CGEventType.flagsChanged.rawValue)

        let retained = Unmanaged.passRetained(self)
        selfPtr = retained.toOpaque()

        let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,   // .listenOnly가 아니라야 nil 반환으로 이벤트 소비 가능
            eventsOfInterest: mask,
            callback: { _, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let h = Unmanaged<KeyboardHotkeyHandler>.fromOpaque(refcon).takeUnretainedValue()

                switch type {
                case .tapDisabledByTimeout, .tapDisabledByUserInput:
                    // 시스템이 tap을 비활성화하면 즉시 재활성화 (마우스 tap과 동일)
                    if let tap = h.eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
                    return Unmanaged.passUnretained(event)

                case .keyDown:
                    let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
                    // ESC — Radial Menu 활성 중이면 cancel, 그리기 모드/도형 있으면 clear + exit (둘 다 modifier 무관)
                    if keyCode == 53 {
                        DispatchQueue.main.async { h.handleEscape() }
                    }
                    let f = event.flags
                    // ⌃·⌥ 둘 다 있고 ⌘·⇧는 없을 때만 우리 단축키 후보. (OptionSet == 대신 contains로 견고하게)
                    let isCtrlOptOnly = f.contains(.maskControl) && f.contains(.maskAlternate)
                        && !f.contains(.maskCommand) && !f.contains(.maskShift)
                    // 메뉴/그리기 활성 중에는 ESC 소비 (다른 앱에 누수 방지)
                    let drawingActive = h.mouseMonitor?.isDrawingModeActive ?? false
                    let escConsume = (h.radialMenuActiveFlag || drawingActive) && keyCode == 53
                    // 그리기 활성 중 Cmd+Z(6), `[`(33), `]`(30)을 underlying app으로 안 보냄
                    let cmdOnly = f.contains(.maskCommand) && !f.contains(.maskShift)
                        && !f.contains(.maskAlternate) && !f.contains(.maskControl)
                    let noMods = f.intersection([.maskCommand, .maskShift, .maskAlternate, .maskControl]).isEmpty
                    let drawingKeyConsume = drawingActive && (
                        (keyCode == 6 && cmdOnly) ||      // Cmd+Z
                        (keyCode == 33 && noMods) ||      // [
                        (keyCode == 30 && noMods)         // ]
                    )
                    let consume = (isCtrlOptOnly && h.consumableCodes.contains(keyCode))
                        || escConsume || drawingKeyConsume

                    // 실제 처리는 main에서. CGEvent는 async 동안 무효화될 수 있어 copy 후 전달.
                    if let snapshot = event.copy() {
                        DispatchQueue.main.async {
                            if let ns = NSEvent(cgEvent: snapshot) { h.handle(ns) }
                        }
                    }
                    // 우리 단축키면 삼켜서(nil) 포커스 앱(브라우저 등)으로 새지 않게 함.
                    return consume ? nil : Unmanaged.passUnretained(event)

                case .keyUp:
                    // Toggle 모드 — Space 떼는 시점엔 아무 작업 없음. commit은 다음 Space 누를 때.
                    return Unmanaged.passUnretained(event)

                case .flagsChanged:
                    // 그리기 모드 활성 시 toolbar에서 현재 모디파이어 기반 도구 강조 — 실시간 갱신
                    DispatchQueue.main.async { [weak h] in
                        guard let h, let drawing = h.drawingState, drawing.isDrawingModeActive else { return }
                        drawing.currentModifiers = NSEvent.modifierFlags
                    }
                    return Unmanaged.passUnretained(event)

                default:
                    return Unmanaged.passUnretained(event)
                }
            },
            userInfo: selfPtr
        )

        guard let tap else {
            retained.release()
            selfPtr = nil
            return
        }

        eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source

        // 메인 RunLoop과 격리된 전용 스레드 (마우스 tap과 동일 패턴)
        let thread = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            CFRunLoopRun()
        }
        thread.name = "Cluxo.KeyEventTap"
        thread.qualityOfService = .userInteractive
        thread.start()
        tapThread = thread
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let ptr = selfPtr {
            Unmanaged<KeyboardHotkeyHandler>.fromOpaque(ptr).release()
            selfPtr = nil
        }
        eventTap = nil
        runLoopSource = nil
        tapThread = nil
    }

    /// ESC keyDown 처리 — radial 우선, 없으면 그리기 clear + exit.
    func handleEscape() {
        if runtime?.isRadialMenuActive == true {
            cancelRadialMenuIfActive()
            return
        }
        if let drawing = drawingState, drawing.isDrawingModeActive || !drawing.shapes.isEmpty {
            drawing.clearAndExit()
            mouseMonitor?.isDrawingModeActive = false
            keystrokeOverlay?.showStatusNotification(valueText("✏️", "그리기", "clear"))
            return
        }
    }

    /// Radial Menu open — ⌃⌥, 또는 좌클릭 long-press(Tokens.Radial.longPressDuration)로 호출.
    /// 이미 활성이면 no-op. cursor 위치 기준 edge clamp 적용.
    func openRadialMenu() {
        guard let runtime, !runtime.isRadialMenuActive else { return }
        let raw = runtime.cursorPosition
        let safe = Tokens.Radial.edgeClamp
        let screen = NSScreen.screens.first(where: { $0.frame.contains(raw) }) ?? NSScreen.main
        let center: CGPoint
        if let frame = screen?.frame {
            center = CGPoint(
                x: max(frame.minX + safe, min(frame.maxX - safe, raw.x)),
                y: max(frame.minY + safe, min(frame.maxY - safe, raw.y))
            )
        } else {
            center = raw
        }
        runtime.isRadialMenuActive = true
        // 링 설정을 바꾸는 UI다 — 열기 직전 idle이 발동해 링이 페이드/글로우 과장된 상태였다면
        // 설정 그대로의 모습으로 되돌린다. 안 그러면 값을 바꿔도 변화를 못 본다.
        runtime.restoreRingForRadialMenu()
        runtime.radialMenuDismissing = false   // 닫는 중이었다면 취소(재열기)
        runtime.radialMenuCenter = center
        runtime.radialMenuSelectedSector = nil
        runtime.radialMenuSelectedSubItem = nil
        runtime.radialMenuSelectedSubSubItem = nil
        runtime.radialMenuShowDesc = false
        radialMenuActiveFlag = true
        mouseMonitor?.shouldConsumeLeftClick = true
        withAnimation(Tokens.Motion.easeMicro) { runtime.isRadialMenuVisible = true }
        let helpShown = UserDefaults.standard.integer(forKey: "radialMenuHelpShownCount")
        runtime.radialMenuShowHelp = helpShown < 5
        UserDefaults.standard.set(helpShown + 1, forKey: "radialMenuHelpShownCount")
    }

    /// Radial Menu cancel — ⌃⌥, 토글 close 또는 handleEscape에서 호출. 액션 실행 X.
    /// 입력은 즉시 차단하되, 시각은 wedge가 역순으로 빙 둘러 사라진 뒤 제거(dismissing 단계).
    func cancelRadialMenuIfActive() {
        guard let runtime, runtime.isRadialMenuActive else { return }
        runtime.isRadialMenuActive = false        // 입력 즉시 차단
        radialMenuActiveFlag = false
        mouseMonitor?.shouldConsumeLeftClick = false
        runtime.radialMenuShowHelp = false
        runtime.radialMenuShowDesc = false

        // 이미 닫는 중이면 중복 예약 안 함
        guard !runtime.radialMenuDismissing else { return }
        runtime.radialMenuDismissing = true       // RadialMenuView가 역순 fade-out 시작
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            guard let runtime = self?.runtime, runtime.radialMenuDismissing else { return }  // 재열렸으면 skip
            runtime.isRadialMenuVisible = false
            runtime.radialMenuDismissing = false
            runtime.radialMenuSelectedSector = nil
            runtime.radialMenuSelectedSubItem = nil
            runtime.radialMenuSelectedSubSubItem = nil
        }
    }

    /// Radial Menu 좌클릭 — sub 위에서 클릭 시 실행, dead zone에서 클릭 시 close.
    /// 일반 sub 실행은 메뉴 유지 (사용자가 여러 효과 연속 토글 가능).
    func handleRadialMenuClick() {
        guard let runtime, runtime.isRadialMenuActive else { return }
        // 선택 없음(중심 dead zone ✕ 또는 메뉴 바깥) 클릭 → 닫기. 둘 다 중심에 ✕가 보이므로 일관.
        // (바깥에서 ✕ 보고 클릭해도 안 닫혀 클릭 소비가 안 풀리던 버그 수정.)
        guard let sector = runtime.radialMenuSelectedSector else {
            cancelRadialMenuIfActive()
            return
        }
        // sub/subSub 위 클릭 → 실행, 메뉴 유지
        if let sub = runtime.radialMenuSelectedSubItem {
            if let subSub = runtime.radialMenuSelectedSubSubItem {
                executeRadialSubSubAction(sector: sector, sub: sub, subSub: subSub)   // 2단계: 자식 값
            } else if let item = CursorSettings.RadialMenuItem(rawValue: sector),
                      sub < item.subItems.count, item.subItems[sub].isBranch {
                return  // branch를 subSub 미진입 상태로 클릭 → 무효(더 drag해 자식 선택 유도, 메뉴 유지)
            } else {
                executeRadialSubAction(sector: sector, sub: sub)   // 1단계: leaf 즉시 실행
            }
        } else if let item = CursorSettings.RadialMenuItem(rawValue: sector), item.subCount == 0 {
            // 서브 없는 sector (현재 없음)만 메인 클릭으로 실행
            executeRadialMenuAction(sector)
        }
        // 메뉴는 유지 — 다음 sub 토글을 위해
    }


    // MARK: - 알림 텍스트 빌더
    //
    // 하단 상태 알림은 `[아이콘] [라벨] · [값/상태]` 단일 포맷(DESIGN.md). showStatusNotification은
    // plain String을 Text(변수)로 그리므로 SwiftUI 자동 번역이 안 걸린다 → 한글 토큰을 .loc로 명시 lookup.
    // 라벨(catalog 키)·켜짐/꺼짐은 lookup, 값(이미 번역된 .label·숫자·단위)은 그대로 합성.

    /// 켜짐/꺼짐 토글 알림.
    private func statusText(_ icon: String, _ label: String, on: Bool) -> String {
        "\(icon) \(label.loc) · \((on ? "켜짐" : "꺼짐").loc)"
    }

    /// 값 표시 알림 — value는 이미 번역됐거나(.label) 숫자/단위라 그대로 사용.
    private func valueText(_ icon: String, _ label: String, _ value: String) -> String {
        "\(icon) \(label.loc) · \(value)"
    }

    /// 서브 ring에서 떼면 호출 — 메인 액션 대신 sub 값으로 직접 설정. 알림 형식 통일: `[아이콘] [라벨] · [값/상태]`.
    /// 스포트라이트/돋보기/키 입력은 sub 0이 "토글" — 메인 release가 cancel이라 메뉴 안에서 켤 길 보장.
    private func executeRadialSubAction(sector: Int, sub: Int) {
        guard let runtime, let settings, let keystrokeOverlay else { return }
        switch sector {
        case 0:
            // spotlight: sub 0=토글(leaf). sub 1·2(반경/경계)는 branch → executeRadialSubSubAction.
            if sub == 0 {
                withAnimation(.easeInOut(duration: 0.35)) { runtime.isSpotlightActive.toggle() }
                keystrokeOverlay.showStatusNotification(statusText("🔦", "스포트라이트", on: runtime.isSpotlightActive))
            }
        case 1:
            // magnifier: sub 0=토글(leaf). sub 1·2(배율/크기)는 branch.
            if sub == 0 {
                runtime.isMagnifierActive.toggle()
                keystrokeOverlay.showStatusNotification(statusText("🔍", "돋보기", on: runtime.isMagnifierActive))
            }
        // case 3(ringSize→"링 외형")은 전부 branch라 leaf 클릭 경로로 안 옴 → executeRadialSubSubAction.
        case 4:
            let colors = CursorSettings.RingColor.allCases.filter { $0 != .custom }
            guard sub < colors.count else { return }
            settings.ringColor = colors[sub]
            keystrokeOverlay.showStatusNotification(valueText("🎨", "링 색", colors[sub].label))
        case 5:
            let shapes = CursorSettings.RingShape.allCases
            guard sub < shapes.count else { return }
            settings.ringShape = shapes[sub]
            keystrokeOverlay.showStatusNotification(valueText("⭕", "링 모양", shapes[sub].label))
        case 7:
            if sub == 0 {
                settings.isKeystrokeEnabled.toggle()
                keystrokeOverlay.showStatusNotification(statusText("⌨", "키 입력", on: settings.isKeystrokeEnabled))
            } else {
                let times: [Double] = [1, 2, 4, 8]
                let idx = sub - 1
                guard idx < times.count else { return }
                settings.keystrokeTimeout = times[idx]
                keystrokeOverlay.showStatusNotification(valueText("⌨", "키 입력 시간", "\(Int(times[idx]))\("초".loc)"))
            }
        case 2:  // 효과 그룹 — sub 0·2는 leaf 토글, sub 1(트레일)은 branch → executeRadialSubSubAction.
            switch sub {
            case 0:
                settings.isGlowEnabled.toggle()
                keystrokeOverlay.showStatusNotification(statusText("💡", "글로우", on: settings.isGlowEnabled))
            case 2:
                settings.isIdlePulseEnabled.toggle()
                keystrokeOverlay.showStatusNotification(statusText("💫", "정지펄스", on: settings.isIdlePulseEnabled))
            default: break
            }
        case 6:  // 좌표/각도 묶음 — 위치/방향 라벨 2종
            switch sub {
            case 0:
                runtime.isInspectorActive.toggle()
                keystrokeOverlay.showStatusNotification(statusText("📐", "좌표", on: runtime.isInspectorActive))
            case 1:
                settings.isDragAngleLabelEnabled.toggle()
                keystrokeOverlay.showStatusNotification(statusText("🧭", "드래그각도", on: settings.isDragAngleLabelEnabled))
            default: break
            }
        default: break
        }
    }

    /// 3번째 ring(branch sub의 자식) 실행 — 값 배열은 RadialMenuItem의 공유 상수 사용.
    // MARK: - 색 단축키 (⌃⌥1~7, ⌃⌥C)

    /// 색 단축키가 겨냥하는 현재 색. **그리기 모드 중에는 펜 색, 아니면 링 색.**
    /// 그리기 중 "색"은 당연히 펜 색이다 — 그렇지 않으면 ⌃⌥2를 눌렀을 때 펜은 그대로고
    /// 커서 링만 빨개져서 앞뒤가 안 맞는다.
    /// (라디얼 메뉴의 "링 색" sector는 라벨이 명시적이라 언제나 링 색을 바꾼다.)
    private var colorHotkeyTarget: CursorSettings.RingColor {
        guard let settings else { return .cyan }
        return isDrawingModeActive ? settings.drawingColor : settings.ringColor
    }

    private var isDrawingModeActive: Bool {
        drawingState?.isDrawingModeActive ?? false
    }

    private func applyColorHotkey(_ color: CursorSettings.RingColor) {
        guard let settings, let keystrokeOverlay else { return }
        if isDrawingModeActive {
            settings.drawingColor = color
            keystrokeOverlay.showStatusNotification(valueText("🎨", "그리기 색", color.label))
        } else {
            settings.ringColor = color
            keystrokeOverlay.showStatusNotification(valueText("🎨", "링 색", color.label))
        }
    }

    private func executeRadialSubSubAction(sector: Int, sub: Int, subSub: Int) {
        guard let settings, let keystrokeOverlay else { return }
        typealias Item = CursorSettings.RadialMenuItem
        switch sector {
        case 0:  // spotlight
            if sub == 1, subSub < Item.spotlightRadii.count {           // 반경
                settings.spotlightRadius = Item.spotlightRadii[subSub]
                keystrokeOverlay.showStatusNotification(valueText("🔦", "스포트라이트 반경", "\(Int(Item.spotlightRadii[subSub]))pt"))
            } else if sub == 2, subSub < Item.spotlightSoftnesses.count {  // 경계
                settings.spotlightEdgeSoftness = Item.spotlightSoftnesses[subSub]
                keystrokeOverlay.showStatusNotification(valueText("🔦", "스포트라이트 경계", "\(Int(Item.spotlightSoftnesses[subSub] * 100))%"))
            }
        case 1:  // magnifier
            if sub == 1, subSub < Item.magnifierZooms.count {           // 배율
                settings.magnifierZoom = Item.magnifierZooms[subSub]
                keystrokeOverlay.showStatusNotification(valueText("🔍", "돋보기 줌", "\(String(format: "%.1f", Item.magnifierZooms[subSub]))×"))
            } else if sub == 2, subSub < Item.magnifierSizes.count {      // 크기
                settings.magnifierSize = Item.magnifierSizes[subSub]
                keystrokeOverlay.showStatusNotification(valueText("🔍", "돋보기 크기", "\(Int(Item.magnifierSizes[subSub]))pt"))
            }
        case 2:  // 효과: sub 1 = 트레일 (none/cursor/comet 배타 선택)
            guard sub == 1 else { return }
            let modes = CursorSettings.TrailMode.allCases
            guard subSub < modes.count else { return }
            settings.trailMode = modes[subSub]
            keystrokeOverlay.showStatusNotification(valueText("💨", "트레일", modes[subSub].label))
        case 3:  // 링 외형: 크기 / 투명도 / 두께 / 스타일
            switch sub {
            case 0:
                let c = CursorSettings.RingSize.allCases
                guard subSub < c.count else { return }
                settings.ringSize = c[subSub]
                keystrokeOverlay.showStatusNotification(valueText("🔘", "링 크기", c[subSub].label))
            case 1:
                guard subSub < Item.ringOpacities.count else { return }
                settings.ringOpacity = Item.ringOpacities[subSub]
                keystrokeOverlay.showStatusNotification(valueText("🔘", "투명도", "\(Int(Item.ringOpacities[subSub] * 100))%"))
            case 2:
                let c = CursorSettings.BorderWeight.allCases
                guard subSub < c.count else { return }
                settings.borderWeight = c[subSub]
                keystrokeOverlay.showStatusNotification(valueText("🔲", "테두리 두께", c[subSub].label))
            case 3:
                let c = CursorSettings.RingFillStyle.allCases
                guard subSub < c.count else { return }
                settings.ringFillStyle = c[subSub]
                keystrokeOverlay.showStatusNotification(valueText("🔲", "채움 스타일", c[subSub].label))
            default: break
            }
        default: break
        }
    }

    /// sector index → action. 12시(0) → 시계방향 45°씩. 알림 형식 통일: `[아이콘] [라벨] · [값/상태]`.
    private func executeRadialMenuAction(_ sector: Int) {
        guard let runtime, let settings, let keystrokeOverlay else { return }
        switch sector {
        case 0:
            withAnimation(.easeInOut(duration: 0.35)) { runtime.isSpotlightActive.toggle() }
            keystrokeOverlay.showStatusNotification(statusText("🔦", "스포트라이트", on: runtime.isSpotlightActive))
        case 1:
            runtime.isMagnifierActive.toggle()
            keystrokeOverlay.showStatusNotification(statusText("🔍", "돋보기", on: runtime.isMagnifierActive))
        case 2:
            settings.isGlowEnabled.toggle()
            keystrokeOverlay.showStatusNotification(statusText("✨", "빛 효과", on: settings.isGlowEnabled))
        case 3:
            let cases = CursorSettings.RingSize.allCases
            let i = cases.firstIndex(of: settings.ringSize) ?? 0
            let next = cases[(i + 1) % cases.count]
            settings.ringSize = next
            keystrokeOverlay.showStatusNotification(valueText("🔘", "링 크기", next.label))
        case 4:
            let cases = CursorSettings.RingColor.allCases
            let i = cases.firstIndex(of: settings.ringColor) ?? 0
            let next = cases[(i + 1) % cases.count]
            settings.ringColor = next
            keystrokeOverlay.showStatusNotification(valueText("🎨", "링 색", next.label))
        case 5:
            let cases = CursorSettings.RingShape.allCases
            let i = cases.firstIndex(of: settings.ringShape) ?? 0
            let next = cases[(i + 1) % cases.count]
            settings.ringShape = next
            keystrokeOverlay.showStatusNotification(valueText("⭕", "링 모양", next.label))
        case 6:
            runtime.isInspectorActive.toggle()
            keystrokeOverlay.showStatusNotification(statusText("📐", "좌표 표시", on: runtime.isInspectorActive))
        case 7:
            settings.isKeystrokeEnabled.toggle()
            keystrokeOverlay.showStatusNotification(statusText("⌨", "키 입력", on: settings.isKeystrokeEnabled))
        default: break
        }
    }

    private func handle(_ event: NSEvent) {
        guard let settings, let runtime, let effects, let keystrokeOverlay else { return }
        let flags = event.modifierFlags.intersection([.control, .option, .command, .shift])

        // 그리기 모드 활성 중 단축키 — Cmd+Z(undo) / [/](두께 조절). 모드 활성일 때만 발동, 그 외엔 일반 앱으로 통과.
        if let drawing = drawingState, drawing.isDrawingModeActive {
            if event.keyCode == 6 && flags == [.command] {
                drawing.undoLastShape()
                keystrokeOverlay.showStatusNotification(valueText("✏️", "되돌리기", "\(drawing.shapes.count)\("개 남음".loc)"))
                return
            }
            if event.keyCode == 33 && flags.isEmpty {
                let w = drawing.decreaseLineWidth()
                keystrokeOverlay.showStatusNotification(valueText("✏️", "두께", "\(Int(w))pt"))
                return
            }
            if event.keyCode == 30 && flags.isEmpty {
                let w = drawing.increaseLineWidth()
                keystrokeOverlay.showStatusNotification(valueText("✏️", "두께", "\(Int(w))pt"))
                return
            }
        }

        // ⌃⌥ 단축키
        if flags == [.control, .option] {
            // ⌃⌥D — 그리기 모드 토글. 도형은 유지 (그린 후 모드 끄고 발표 진행 → 다시 켜서 추가)
            if event.keyCode == settings.drawingKeyCode {
                if let drawing = drawingState {
                    drawing.toggleMode()
                    mouseMonitor?.isDrawingModeActive = drawing.isDrawingModeActive
                    if drawing.isDrawingModeActive {
                        keystrokeOverlay.showStatusNotification(String(localized: "✏️ 그리기 · 켜짐 (Shift=직선 / Opt=화살표 / ESC=clear)"))
                    } else {
                        keystrokeOverlay.showStatusNotification(statusText("✏️", "그리기", on: false))
                    }
                }
                return
            }
            // 스포트라이트 토글
            if event.keyCode == settings.spotlightKeyCode {
                withAnimation(.easeInOut(duration: 0.35)) { runtime.isSpotlightActive.toggle() }
                keystrokeOverlay.showStatusNotification(String(localized: runtime.isSpotlightActive ? "🔦 스포트라이트 켜짐" : "🔦 스포트라이트 꺼짐"))
                return
            }
            // 키스트로크 표시 토글
            if event.keyCode == settings.keystrokeShortcutKeyCode {
                settings.isKeystrokeEnabled.toggle()
                keystrokeOverlay.showStatusNotification(String(localized: settings.isKeystrokeEnabled ? "⌨ 키스트로크 켜짐" : "⌨ 키스트로크 꺼짐"))
                return
            }
            // 돋보기 토글
            if event.keyCode == settings.magnifierShortcutKeyCode {
                if !runtime.hasScreenRecordingPermission {
                    onMagnifierWithoutPermission()
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        runtime.isMagnifierActive.toggle()
                    }
                }
                return
            }
            // 돋보기 줌 in/out — ⌃⌥= (24, "=") / ⌃⌥- (27, "-"). 0.5 step, clamp 1.5~4.0.
            // 돋보기 켜진 상태에서만 의미 있지만, 꺼진 상태에서 미리 조정도 허용.
            if event.keyCode == 24 || event.keyCode == 27 {
                let delta: Double = event.keyCode == 24 ? 0.5 : -0.5
                let newZoom = max(1.5, min(4.0, settings.magnifierZoom + delta))
                settings.magnifierZoom = newZoom
                keystrokeOverlay.showStatusNotification(String(format: String(localized: "magnifier_zoom_toast"), newZoom))
                return
            }
            // ⌃⌥1~7 색상 즉시 변경 — 1~6 + 7(흰). 숫자는 색 전용, 순환은 알파벳(⌃⌥C)으로 분리.
            // keyCode: 1=18, 2=19, 3=20, 4=21, 5=23, 6=22, 7=26
            let colorMap: [UInt16: CursorSettings.RingColor] = [
                18: .yellow, 19: .red, 20: .blue, 21: .green, 23: .cyan, 22: .purple, 26: .white
            ]
            if let color = colorMap[event.keyCode] {
                applyColorHotkey(color)
                return
            }
            // ⌃⌥C 다음 색상으로 순환 — 발표 중 빠른 색 변경용. "C" for Color cycle.
            // 숫자 키는 색 전용으로 유지 (1~7 색 + 향후 확장), 순환은 알파벳으로 분리.
            if event.keyCode == 8 {  // "C" key
                let cases = CursorSettings.RingColor.allCases.filter { $0 != .custom }
                let currentIndex = cases.firstIndex(of: colorHotkeyTarget) ?? 0
                applyColorHotkey(cases[(currentIndex + 1) % cases.count])
                return
            }
            // ⌃⌥, — Radial Menu 토글. 열기: 메뉴 등장 (메뉴 유지, 모디파이어 떼도 OK).
            // 실행: sub 위에서 좌클릭 (메뉴 유지 — 여러 효과 연속 토글 가능).
            // 닫기: ⌃⌥, 다시, 또는 ESC, 또는 dead zone(✕) 클릭.
            // 화면 가장자리 clamp — cursor가 모서리 가까이여서 메뉴가 잘리지 않도록 중심을 안쪽으로 보정.
            if event.keyCode == settings.radialMenuKeyCode {
                if runtime.isRadialMenuActive {
                    cancelRadialMenuIfActive()
                } else {
                    openRadialMenu()
                }
                return
            }
            // 화면 좌표 인스펙터 토글 — cursor 옆 (x, y) Quartz 좌표 라벨. (기본 ⌃⌥I, 재정의 가능)
            if event.keyCode == settings.inspectorKeyCode {
                runtime.isInspectorActive.toggle()
                keystrokeOverlay.showStatusNotification(String(localized: runtime.isInspectorActive ? "📐 좌표 인스펙터 켜짐" : "📐 좌표 인스펙터 꺼짐"))
                return
            }
            // ⌃⌥H 모양 순환 — 원형 → 둥근 사각형 → 마름모. "H" for sHape.
            // 숫자 7 자리는 흰색 단축키로 양도 (색 7개 1~7 연속).
            if event.keyCode == 4 {  // "H" key
                let cases = CursorSettings.RingShape.allCases
                let currentIndex = cases.firstIndex(of: settings.ringShape) ?? 0
                let next = cases[(currentIndex + 1) % cases.count]
                settings.ringShape = next
                let icon: String
                switch next {
                case .circle:   icon = "⭕"
                case .squircle: icon = "🟦"
                case .rhombus:  icon = "🔶"
                case .hexagon:  icon = "⬡"
                }
                keystrokeOverlay.showStatusNotification("\(icon) \(next.label)")
                return
            }
        }

        // ⌘⇧3/4/5 스크린샷 — 오버레이 일시 숨김 (시스템이 캡처해야 하므로 통과시킴)
        if flags == [.command, .shift] && [20, 21, 23].contains(event.keyCode) {
            onScreenshotShortcut()
        }

        // ⌘V 클립보드 인디케이터 (붙여넣기는 통과시킴)
        if flags == [.command] && event.keyCode == 9 {
            let pb = NSPasteboard.general
            let types = pb.types ?? []
            let emoji: String
            if types.contains(.tiff) || types.contains(.png)
                || types.contains(NSPasteboard.PasteboardType(rawValue: "public.image")) {
                emoji = "🖼"
            } else if types.contains(NSPasteboard.PasteboardType(rawValue: "public.file-url")) {
                emoji = "📁"
            } else if types.contains(NSPasteboard.PasteboardType(rawValue: "public.url")) {
                emoji = "🔗"
            } else if types.contains(.string) {
                emoji = "📝"
            } else {
                emoji = "📋"
            }
            effects.addClipboardEffect(at: runtime.cursorPosition, emoji: emoji)
        }

        // 키스트로크 표시 (단순 타이핑·패스워드 노출 방지를 위해 ⌃·⌥·⌘ 모디파이어 있을 때만)
        if settings.isKeystrokeEnabled && !Self.isPasswordFieldFocused() {
            let text = Self.formatKey(event)
            if !text.isEmpty {
                let timeout = settings.keystrokeTimeout
                keystrokeOverlay.showKeystroke(text, timeout: timeout)
            }
        }
    }

    // MARK: - Helpers

    private static func isPasswordFieldFocused() -> Bool {
        let system = AXUIElementCreateSystemWide()
        var focusedRef: AnyObject?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focused = focusedRef,
              CFGetTypeID(focused) == AXUIElementGetTypeID() else {
            return false
        }
        let element = focused as! AXUIElement
        var subroleRef: AnyObject?
        guard AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subroleRef) == .success,
              let subrole = subroleRef as? String else { return false }
        return subrole == "AXSecureTextField"
    }

    // internal access — Tests/KeyFormatTests.swift에서 검증
    static func formatKey(_ event: NSEvent) -> String {
        let flags = event.modifierFlags.intersection([.control, .option, .command, .shift])

        // ⌃·⌥·⌘ 없으면 표시 안 함 — 단순 타이핑·패스워드 노출 방지
        guard !flags.intersection([.control, .option, .command]).isEmpty else { return "" }

        var parts = ""
        if flags.contains(.control) { parts += "⌃" }
        if flags.contains(.option)  { parts += "⌥" }
        if flags.contains(.shift)   { parts += "⇧" }
        if flags.contains(.command) { parts += "⌘" }

        let special: [UInt16: String] = [
            36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋",
            117: "⌦", 123: "←", 124: "→", 125: "↓", 126: "↑",
            115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
            122: "F1", 120: "F2", 99: "F3", 118: "F4",
            96: "F5", 97: "F6", 98: "F7", 100: "F8",
            101: "F9", 109: "F10", 103: "F11", 111: "F12"
        ]

        let key = special[event.keyCode] ?? event.charactersIgnoringModifiers?.uppercased() ?? ""
        return key.isEmpty ? "" : parts + key
    }
}
