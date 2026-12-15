import CoreGraphics
import Foundation
import AppKit

class MouseEventMonitor {
    var onMouseMove: ((CGPoint) -> Void)?
    var onLeftClick: ((CGPoint, Bool) -> Void)?   // (position, isDouble)
    /// Background thread에서 호출 — radial menu 활성 중에만 true 리턴해 좌클릭을 소비.
    /// main에서 갱신 (한 워드 Bool read), 단일 Bool라 race tolerated.
    nonisolated(unsafe) var shouldConsumeLeftClick: Bool = false
    /// ⌃⌥D 그리기 모드 — leftMouseDown/Dragged/Up 전부 소비 + 그리기 콜백으로 라우팅.
    nonisolated(unsafe) var isDrawingModeActive: Bool = false
    var onDrawingDrag: ((CGPoint) -> Void)?      // leftMouseDragged in drawing mode (Quartz 좌표)
    var onDrawingRelease: ((CGPoint) -> Void)?   // leftMouseUp in drawing mode
    /// 클릭 파동을 mouse-up(버튼 뗄 때) 시점에 낼지 — false(기본)면 mouseDown 즉시 발화.
    /// true면 down에서 press를 기록해두고 up에서 드래그(=deadband 초과 이동)가 아닐 때만 발화한다.
    /// main에서 갱신 (한 워드 Bool read), 단일 Bool라 race tolerated.
    nonisolated(unsafe) var clickEffectOnRelease: Bool = false
    /// mouse-up 클릭 효과 모드 — 누름 시작(down) 알림. 눌림 인디케이터 표시용.
    /// down에서 발화(그리기/라디얼 미활성일 때만), up의 파동 또는 드래그 취소로 종료된다.
    var onLeftPressBegin: ((CGPoint) -> Void)?      // press 시작 위치 (Quartz 좌표)
    /// press가 파동 없이 끝날 때 — deadband 초과 드래그(취소) 또는 라디얼이 클릭을 소비. 인디케이터 정리용.
    var onLeftPressCancel: (() -> Void)?
    var onRightClick: ((CGPoint) -> Void)?
    /// 우클릭 mouse-up 클릭 효과 모드 — 누름 시작(down) 알림. 좌클릭 onLeftPressBegin의 우클릭 대칭.
    /// down에서 발화(release 모드 + 비그리기 + 비라디얼일 때만), up의 릴리스 또는 드래그 취소로 종료된다.
    var onRightPressBegin: ((CGPoint) -> Void)?   // 우클릭 press 시작 위치 (Quartz 좌표)
    /// 우클릭을 제자리로 뗌 — 좌우 미러 press-release 릴리스(확장↔수축 반사 pulse / 반대방향 닫힘).
    /// 좌클릭은 release를 onLeftClick으로 재사용하지만, onRightClick은 **즉시 파동 전용**이고 onLeftClick 같은
    /// 모달 가드(라디얼/그리기 early-return)가 없어, 그리기/라디얼 fallback의 즉시 파동과 릴리스를 섞으면
    /// releaseRingPress가 오발화된다 → 우클릭 릴리스는 **별도 콜백**으로 분리한다.
    var onRightPressRelease: ((CGPoint) -> Void)?
    /// 우클릭 press가 릴리스 없이 끝날 때 — deadband 초과 드래그(취소) 또는 라디얼 소비. 링 복귀용.
    var onRightPressCancel: (() -> Void)?
    var onMiddleClick: ((CGPoint) -> Void)?       // 휠 클릭 (button 2)
    var onShake: ((CGPoint) -> Void)?
    var onScroll: ((CGPoint, Bool, Bool, CGFloat) -> Void)? // (position, isPositive, isVertical, magnitude)
    var onDragStart: ((CGPoint) -> Void)?  // 시작 위치 (Quartz 좌표, AppDelegate가 Cocoa로 변환)
    var onDragAngle: ((Double, CGFloat) -> Void)?  // (angle in radians, velocity in pt/s)
    var onDragEnd: (() -> Void)?

    /// 좌클릭 hold (Tokens.Radial.longPressDuration) 시 fire — 라디얼 메뉴 트리거.
    /// 마우스 hold / 트랙패드 long touch 모두 같은 left mouse 이벤트라 단일 메커니즘으로 처리.
    var onLongPress: ((CGPoint) -> Void)?

    /// 라디얼 메뉴 활성 중 잡아 끌어 메뉴 중심을 이동 — delta(Quartz 좌표 이동량)를 전달.
    var onRadialMenuDrag: ((CGPoint) -> Void)?
    // 라디얼 메뉴 grab 추적 — 활성 중 leftMouseDown으로 grab, deadband 초과 이동이면 drag(이동),
    // 그 이하로 release면 click(실행/닫기)으로 판정.
    private var radialGrabbing = false
    private var radialPressStart: CGPoint = .zero
    private var radialLastDrag: CGPoint = .zero
    private var radialDidDrag = false

    // long press 추적 — mouseDown 시 timer 시작, deadband 초과 이동 또는 mouseUp 시 cancel.
    private var longPressWorkItem: DispatchWorkItem?
    private var longPressStartPos: CGPoint = .zero
    /// 상위 코드에서 라디얼 메뉴 / 그리기 모드 활성 여부 (background에서 읽음, main에서 갱신).
    /// 활성 시 long press timer 시작 안 함 (중복 트리거/모드 충돌 방지).
    private var canStartLongPress: Bool { !shouldConsumeLeftClick && !isDrawingModeActive }

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var selfPtr: UnsafeMutableRawPointer?
    private var tapThread: Thread?

    // 흔들기 감지 — 알고리즘은 ShakeState.swift에 추출(테스트 가능).
    private var shakeState = ShakeState()

    /// 흔들기 감지 민감도(방향 전환 횟수) — AppDelegate가 설정값으로 주입. 적을수록 민감.
    var shakeRequiredDirChanges: Int = 5 {
        didSet { shakeState.requiredDirChanges = shakeRequiredDirChanges }
    }

    // 스크롤 디바운스
    private var lastScrollTime: TimeInterval = 0
    private var lastScrollKey: String = ""

    // 드래그 상태
    private var inDrag: Bool = false
    private var lastDragPos: CGPoint = .zero
    private var lastDragTime: TimeInterval = 0

    // mouse-up 클릭 효과 모드 — leftMouseDown에서 press 정보를 담아뒀다가 leftMouseUp에서
    // 드래그 여부(down↔up 이동거리)로 발화/생략을 판정한다. (기본 mouse-down 모드에선 미사용.)
    private var leftPressPending = false
    private var leftPressStart: CGPoint = .zero
    private var leftPressWasDouble = false

    // 우클릭 mouse-up 클릭 효과 — 좌클릭(leftPress*)의 대칭. down에서 press를 기록해뒀다가
    // rightMouseUp에서 드래그 여부(down↔up 이동거리)로 릴리스/취소를 판정한다.
    // (더블 우클릭은 이 앱에서 시각 구분이 없어 isDouble을 추적하지 않는다 — onRightClick도 무-double.)
    private var rightPressPending = false
    private var rightPressStart: CGPoint = .zero

    /// 클릭이냐 드래그냐 — press(down)와 release(up) 좌표의 이동거리가 deadband 이하면 클릭(true),
    /// 초과면 드래그(false). mouse-up 클릭 효과 모드에서 제자리 클릭만 강조하고 드래그는 생략하기 위한 판정.
    /// 두 점은 같은 좌표계여야 한다(호출부는 Quartz `event.location`를 그대로 넘긴다) — 거리만 쓰므로 원점 무관.
    static func isStationaryClick(from press: CGPoint, to release: CGPoint, deadband: CGFloat) -> Bool {
        let dx = release.x - press.x
        let dy = release.y - press.y
        return (dx * dx + dy * dy) <= (deadband * deadband)
    }

    /// mouse-up 클릭 효과 모드에서 버튼을 뗀(up) 순간의 처리 결과.
    enum LeftPressOutcome: Equatable {
        case ripple   // 제자리 클릭 — 파동으로 이어받는다(onLeftClick)
        case cancel   // 파동 없이 인디케이터만 정리(드래그 또는 라디얼 소비)
        case none     // 처리할 press 없음(즉시 모드 등)
    }

    /// 뗄 때(up) press 상태로 결과를 판정하는 순수 함수 — 이벤트탭 분기의 상태 머신을 테스트 가능하게 뽑음.
    /// - pending: down에서 press를 기록했는가.
    /// - stationary: press↔up 이동이 deadband 이하인가(제자리 = `isStationaryClick` 결과).
    /// - radialActive: 라디얼 메뉴가 좌클릭을 소비 중인가(long-press로 열렸을 수 있음).
    ///
    /// 규칙: press가 없으면 none. 라디얼이 소비 중이면 메뉴가 클릭을 가져가므로 효과 없이 cancel.
    /// 그 외 제자리면 ripple(제자리 클릭 발화 — mouse-up 모드에선 커서 링 확장 pulse로 표현),
    /// 이동(드래그)이면 cancel — 순수 클릭만 강조하고 드래그는 생략. (case명 .ripple은 트리거 식별자로 유지.)
    static func pressUpOutcome(pending: Bool, stationary: Bool, radialActive: Bool) -> LeftPressOutcome {
        guard pending else { return .none }
        if radialActive { return .cancel }
        return stationary ? .ripple : .cancel
    }


    func start() {
        guard AXIsProcessTrusted() else { return }
        guard eventTap == nil else { return }

        // 관심 이벤트 — 한 줄 OR 체인은 untyped `1` 리터럴 추론이 -O(릴리스 WMO)에서 타입체크
        // 타임아웃을 일으켜, 배열 + reduce로 표현식을 쪼갠다.
        let monitoredTypes: [CGEventType] = [
            .mouseMoved,
            .leftMouseDown,
            .leftMouseUp,
            .rightMouseDown,
            .rightMouseUp,         // 우클릭 press-release(mouse-up 모드) — down↔up 이동으로 제자리/드래그 판정
            .otherMouseDown,       // 휠 클릭(button 2) 및 나머지
            .leftMouseDragged,
            .rightMouseDragged,    // 오른쪽 버튼 드래그 — 링이 따라가도록 위치 추적
            .otherMouseDragged,    // 가운데(휠) 버튼 드래그 — 링이 따라가도록 위치 추적
            .scrollWheel,
        ]
        let mask: CGEventMask = monitoredTypes.reduce(0) { $0 | (1 << $1.rawValue) }

        let retained = Unmanaged.passRetained(self)
        selfPtr = retained.toOpaque()

        let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,  // 평소 consume 안 함. radial menu 활성 중 leftMouseDown만 소비.
            eventsOfInterest: mask,
            callback: { _, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let m = Unmanaged<MouseEventMonitor>.fromOpaque(refcon).takeUnretainedValue()

                let loc = event.location
                switch type {
                case .tapDisabledByTimeout, .tapDisabledByUserInput:
                    // 시스템이 메인 스레드 과부하로 tap을 비활성화하면 즉시 재활성화
                    if let tap = m.eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
                    return Unmanaged.passUnretained(event)

                case .mouseMoved:
                    m.processMove(loc)
                    DispatchQueue.main.async { m.onMouseMove?(loc) }

                case .leftMouseDragged:
                    // 라디얼 메뉴를 잡아 끄는 중 — 메뉴 중심 이동. grab은 leftMouseDown(⌃⌥,로 연 경우)에서만 시작.
                    // 좌클릭 long-press로 연 경우는 down 시점에 radial이 꺼져 있어 grab되지 않음 → hold-drag는 sector 선택 유지.
                    if m.radialGrabbing {
                        let pdx = loc.x - m.radialPressStart.x
                        let pdy = loc.y - m.radialPressStart.y
                        let db = Tokens.Radial.longPressDeadband
                        if !m.radialDidDrag && (pdx * pdx + pdy * pdy) > (db * db) {
                            m.radialDidDrag = true
                        }
                        if m.radialDidDrag {
                            let ddx = loc.x - m.radialLastDrag.x
                            let ddy = loc.y - m.radialLastDrag.y
                            DispatchQueue.main.async {
                                m.onRadialMenuDrag?(CGPoint(x: ddx, y: ddy))   // 중심 이동
                                m.onMouseMove?(loc)                            // cursor 위치 갱신(선택은 center 따라 유지)
                            }
                        }
                        m.radialLastDrag = loc
                        return nil
                    }
                    m.processMove(loc)
                    DispatchQueue.main.async { m.onMouseMove?(loc) }
                    // mouse-up 클릭 효과 모드 — press 중 deadband 초과 이동이면 드래그로 보고 링 수축을 취소(복귀).
                    // 파동/확장 pulse는 내지 않는다(제자리 클릭만 강조). up의 판정과 같은 임계값(Interaction.dragDeadband)을 쓴다.
                    if m.leftPressPending
                        && !MouseEventMonitor.isStationaryClick(from: m.leftPressStart, to: loc,
                                                                deadband: Tokens.Interaction.dragDeadband) {
                        m.leftPressPending = false
                        DispatchQueue.main.async { m.onLeftPressCancel?() }
                    }
                    // Long-press deadband 초과 이동 → 드래그로 간주, timer cancel (라디얼 트리거 안 함)
                    if let work = m.longPressWorkItem {
                        let dx = loc.x - m.longPressStartPos.x
                        let dy = loc.y - m.longPressStartPos.y
                        if (dx * dx + dy * dy) > (Tokens.Radial.longPressDeadband * Tokens.Radial.longPressDeadband) {
                            work.cancel()
                            m.longPressWorkItem = nil
                        }
                    }
                    // 그리기 모드 — 드래그 위치를 그리기 콜백으로 라우팅 + underlying 차단
                    if m.isDrawingModeActive {
                        DispatchQueue.main.async { m.onDrawingDrag?(loc) }
                        return nil
                    }
                    let now = Date().timeIntervalSinceReferenceDate
                    if !m.inDrag {
                        m.inDrag = true
                        m.lastDragPos = loc
                        m.lastDragTime = now
                        DispatchQueue.main.async { m.onDragStart?(loc) }
                    } else {
                        let dx = loc.x - m.lastDragPos.x
                        let dy = loc.y - m.lastDragPos.y
                        if abs(dx) > 2 || abs(dy) > 2 {
                            let dt = now - m.lastDragTime
                            let dist = sqrt(dx * dx + dy * dy)
                            let velocity: CGFloat = dt > 0.001 ? dist / CGFloat(dt) : 0
                            let angle = atan2(dy, dx)
                            m.lastDragPos = loc
                            m.lastDragTime = now
                            DispatchQueue.main.async { m.onDragAngle?(angle, velocity) }
                        }
                    }

                case .leftMouseDown:
                    m.inDrag = false
                    let clickState = event.getIntegerValueField(.mouseEventClickState)
                    let isDouble = clickState >= 2
                    // 라디얼 메뉴 활성: 잡아 옮길 수 있게 click 판정을 up으로 미룸(down은 grab 시작만).
                    if m.shouldConsumeLeftClick {
                        m.radialGrabbing = true
                        m.radialPressStart = loc
                        m.radialLastDrag = loc
                        m.radialDidDrag = false
                        return nil
                    }
                    // 클릭 효과 발생 시점 분기:
                    //  - mouse-down 모드(기본): 지금 즉시 발화.
                    //  - mouse-up 모드: press만 기록하고 leftMouseUp에서 드래그가 아니면 그때 발화.
                    // 그리기 모드는 down에서 hit-test/도형 시작이 일어나야 하므로 항상 즉시 발화한다
                    // (onLeftClick 핸들러가 drawing 분기를 자체 처리 — 여기서 미루면 그리기가 멈춘다).
                    if m.clickEffectOnRelease && !m.isDrawingModeActive {
                        m.leftPressPending = true
                        m.leftPressStart = loc
                        m.leftPressWasDouble = isDouble
                        // 커서 링 수축 시작 — 뗄 때 제자리면 확장 pulse, 드래그면 조용히 복귀.
                        DispatchQueue.main.async { m.onLeftPressBegin?(loc) }
                    } else {
                        DispatchQueue.main.async { m.onLeftClick?(loc, isDouble) }
                    }
                    // Long-press 트리거 — 라디얼 메뉴 미활성 + 그리기 미활성일 때만 timer 시작
                    if m.canStartLongPress {
                        m.longPressStartPos = loc
                        let work = DispatchWorkItem { [weak m] in
                            guard let m else { return }
                            m.longPressWorkItem = nil
                            // canStartLongPress는 main에서 갱신되므로 fire 시점에 다시 확인 (race 안전망)
                            if m.canStartLongPress {
                                m.onLongPress?(m.longPressStartPos)
                            }
                        }
                        m.longPressWorkItem = work
                        DispatchQueue.main.asyncAfter(deadline: .now() + Tokens.Radial.longPressDuration, execute: work)
                    }
                    // Radial menu 또는 그리기 모드 활성 중에는 underlying app으로 click 전달 안 함
                    if m.shouldConsumeLeftClick || m.isDrawingModeActive {
                        return nil
                    }

                case .leftMouseUp:
                    // 라디얼 메뉴 grab 종료 — drag였으면 이동만(클릭 무시), 제자리였으면 click(실행/닫기).
                    if m.radialGrabbing {
                        m.radialGrabbing = false
                        if !m.radialDidDrag {
                            DispatchQueue.main.async { m.onLeftClick?(m.radialPressStart, false) }
                        }
                        return nil
                    }
                    // mouse-up 클릭 효과 모드 — down에서 미뤄둔 클릭을 여기서 판정해 발화한다.
                    // 제자리(deadband 이하)면 클릭으로 보고 발화, 드래그면 생략(순수 클릭만 강조).
                    // radial 활성 시(long-press로 열렸을 수 있음)엔 발화 안 함 — 메뉴 클릭으로 오라우팅 방지.
                    // double 여부는 down에서 기록한 값을 그대로 쓴다(up 이벤트의 clickState는 신뢰 애매).
                    if m.leftPressPending {
                        m.leftPressPending = false
                        let stationary = MouseEventMonitor.isStationaryClick(
                            from: m.leftPressStart, to: loc, deadband: Tokens.Interaction.dragDeadband)
                        switch MouseEventMonitor.pressUpOutcome(pending: true, stationary: stationary,
                                                               radialActive: m.shouldConsumeLeftClick) {
                        case .ripple:
                            // 제자리 클릭 — onLeftClick 핸들러가 커서 링 확장 pulse로 이어받는다(mouse-up 모드).
                            // (enum case명 .ripple은 순수함수·테스트 호환을 위해 유지 — 실제 매체는 커서 링.)
                            let wasDouble = m.leftPressWasDouble
                            DispatchQueue.main.async { m.onLeftClick?(loc, wasDouble) }
                        case .cancel:
                            // 드래그였거나 라디얼이 클릭을 소비 — 확장 pulse 없이 링 수축만 복귀.
                            DispatchQueue.main.async { m.onLeftPressCancel?() }
                        case .none:
                            break
                        }
                    }
                    // Long-press timer 살아있으면 cancel — 사용자가 threshold 전에 손 뗌 = 짧은 클릭
                    if let work = m.longPressWorkItem {
                        work.cancel()
                        m.longPressWorkItem = nil
                    }
                    if m.isDrawingModeActive {
                        DispatchQueue.main.async { m.onDrawingRelease?(loc) }
                        m.inDrag = false
                        return nil
                    }
                    if m.inDrag {
                        m.inDrag = false
                        DispatchQueue.main.async { m.onDragEnd?() }
                    }

                case .rightMouseDown:
                    // mouse-up 클릭 효과 모드 + 비그리기·비라디얼일 때만 우클릭 press를 기록(좌우 미러 press-release).
                    // 그 외(기본 즉시 모드 / 그리기 / 라디얼)는 기존대로 즉시 파동(onRightClick) — 무변경.
                    // 좌클릭 leftMouseDown 분기의 대칭이되, 우클릭은 라디얼 grab·long-press 대상이 아니라 더 단순하다.
                    if m.clickEffectOnRelease && !m.isDrawingModeActive && !m.shouldConsumeLeftClick {
                        m.rightPressPending = true
                        m.rightPressStart = loc
                        // 커서 링 미러 수축/열림 시작 — 뗄 때 제자리면 미러 pulse, 드래그면 조용히 복귀.
                        DispatchQueue.main.async { m.onRightPressBegin?(loc) }
                    } else {
                        DispatchQueue.main.async { m.onRightClick?(loc) }
                    }

                case .rightMouseUp:
                    // 우클릭 press-release — down에서 미뤄둔 우클릭을 여기서 판정해 발화한다.
                    // 제자리(deadband 이하)면 미러 릴리스, 드래그면 취소(순수 우클릭만 강조). 좌클릭 leftMouseUp의 대칭.
                    // radial 활성 시엔 cancel(메뉴가 클릭 소비) — pressUpOutcome이 좌클릭과 같은 규칙으로 판정.
                    if m.rightPressPending {
                        m.rightPressPending = false
                        let stationary = MouseEventMonitor.isStationaryClick(
                            from: m.rightPressStart, to: loc, deadband: Tokens.Interaction.dragDeadband)
                        switch MouseEventMonitor.pressUpOutcome(pending: true, stationary: stationary,
                                                               radialActive: m.shouldConsumeLeftClick) {
                        case .ripple:
                            // 제자리 우클릭 — onRightPressRelease 핸들러가 미러 릴리스로 이어받는다.
                            DispatchQueue.main.async { m.onRightPressRelease?(loc) }
                        case .cancel:
                            // 드래그였거나 라디얼이 클릭을 소비 — 미러 pulse 없이 링 변형만 복귀.
                            DispatchQueue.main.async { m.onRightPressCancel?() }
                        case .none:
                            break
                        }
                    }

                case .otherMouseDown:
                    // mouseEventButtonNumber: 0=left, 1=right, 2=middle, 3+=extra
                    let button = event.getIntegerValueField(.mouseEventButtonNumber)
                    if button == 2 {
                        DispatchQueue.main.async { m.onMiddleClick?(loc) }
                    }

                case .rightMouseDragged, .otherMouseDragged:
                    // 가운데(휠)·오른쪽 버튼 드래그 — 링이 커서를 따라가도록 위치만 갱신.
                    // 왼쪽 드래그 전용 시각 효과(jelly stretch·anchored line)는 적용하지 않는다.
                    m.processMove(loc)
                    DispatchQueue.main.async { m.onMouseMove?(loc) }
                    // 우클릭 press 중 deadband 초과 이동이면 드래그로 보고 미러 변형을 취소(복귀).
                    // up 판정과 같은 임계값(Interaction.dragDeadband). otherMouseDragged(휠)엔 rightPressPending이
                    // 서지 않으니 무영향 — type 가드로 명시.
                    if type == .rightMouseDragged && m.rightPressPending
                        && !MouseEventMonitor.isStationaryClick(from: m.rightPressStart, to: loc,
                                                                deadband: Tokens.Interaction.dragDeadband) {
                        m.rightPressPending = false
                        DispatchQueue.main.async { m.onRightPressCancel?() }
                    }

                case .scrollWheel:
                    let deltaV = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
                    let deltaH = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2)
                    let now = Date().timeIntervalSinceReferenceDate
                    let isVertical = abs(deltaV) >= abs(deltaH)
                    let delta = isVertical ? deltaV : deltaH
                    guard delta != 0 else { break }
                    // vertical: negative=up / horizontal: positive=right
                    let isPositive = isVertical ? (delta < 0) : (delta > 0)
                    // magnitude (absolute pt delta) — 트랙패드 1지손 ~5, 휠 한 칸 ~10, 강한 swipe ~50+
                    let magnitude = CGFloat(abs(delta))
                    let key = isVertical ? (isPositive ? "up" : "down") : (isPositive ? "right" : "left")
                    if key != m.lastScrollKey || now - m.lastScrollTime > 0.25 {
                        m.lastScrollTime = now
                        m.lastScrollKey = key
                        DispatchQueue.main.async { m.onScroll?(loc, isPositive, isVertical, magnitude) }
                    }

                default:
                    break
                }
                return Unmanaged.passUnretained(event)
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

        // 메인 스레드 RunLoop과 완전히 격리된 전용 스레드에서 실행
        // NSMenu 트래킹, NSApp.activate 등 메인 스레드 상태 변화의 영향을 받지 않음
        let thread = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            CFRunLoopRun()
        }
        thread.name = "Cluxo.EventTap"
        thread.qualityOfService = .userInteractive
        thread.start()
        tapThread = thread
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            // 포트 무효화 → 백그라운드 스레드의 CFRunLoopRun()이 자동 종료됨
            CFMachPortInvalidate(tap)
        }
        if let ptr = selfPtr {
            Unmanaged<MouseEventMonitor>.fromOpaque(ptr).release()
            selfPtr = nil
        }
        eventTap = nil
        runLoopSource = nil
        tapThread = nil
        inDrag = false
    }

    private func processMove(_ point: CGPoint) {
        let now = Date().timeIntervalSinceReferenceDate
        if shakeState.record(x: point.x, y: point.y, at: now) {
            let capturedPoint = point
            DispatchQueue.main.async { [weak self] in self?.onShake?(capturedPoint) }
        }
    }

    deinit { stop() }
}
