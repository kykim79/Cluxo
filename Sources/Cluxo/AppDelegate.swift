import AppKit
import Combine
import SwiftUI
import os

// private CoreGraphics API — Space 전환 polling. NSWorkspace.activeSpaceDidChangeNotification이
// 내장 모니터에서 안 오는 케이스 backup. CGSManagedDisplayGetCurrentSpace로 디스플레이별 active
// space를 직접 조회 (CGSCopyActiveSpaces는 macOS 26에서 제거됨).
@_silgen_name("CGSMainConnectionID")
private func CGSMainConnectionID() -> Int32
@_silgen_name("CGSGetActiveSpace")
private func CGSGetActiveSpace(_ cid: Int32) -> UInt64
@_silgen_name("CGSManagedDisplayGetCurrentSpace")
private func CGSManagedDisplayGetCurrentSpace(_ cid: Int32, _ displayUUID: CFString) -> UInt64
@_silgen_name("CGSCopyManagedDisplaySpaces")
private func CGSCopyManagedDisplaySpaces(_ cid: Int32) -> Unmanaged<CFArray>?

/// 현재 모든 디스플레이의 active Space ID를 String snapshot으로 반환.
/// 디스플레이마다 UUID로 query, 그리고 main display의 active space도 같이 잡음.
private func currentSpacesSignature() -> String {
    let cid = CGSMainConnectionID()
    var parts: [String] = []
    for screen in NSScreen.screens {
        guard let dispID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let uuidRef = CGDisplayCreateUUIDFromDisplayID(dispID)?.takeRetainedValue(),
              let uuidStr = CFUUIDCreateString(nil, uuidRef) as String? else { continue }
        let spaceID = CGSManagedDisplayGetCurrentSpace(cid, uuidStr as CFString)
        parts.append("\(dispID):\(spaceID)")
    }
    parts.append("MAIN:\(CGSGetActiveSpace(cid))")
    return parts.joined(separator: "|")
}

/// 특정 디스플레이의 현재 Space 인덱스와 총 개수 — boundary 감지용.
/// CGSCopyManagedDisplaySpaces dict 파싱으로 ManagedSpaceID 기반 index 계산.
private func spaceIndexForDisplay(_ displayID: CGDirectDisplayID) -> (current: Int, total: Int)? {
    let cid = CGSMainConnectionID()
    guard let cf = CGSCopyManagedDisplaySpaces(cid)?.takeRetainedValue() else { return nil }
    guard let uuidRef = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue(),
          let targetUUID = CFUUIDCreateString(nil, uuidRef) as String? else { return nil }
    for item in (cf as NSArray) {
        guard let dict = item as? [String: Any],
              (dict["Display Identifier"] as? String) == targetUUID else { continue }
        guard let spaces = dict["Spaces"] as? [[String: Any]],
              let current = dict["Current Space"] as? [String: Any],
              let currentID = (current["ManagedSpaceID"] as? NSNumber)?.int64Value else { return nil }
        let allIDs = spaces.compactMap { ($0["ManagedSpaceID"] as? NSNumber)?.int64Value }
        guard let idx = allIDs.firstIndex(of: currentID) else { return nil }
        return (idx, allIDs.count)
    }
    return nil
}

// MARK: - AppDelegate
//
// 책임: 메뉴바 + 4개 상태 객체 + 4개 서비스 owning + 마우스 라우팅 + 오버레이 lifecycle.
// 다른 책임(권한·녹화 감지·돋보기 캡처·키보드)은 전용 서비스로 위임.
@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    // MARK: - State (4 ObservableObject)
    let settings = CursorSettings()
    let runtime = CursorRuntimeState()
    let effects = EffectsState()
    let keystrokeOverlay = KeystrokeOverlayState()
    let drawing = DrawingState()

    // MARK: - Services
    private var permissionsManager: PermissionsManager?
    private var appActivationDetector: AppActivationDetector?
    private var magnifierCaptureService: MagnifierCaptureService?
    private var keyboardHotkeyHandler: KeyboardHotkeyHandler?

    /// 마지막 실행 버전 — 업데이트(버전 변경) 감지용. 업데이트로 권한이 깨졌을 때만 TCC reset.
    private static let lastRunVersionKey = "lastRunVersion"

    // MARK: - UI
    private var statusItem: NSStatusItem?
    private var enableMenuItem: NSMenuItem?
    private var languageMenuItem: NSMenuItem?  // 서브메뉴 checkmark 갱신용
    private var statusMenu: NSMenu?  // 우클릭 시 popUp으로 직접 표시
    private var updateMenuItem: NSMenuItem?    // 새 버전 있을 때만 노출
    private var updateSeparator: NSMenuItem?   // 업데이트 항목 아래 구분선

    // MARK: - Update check
    private var updateChecker: UpdateChecker?
    private var updateCancellable: AnyCancellable?
    /// 라디얼 메뉴가 닫히면 idle 타이머를 재개하는 구독 (메뉴 중엔 idle을 억제하므로 재개 계기가 필요).
    private var radialCancellable: AnyCancellable?
    private var preferencesController: PreferencesWindowController?
    private var overlays: [OverlayWindowController] = []

    // MARK: - Mouse routing
    private var monitor: MouseEventMonitor?
    private var lastMousePos: CGPoint = .zero
    private var lastMoveTime: Date = .init()
    private var idleHideWorkItem: DispatchWorkItem?
    private var glowEnhanceWorkItem: DispatchWorkItem?
    private var idlePulseWorkItem: DispatchWorkItem?
    private var radialDwellWorkItem: DispatchWorkItem?  // 라디얼 항목 위 dwell → 설명 표시
    private var lastPosUpdateTime: TimeInterval = 0
    private var lastTrailSampleTime: TimeInterval = 0

    // Quartz↔Cocoa 좌표 변환용 (handleMouseMove가 60Hz hotpath라 매번 NSScreen 쿼리 회피)
    // screensChanged()에서 갱신 — 모니터 구성 바뀔 때만.
    private var primaryScreenHeight: CGFloat = 0

    private var isEnabled = true

    // 낯선 외장 모니터 자동 키스트로크 상태 추적.
    // autoKeystrokeActive: 우리가 자동으로 켰는지. keystrokeStateBeforeAuto: 자동 켜기 직전 사용자 상태(복원용).
    // 앱 재시작을 넘어 유지돼야 한다 — 메모리 변수면 재시작 시 "자동으로 켰다"는 사실을 잊어,
    // isKeystrokeEnabled(영구 저장)가 복원되지 않고 영구 ON으로 남는 버그가 생긴다. 그래서 UserDefaults에 persist.
    private var autoKeystrokeActive: Bool {
        get { UserDefaults.standard.bool(forKey: "autoKeystrokeActive") }
        set { UserDefaults.standard.set(newValue, forKey: "autoKeystrokeActive") }
    }
    private var keystrokeStateBeforeAuto: Bool {
        get { UserDefaults.standard.bool(forKey: "keystrokeStateBeforeAuto") }
        set { UserDefaults.standard.set(newValue, forKey: "keystrokeStateBeforeAuto") }
    }

    // 트랙패드 제스처 (실험적, 비공식 API) — 토글 변화 구독.
    private var trackpadGestureCancellable: AnyCancellable?
    private var autoKeystrokeCancellable: AnyCancellable?
    private var shakeSensitivityCancellable: AnyCancellable?
    private var clickEffectTimingCancellable: AnyCancellable?

    // 가장 최근 트랙패드 swipe 발생 시점 (gesture detect 시점, fire 시점 아님).
    // polling이 자기 firedAt < latestSwipeFiredAt이면 stale (=더 새 swipe 이미 있음) → skip.
    // 매 swipe마다 갱신하므로 두 swipe 연속 시 newer가 살아남고 older의 polling은 skip.
    private var latestSwipeFiredAt: Date = .distantPast

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupStatusBar()
        setupOverlays()
        setupServices()
        startEventMonitoring()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        // 시작 시 이미 낯선 외장 모니터 연결돼 있으면 자동 키스트로크 평가
        evaluateAutoKeystroke()

        // 업데이트 백그라운드 체크 — 시작 시 + 하루 1회. 새 버전 감지 시 메뉴바 배지/메뉴 갱신.
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let checker = UpdateChecker(currentVersion: version)
        updateCancellable = checker.$availableVersion
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshUpdateUI() }
        updateChecker = checker
        checker.start()

        // 라디얼 메뉴가 닫히면 idle 타이머를 재개한다.
        // 메뉴가 떠 있는 동안 scheduleIdleAndGlow가 idle을 억제하는데(링을 설정 그대로 보여주려고),
        // 닫힌 뒤 사용자가 마우스를 안 움직이면 스케줄을 다시 걸 계기가 없어 링이 영영 안 꺼진다.
        // ESC로 닫고 손을 떼는 경우가 정확히 그렇다.
        radialCancellable = runtime.$isRadialMenuActive
            .removeDuplicates()
            .filter { !$0 }                       // 닫힐 때만
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.scheduleIdleAndGlow() }

        // UI 안정화 후 권한 4개 체크 — 일부라도 missing 시 alert.
        // brew upgrade 같은 cdhash 변경으로 권한이 reset된 경우 사용자에게 즉시 안내.
        Task { [weak self] in
            await self?.checkPermissionsAndAlertIfMissing()
        }
    }

    /// launch 시 권한 2개 (손쉬운 사용 / 화면 녹화) 체크.
    /// TCC 권한 동기화가 launch 직후 1-2초 false negative 반환하는 경우 있어 1초 간격으로
    /// 5번 retry — 5번 모두 missing인 권한만 진짜 missing 판단. 일부라도 missing 시 NSAlert.
    /// 총 대기 약 6초.
    private func checkPermissionsAndAlertIfMissing() async {
        try? await Task.sleep(for: .seconds(1))
        var attempts: [Set<PermissionsManager.PermissionType>] = []
        for _ in 0..<5 {
            attempts.append(Set(PermissionsManager.missingPermissions()))
            try? await Task.sleep(for: .seconds(1))
        }
        // 모든 시도에서 일관되게 missing이었던 권한만 진짜 missing — 한 번이라도 부여 검출되면 제외.
        let alwaysMissing = attempts.dropFirst().reduce(attempts.first ?? []) { $0.intersection($1) }

        // 안내 순서를 enum 순서대로 안정화 (PermissionType.allCases 기준)
        let missingOrdered = PermissionsManager.PermissionType.allCases.filter { alwaysMissing.contains($0) }

        // 업데이트(버전 변경)로 권한이 깨진 경우에만 깨진 권한의 stale TCC 엔트리를 초기화하고 목록에 재등록한다.
        // ad-hoc 빌드는 cdhash 변경으로 권한이 깨져도 설정엔 체크돼 보여 사용자가 off→on 토글을 강제당하는데,
        // stale 엔트리를 지우면 켜기만 하면 됨. 정상 유지된 권한·신규 설치 첫 실행은 건드리지 않음.
        let currentVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let previousVersion = UserDefaults.standard.string(forKey: Self.lastRunVersionKey)
        let isUpdate = PermissionsManager.isUpdateLaunch(previous: previousVersion, current: currentVersion)
        UserDefaults.standard.set(currentVersion, forKey: Self.lastRunVersionKey)
        if isUpdate && !missingOrdered.isEmpty {
            let names = missingOrdered.map(\.rawValue).joined(separator: ", ")
            Logger(subsystem: Bundle.main.bundleIdentifier ?? "Cluxo", category: "permissions")
                .notice("업데이트(\(previousVersion ?? "?", privacy: .public)→\(currentVersion, privacy: .public))로 깨진 권한 초기화: \(names, privacy: .public)")
            PermissionsManager.resetTCCEntries(for: missingOrdered)
            permissionsManager?.registerForScreenRecordingPrompt()
        }

        guard !missingOrdered.isEmpty else { return }

        let alert = NSAlert()
        alert.messageText = String(localized: "권한 일부 재부여 필요")
        // permission_alert_body는 %@ 자리에 missing 권한 bullet list 삽입
        let bulletList = missingOrdered.map { "• \($0.localizedName)" }.joined(separator: "\n")
        alert.informativeText = String(format: String(localized: "permission_alert_body"), bulletList)
        alert.alertStyle = .warning
        if missingOrdered.count > 1 {
            alert.addButton(withTitle: String(localized: "모든 패널 열기"))
        }
        alert.addButton(withTitle: String(localized: "시스템 설정 열기"))
        alert.addButton(withTitle: String(localized: "나중에"))

        // 클립보드에 앱 경로 복사 — 시스템 설정의 「+」 버튼으로 추가 시 ⌘V로 바로 붙여넣기.
        // (ad-hoc 사이닝된 빌드에서 권한 목록 자동 등재가 안 될 때 「+」 수동 추가 경로)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("/Applications/Cluxo.app", forType: .string)

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        switch (missingOrdered.count > 1, response) {
        case (true, .alertFirstButtonReturn):
            // "모든 패널 열기" — 각 missing 권한 패널 0.5초 간격으로 순차 오픈 (시스템 설정 안 깜빡거리게)
            Task { @MainActor in
                for (i, p) in missingOrdered.enumerated() {
                    NSWorkspace.shared.open(p.settingsURL)
                    if i < missingOrdered.count - 1 {
                        try? await Task.sleep(for: .milliseconds(500))
                    }
                }
            }
        case (true, .alertSecondButtonReturn), (false, .alertFirstButtonReturn):
            // 첫 missing 권한 패널 하나만 — 가장 흔한 경우
            if let first = missingOrdered.first {
                NSWorkspace.shared.open(first.settingsURL)
            }
        default:
            break  // "나중에"
        }
    }

    private func setupServices() {
        permissionsManager = PermissionsManager(runtime: runtime)
        permissionsManager?.startPolling()
        // 시스템 화면 녹화 권한 목록에 우리 앱을 silent 등록 — 손쉬운 사용처럼 자동 등장.
        // 첫 launch 시 macOS 표준 프롬프트 1회, 이후엔 캐시된 결정 사용. 사용자가 in-app "권한 요청"
        // 버튼 거치지 않고 시스템 설정에서 직접 토글 가능. (입력 모니터링은 요청하지 않음 — 손쉬운 사용으로 충분.)
        permissionsManager?.registerForScreenRecordingPrompt()

        appActivationDetector = AppActivationDetector(settings: settings) { [weak self] in
            self?.handleTriggerAppActivated()
        }
        appActivationDetector?.start()

        // runtime.isMagnifierActive를 구독해 켜질 때만 캡처 Timer 시작 — 꺼져있을 때 CPU 0
        magnifierCaptureService = MagnifierCaptureService(runtime: runtime, settings: settings)

        keyboardHotkeyHandler = KeyboardHotkeyHandler(
            settings: settings,
            runtime: runtime,
            effects: effects,
            keystrokeOverlay: keystrokeOverlay,
            onScreenshotShortcut: { [weak self] in self?.handleScreenshotShortcut() },
            onMagnifierWithoutPermission: { [weak self] in self?.permissionsManager?.requestScreenRecordingPermission() }
        )
        keyboardHotkeyHandler?.drawingState = drawing
        keyboardHotkeyHandler?.start()

        // 트랙패드 시스템 제스처 — 비공식 MultitouchSupport. 토글 ON일 때만 활성.
        //
        // 수평 swipe는 IMMEDIATE 안 띄움 — boundary 케이스는 즉시 softReveal, middle 케이스는
        // polling으로 Space 변경 commit 시점에 softReveal. 두 단계 "tail + restart" 시각 제거.
        // 수직 swipe·핀치는 IMMEDIATE 유지 (Space 전환 아니라 compositor 차단 없음).
        MultitouchService.shared.onGesture = { [weak self] gesture in
            guard let self else { return }
            // 세 손가락 탭 → 라디얼 메뉴 열기 (트랙패드용, 가운데 버튼 대체). 효과 토글과 무관하게 동작.
            if gesture == .threeFingerTap {
                if self.settings.radialThreeFingerTap {
                    self.keyboardHotkeyHandler?.openRadialMenu()
                }
                return
            }
            // 그 외 swipe·pinch 시각 효과는 효과 토글이 켜진 경우만.
            guard self.settings.isTrackpadGesturesEnabled else { return }
            let pos = self.runtime.cursorPosition
            let speed = self.settings.animationSpeed.multiplier

            // 매 horizontal swipe마다 latestSwipeFiredAt 갱신 — 이후 polling이 stale 여부 판단.
            let swipeFiredAt = Date()
            if Self.isHorizontalSwipe(gesture) {
                self.latestSwipeFiredAt = swipeFiredAt
                let boundary = self.isAtBoundaryFor(gesture: gesture, position: pos)
                if boundary {
                    // boundary: Space 전환 안 일어남 → 즉시 softReveal로 발사.
                    self.effects.addTrackpadGesture(gesture, at: pos, animationSpeed: speed, softReveal: true)
                } else {
                    // middle: Space 전환 commit 시점에 softReveal — polling.
                    let sigBefore = currentSpacesSignature()
                    self.pollForMiddleSpaceChange(
                        gesture: gesture, position: pos,
                        sigBefore: sigBefore, firedAt: swipeFiredAt,
                        deadline: swipeFiredAt.addingTimeInterval(1.6)
                    )
                }
            } else {
                // 수직·핀치: 즉시 발사 (Space 전환 안 일어남, latestSwipeFiredAt 관여 안 함).
                self.effects.addTrackpadGesture(gesture, at: pos, animationSpeed: speed)
            }
        }
        // 초기 상태 반영 + 토글 변화에 따라 start/stop.
        // 제스처 효과 또는 세 손가락 탭(라디얼 열기) 중 하나라도 켜져 있으면 멀티터치 수신 필요.
        let needsMultitouch = { [weak self] in
            guard let self else { return false }
            return self.settings.isTrackpadGesturesEnabled || self.settings.radialThreeFingerTap
        }
        if needsMultitouch(), MultitouchService.shared.isAvailable {
            MultitouchService.shared.start()
        }
        trackpadGestureCancellable = settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in
                guard let self else { return }
                if needsMultitouch(), MultitouchService.shared.isAvailable {
                    MultitouchService.shared.start()
                } else {
                    MultitouchService.shared.stop()
                }
            }

        // 설정 변화(신뢰 모니터 등록·기능 토글 등) 시 자동 키스트로크 재평가 — 같은 세션에서도 즉시 반영.
        autoKeystrokeCancellable = settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.evaluateAutoKeystroke() }

        // 흔들기 민감도 변경 시 monitor에 즉시 반영 (같은 세션에서 환경설정으로 바꿔도 적용).
        shakeSensitivityCancellable = settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in
                guard let self else { return }
                self.monitor?.shakeRequiredDirChanges = self.settings.shakeSensitivity.requiredDirChanges
            }

        // 클릭 효과 표시 시점(mouse-down/up) 변경 시 monitor에 즉시 반영.
        clickEffectTimingCancellable = settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in
                guard let self else { return }
                self.monitor?.clickEffectOnRelease = self.settings.clickEffectOnRelease
                // 모드 전환 중 눌린 채였다면 수축된 링이 남지 않게 복귀(누른 상태로 토글은 드물지만 안전망).
                self.runtime.cancelRingPress()
            }

        // 레이저 포인터 활성 시 시스템 cursor 숨김 — 빨간 점만 보이게(자연스러운 레이저 느낌).
        // CGDisplayHideCursor는 "active context"를 가진 앱이 호출해야 시스템이 적용한다(Apple docs).
        // LSUIElement 앱은 평소 active가 아니므로 NSApp.activate로 context를 강제 확보한다.
        // CGDisplayHideCursor/ShowCursor는 reference count라 ON/OFF 짝 맞아야 한다.
        // dropFirst로 초기 emission(false) 무시, 실제 토글에서만 호출.
    }

    func applicationWillTerminate(_ notification: Notification) {
        // 종료 시 시스템 multitouch 콜백 정리 — 안 풀면 잠재적으로 freed memory에 fire 가능.
        MultitouchService.shared.stop()
    }

    /// middle 케이스용 polling — IMMEDIATE 없이 Space 변경 commit 시점에 softReveal 한 번 발사.
    /// 변경 감지 못 한 채 timeout이면(boundary 감지 실패 등) softReveal로 fallback 발사.
    /// closure 캡처 방식이라 다음 swipe로 중단 안 됨, 각 swipe 독립적으로 처리.
    private func pollForMiddleSpaceChange(
        gesture: TrackpadGesture, position: CGPoint,
        sigBefore: String, firedAt: Date, deadline: Date
    ) {
        // Stale 보호: 자기 firedAt이 마지막 swipe firedAt보다 오래됐다 = 더 새 swipe가 이미 발생.
        // 그쪽이 fire(boundary) 또는 자기 polling으로 처리 — 이 polling은 skip하여 중복 회피.
        if firedAt < self.latestSwipeFiredAt {
            return
        }
        if Date() > deadline {
            // timeout: boundary 감지 실패 등 — softReveal로 fallback 발사.
            self.effects.addTrackpadGesture(
                gesture, at: position,
                animationSpeed: self.settings.animationSpeed.multiplier,
                softReveal: true
            )
            return
        }
        let sigNow = currentSpacesSignature()
        if sigNow != sigBefore {
            // Space 전환 commit 감지 → softReveal로 슬라이드 끝과 합류.
            self.effects.addTrackpadGesture(
                gesture, at: position,
                animationSpeed: self.settings.animationSpeed.multiplier,
                softReveal: true
            )
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.pollForMiddleSpaceChange(
                gesture: gesture, position: position,
                sigBefore: sigBefore, firedAt: firedAt, deadline: deadline
            )
        }
    }

    /// 수평 swipe의 boundary 여부 — cursor 위치 디스플레이의 현재 Space가 swipe 방향 끝에 있으면 true.
    /// macOS: swipe LEFT(fingers) → 우측 Space로 이동 → 우측 끝이면 boundary
    /// swipe RIGHT(fingers) → 좌측 Space로 이동 → 좌측 끝이면 boundary
    private func isAtBoundaryFor(gesture: TrackpadGesture, position: CGPoint) -> Bool {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(position) }),
              let dispID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let info = spaceIndexForDisplay(dispID) else {
            return false  // 정보 못 얻으면 middle로 가정 (안전한 default — polling이 처리)
        }
        switch gesture {
        case .threeFingerSwipeLeft, .fourFingerSwipeLeft:
            return info.current >= info.total - 1
        case .threeFingerSwipeRight, .fourFingerSwipeRight:
            return info.current <= 0
        default:
            return false
        }
    }

    /// 수평 swipe 여부 — Space 전환 발생 가능한 4종.
    private static func isHorizontalSwipe(_ g: TrackpadGesture) -> Bool {
        switch g {
        case .threeFingerSwipeLeft, .threeFingerSwipeRight,
             .fourFingerSwipeLeft, .fourFingerSwipeRight:
            return true
        default:
            return false
        }
    }

    // MARK: - 메뉴바

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem?.button else { return }
        button.image = NSImage(systemSymbolName: "cursorarrow.rays", accessibilityDescription: nil)
        // 좌클릭 → toggleEnabled, 우클릭 → menu. statusItem.menu 안 쓰고 button action으로 직접 분기.
        button.target = self
        button.action = #selector(statusItemClicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        let menu = NSMenu()

        // 새 버전 알림 — 평소 숨김, 업데이트 감지 시 refreshUpdateUI()가 노출.
        let updateItem = NSMenuItem(title: "", action: #selector(handleUpdateMenuClick), keyEquivalent: "")
        updateItem.target = self
        updateItem.isHidden = true
        menu.addItem(updateItem)
        updateMenuItem = updateItem
        let updateSep = NSMenuItem.separator()
        updateSep.isHidden = true
        menu.addItem(updateSep)
        updateSeparator = updateSep

        let prefItem = NSMenuItem(title: String(localized: "환경설정..."), action: #selector(openPreferences as () -> Void), keyEquivalent: "")
        prefItem.target = self
        menu.addItem(prefItem)

        // 언어 서브메뉴 — 시스템 기본/한국어/English. 변경 시 재시작 안내.
        let langItem = NSMenuItem(title: String(localized: "언어"), action: nil, keyEquivalent: "")
        let langSubmenu = NSMenu()
        for lang in CursorSettings.PreferredLanguage.allCases {
            let item = NSMenuItem(title: lang.label, action: #selector(selectLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = lang.rawValue
            item.state = (settings.preferredLanguage == lang) ? .on : .off
            langSubmenu.addItem(item)
        }
        langItem.submenu = langSubmenu
        menu.addItem(langItem)
        languageMenuItem = langItem

        menu.addItem(.separator())

        // 스포트라이트·돋보기·키스트로크·스크린샷 모드는 단축키(⌃⌥S/M/K) + 라디얼 메뉴(⌃⌥,)로 접근 가능 →
        // 메뉴바 중복 제거 (v1.0.0).

        let ei = NSMenuItem(title: String(localized: "비활성화"), action: #selector(toggleEnabled), keyEquivalent: "")
        ei.target = self
        menu.addItem(ei)
        enableMenuItem = ei

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: String(localized: "종료"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        quitItem.target = NSApp
        menu.addItem(quitItem)

        statusMenu = menu  // 우클릭 핸들러가 popUp 호출
    }

    /// 메뉴바 아이콘 좌/우 클릭 분기. 좌클릭=활성/비활성 토글, 우클릭=메뉴 popUp.
    @objc private func statusItemClicked() {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp {
            guard let button = statusItem?.button, let menu = statusMenu else { return }
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
        } else {
            toggleEnabled()
        }
    }

    // v1.0.0: 메뉴바 토글 4개(스포트라이트/돋보기/키스트로크/스크린샷 모드) 제거.
    // 단축키(⌃⌥S/M/K) + 라디얼 메뉴(⌃⌥,)로 같은 동작 가능. 스크린샷 모드는 환경설정에서 토글.

    /// 언어 서브메뉴 항목 클릭 — settings에 저장하고 재시작 안내.
    /// 실제 UI 언어는 main.swift에서 NSApplication 생성 전 AppleLanguages override로 적용되므로 재시작 필요.
    @objc private func selectLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let lang = CursorSettings.PreferredLanguage(rawValue: raw) else { return }
        if settings.preferredLanguage == lang { return }
        settings.preferredLanguage = lang
        refreshLanguageMenuChecks()
        promptRestartForLanguageChange()
    }

    /// 언어 변경 후 서브메뉴 ✓ 표시 갱신.
    private func refreshLanguageMenuChecks() {
        guard let submenu = languageMenuItem?.submenu else { return }
        for item in submenu.items {
            guard let raw = item.representedObject as? String else { continue }
            item.state = (raw == settings.preferredLanguage.rawValue) ? .on : .off
        }
    }

    /// 언어 변경 적용 안내 alert — "지금 재시작" 선택 시 새 인스턴스 띄우고 종료.
    private func promptRestartForLanguageChange() {
        let alert = NSAlert()
        alert.messageText = String(localized: "언어 변경 적용")
        alert.informativeText = String(localized: "변경된 언어를 적용하려면 Cluxo를 재시작해야 합니다.")
        alert.addButton(withTitle: String(localized: "지금 재시작"))
        alert.addButton(withTitle: String(localized: "나중에"))
        if alert.runModal() == .alertFirstButtonReturn {
            relaunchApp()
        }
    }

    /// 현재 앱을 새 인스턴스로 재실행. `open -n`은 같은 앱 다중 인스턴스 허용.
    private func relaunchApp() {
        let url = Bundle.main.bundleURL
        let task = Process()
        task.launchPath = "/usr/bin/open"
        task.arguments = ["-n", url.path]
        try? task.run()
        NSApp.terminate(nil)
    }

    @objc private func openPreferences() {
        openPreferences(tab: nil)
    }

    private func openPreferences(tab: PrefTab?) {
        if preferencesController == nil {
            let controller = PreferencesWindowController(settings: settings, runtime: runtime)
            // 윈도우를 닫으면 controller를 풀어줘 SwiftUI view tree 전체를 해제한다.
            // 살려두면 보이지 않아도 @Published(cursorPosition 60Hz) 변경마다 layout이 재계산됨.
            NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification,
                object: controller.window,
                queue: .main
            ) { [weak self] _ in
                self?.preferencesController = nil
            }
            preferencesController = controller
        }
        if let tab { preferencesController?.selection.tab = tab }
        NSApp.activate(ignoringOtherApps: true)
        preferencesController?.showWindow(nil)
        // NSApp.activate가 오버레이 순서를 흐트러뜨리므로 즉시 복원
        overlays.forEach { $0.show() }
    }

    @objc private func toggleEnabled() {
        isEnabled.toggle()
        updateIcon()
        if isEnabled {
            startEventMonitoring()
            overlays.forEach { $0.show() }
        } else {
            idleHideWorkItem?.cancel()
            glowEnhanceWorkItem?.cancel()
            monitor?.stop()
            overlays.forEach { $0.hide() }
        }
    }

    private func updateIcon() {
        let name = isEnabled ? "cursorarrow.rays" : "cursorarrow"
        let badged = updateChecker?.availableVersion != nil
        statusItem?.button?.image = Self.statusImage(symbolName: name, badged: badged)
        enableMenuItem?.title = String(localized: isEnabled ? "비활성화" : "✓ 활성화")
    }

    /// 메뉴바 아이콘 이미지. badged=true면 우상단에 빨간 점을 합성한다.
    /// drawingHandler는 그릴 때마다 호출되므로 라이트/다크 메뉴바 전환에도 심볼 색이 따라온다.
    private static func statusImage(symbolName: String, badged: Bool) -> NSImage? {
        guard let base = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) else { return nil }
        guard badged else {
            base.isTemplate = true
            return base
        }
        let size = base.size
        let image = NSImage(size: size, flipped: false) { rect in
            base.isTemplate = true
            base.draw(in: rect)
            // template은 흑색 마스크라 현재 appearance의 라벨 색으로 덮어 메뉴바 테마에 맞춘다.
            NSColor.labelColor.set()
            rect.fill(using: .sourceAtop)
            // 우상단 빨간 배지
            let d = max(5, rect.width * 0.36)
            let badgeRect = NSRect(x: rect.maxX - d, y: rect.maxY - d, width: d, height: d)
            NSColor.systemRed.setFill()
            NSBezierPath(ovalIn: badgeRect).fill()
            return true
        }
        image.isTemplate = false
        return image
    }

    /// 새 버전 감지/해제 시 메뉴바 배지 + 메뉴 항목을 갱신. updateChecker 구독 sink에서 호출.
    private func refreshUpdateUI() {
        let version = updateChecker?.availableVersion
        if let version {
            updateMenuItem?.title = String(format: String(localized: "🆕 새 버전 v%@ — 지금 업데이트"), version)
            updateMenuItem?.isHidden = false
            updateSeparator?.isHidden = false
        } else {
            updateMenuItem?.isHidden = true
            updateSeparator?.isHidden = true
        }
        updateIcon()  // 배지 반영
    }

    /// 메뉴의 "새 버전" 항목 클릭 — 환경설정 일반 탭(업데이트 섹션)을 연다. 거기서 인앱 업데이트.
    @objc private func handleUpdateMenuClick() {
        openPreferences(tab: .general)
    }

    // MARK: - Service callbacks

    private func handleTriggerAppActivated() {
        guard !isEnabled else { return }
        isEnabled = true
        updateIcon()
        startEventMonitoring()
        overlays.forEach { $0.show() }
    }

    private func handleScreenshotShortcut() {
        overlays.forEach { $0.hide() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            guard let self, self.isEnabled else { return }
            self.overlays.forEach { $0.show() }
        }
    }

    // PreferencesView의 "권한 요청" 버튼이 (NSApp.delegate as? AppDelegate)?.requestScreenRecordingPermission() 호출.
    // PermissionsManager로 위임만 함.
    func requestScreenRecordingPermission() {
        permissionsManager?.requestScreenRecordingPermission()
    }

    // MARK: - 커서 위치 추적 (이벤트 기반)
    // CGEventTap의 mouseMoved 이벤트로 cursorPosition 업데이트.
    // 폴링 Timer 없음 → 마우스 정지 시 CPU 0. throttle로 SwiftUI 재렌더는 60Hz로 제한.

    private func handleMouseMove(_ cgPos: CGPoint) {
        // CGEvent.location은 Quartz 좌표(top-left origin) → cursorPosition 소비처는
        // Cocoa 좌표(bottom-left, NSEvent.mouseLocation과 동일) 가정. 여기서 변환.
        let pos = CGPoint(x: cgPos.x, y: primaryScreenHeight - cgPos.y)

        lastMousePos = pos
        lastMoveTime = Date()

        if !runtime.isCursorVisible { runtime.isCursorVisible = true }
        if runtime.glowMultiplier > 1.0 { runtime.glowMultiplier = 1.0 }

        // 그리기 모드 활성 시 toolbar preview 도구 동기화 — flagsChanged가 못 잡는 케이스 보완
        if drawing.isDrawingModeActive {
            let mods = NSEvent.modifierFlags
            if drawing.currentModifiers != mods {
                drawing.currentModifiers = mods
            }
        }

        let now = Date().timeIntervalSinceReferenceDate

        // cursorPosition 업데이트는 60Hz throttle (고DPI 마우스 1000Hz 대비)
        if now - lastPosUpdateTime >= 1.0 / 60.0 {
            lastPosUpdateTime = now
            runtime.cursorPosition = pos
        }

        // Radial Menu 활성 중 — cursor 위치로 sector + subItem 강조 갱신.
        // dead zone(<50pt)=cancel · 메인 wedge(50~150pt)=sector 자유 변경 · 서브 wedge(≥150pt)=현재 sector 잠금.
        // 잠금 이유: subSpan이 45° 넘으면 옆 sector 영역까지 침범하는데, sector를 매번 재계산하면 다른 메뉴로 새버려서
        //   사용자가 가장 가장자리 sub 항목을 못 누르는 실수가 잦았음. 서브 진입 후엔 활성 sector 유지 + sub만 가장 가까운 데로 clamp.
        if runtime.isRadialMenuActive {
            let dx = pos.x - runtime.radialMenuCenter.x
            let dy = pos.y - runtime.radialMenuCenter.y
            // 거리→sector/sub/subSub 분류는 순수 함수 RadialHitTest로 분리(테스트 가능). 트리 모양만 클로저로 주입.
            let hit = RadialHitTest.classify(
                dx: dx, dy: dy,
                lockedSector: runtime.radialMenuSelectedSector,
                lockedSub: runtime.radialMenuSelectedSubItem,
                rings: RadialHitTest.Rings(dead: Tokens.Radial.deadRadius,
                                           main: Tokens.Radial.mainOuter,
                                           sub: Tokens.Radial.subOuter,
                                           subSub: Tokens.Radial.subSubOuter),
                subCountOf: { CursorSettings.RadialMenuItem(rawValue: $0)?.subCount ?? 0 },
                subSpanOf: { CursorSettings.RadialMenuItem(rawValue: $0)?.subSpan ?? 50 },
                isBranch: { sec, sub in
                    guard let item = CursorSettings.RadialMenuItem(rawValue: sec) else { return false }
                    let items = item.subItems
                    return sub < items.count && items[sub].isBranch
                },
                subSubCountOf: { sec, sub in
                    guard let item = CursorSettings.RadialMenuItem(rawValue: sec) else { return 0 }
                    let items = item.subItems
                    return sub < items.count ? (items[sub].children?.count ?? 0) : 0
                },
                subSubSpanOf: { sec, sub in CursorSettings.RadialMenuItem(rawValue: sec)?.subSubSpan(of: sub) ?? 50 }
            )
            let hitChanged = runtime.radialMenuSelectedSector != hit.sector
                || runtime.radialMenuSelectedSubItem != hit.sub
                || runtime.radialMenuSelectedSubSubItem != hit.subSub
            if hitChanged {
                runtime.radialMenuSelectedSector = hit.sector
                runtime.radialMenuSelectedSubItem = hit.sub
                runtime.radialMenuSelectedSubSubItem = hit.subSub
                // 선택이 바뀌면 설명 숨기고, 같은 항목 위에 dwellDelay만큼 머무르면 다시 띄운다.
                scheduleRadialDwell(hasSelection: hit.sector != nil)
            }
        }

        // 트레일 샘플링 (~15Hz throttle) — 트레일/코멧 배타(TrailMode)
        if now - lastTrailSampleTime > 0.066 {
            lastTrailSampleTime = now
            switch settings.trailMode {
            case .cursor:
                effects.updateTrail(pos)
            case .comet:
                // #18 — 드래그 중에만 streak sample
                if runtime.isDragging { effects.updateDragTrail(pos) }
                if !effects.trailPoints.isEmpty { effects.clearTrail() }
            case .none:
                if !effects.trailPoints.isEmpty { effects.clearTrail() }
            }
        }

        // #17 Anchored Line — 드래그 중 거리 임계 체크 (시간 임계는 startDrag의 Task)
        if runtime.isDragging {
            runtime.checkAnchoredLineDistance(currentPos: pos)
        }

        scheduleIdleAndGlow()
    }

    /// 클릭·스크롤·흔들기 등 이동 외 마우스 활동 — 커서를 다시 보이게 하고 idle 숨김 타이머를 재시작.
    /// 휠 클릭·스크롤처럼 커서를 안 움직이는 활동 후에도 링이 idleTimeout 뒤 정상적으로 페이드 아웃되도록 한다.
    private func registerCursorActivity() {
        lastMoveTime = Date()
        if !runtime.isCursorVisible { runtime.isCursorVisible = true }
        scheduleIdleAndGlow()
    }

    private func scheduleIdleAndGlow() {
        idleHideWorkItem?.cancel()
        glowEnhanceWorkItem?.cancel()
        idlePulseWorkItem?.cancel()

        // 라디얼 메뉴가 떠 있는 동안엔 idle 동작을 **전부 억제**한다.
        //
        // 라디얼은 링 설정(크기·색·투명도·모양)을 바꾸는 UI다. 항목을 읽거나 고르려면 당연히
        // 커서를 멈추게 되는데, 그때 idle이 발동하면 링이 페이드 아웃되고(isCursorVisible=false)
        // 글로우가 세지고(1.7) 펄스까지 튄다 — **설정 변경 결과를 보려는 바로 그 순간에 링이 변한다.**
        // 라디얼 중엔 링을 설정 그대로 보여줘야 변경 효과를 즉시 확인할 수 있다.
        //
        // (닫는 중 dismissing 상태도 isRadialMenuActive=false라, 메뉴가 사라지는 즉시 idle 타이머가
        //  정상 재개된다 — 별도 복구 처리가 필요 없다.)
        if runtime.isRadialMenuActive {
            if !runtime.isCursorVisible { runtime.isCursorVisible = true }
            return
        }

        let hide = DispatchWorkItem { [weak self] in
            guard let self else { return }
            // 보정: 마지막 throttled 위치가 빠졌을 수 있어 다시 commit
            if self.runtime.cursorPosition != self.lastMousePos {
                self.runtime.cursorPosition = self.lastMousePos
            }
            if self.runtime.isCursorVisible { self.runtime.isCursorVisible = false }
        }
        idleHideWorkItem = hide
        DispatchQueue.main.asyncAfter(deadline: .now() + settings.idleTimeout, execute: hide)

        let glow = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if self.runtime.glowMultiplier < 1.7 { self.runtime.glowMultiplier = 1.7 }
        }
        glowEnhanceWorkItem = glow
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: glow)

        // 정지 펄스 — glow와 동시(1.5초) 트리거. 1회만 발생 (반복 없음).
        let pulse = DispatchWorkItem { [weak self] in
            guard let self else { return }
            guard self.settings.isIdlePulseEnabled, self.runtime.isCursorVisible,
                  !self.runtime.isDragging else { return }
            self.effects.addIdlePulseEffect(at: self.runtime.cursorPosition)
        }
        idlePulseWorkItem = pulse
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: pulse)
    }

    /// 라디얼 항목 dwell — 선택이 바뀔 때마다 호출. 설명을 즉시 감추고, 같은 항목 위에
    /// `dwellDelay`만큼 더 머무르면 다시 띄운다. 선택 없음(dead zone)이면 예약하지 않는다.
    private func scheduleRadialDwell(hasSelection: Bool) {
        radialDwellWorkItem?.cancel()
        if runtime.radialMenuShowDesc {
            withAnimation(Tokens.Motion.easeShort) { runtime.radialMenuShowDesc = false }
        }
        guard hasSelection else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.runtime.isRadialMenuActive,
                  self.runtime.radialMenuSelectedSector != nil else { return }
            withAnimation(Tokens.Motion.easeShort) { self.runtime.radialMenuShowDesc = true }
        }
        radialDwellWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Tokens.Radial.dwellDelay, execute: work)
    }

    // MARK: - 마우스·드래그·스크롤 이벤트 라우팅

    private func startEventMonitoring() {
        if monitor == nil {
            monitor = MouseEventMonitor()
            monitor?.shakeRequiredDirChanges = settings.shakeSensitivity.requiredDirChanges
            monitor?.clickEffectOnRelease = settings.clickEffectOnRelease

            monitor?.onMouseMove = { [weak self] pos in
                self?.handleMouseMove(pos)
            }
            monitor?.onLeftClick = { [weak self] _, isDouble in
                guard let self else { return }
                self.registerCursorActivity()
                // Radial menu 활성 중 클릭은 sub 실행 / dead zone close — 일반 클릭 효과 표시 안 함 (메뉴 위 ripple 부적절).
                if self.runtime.isRadialMenuActive {
                    self.keyboardHotkeyHandler?.handleRadialMenuClick()
                    return
                }
                // 그리기 모드 — drag handle / 도구 / 두께 / 색 hit-test 순. 적중 시 startShape 안 함.
                if self.drawing.isDrawingModeActive {
                    let pos = self.runtime.cursorPosition
                    // drag handle 클릭 — toolbar 이동 모드 진입
                    if self.drawing.dragHandleFrame.contains(pos) {
                        self.drawing.beginToolbarDrag(
                            cursor: pos,
                            leading: self.settings.drawingToolbarLeading,
                            bottom: self.settings.drawingToolbarBottom
                        )
                        return
                    }
                    if self.drawing.hitToolbarAndSelect(at: pos) {
                        // Label 제거 후 도구 식별을 알림으로 — "✏️ 도구 · 직선"
                        self.keystrokeOverlay.showStatusNotification("✏️ \("도구".loc) · \(self.drawing.selectedTool.displayName)")
                        return
                    }
                    if self.drawing.hitThicknessAndSelect(at: pos) {
                        self.keystrokeOverlay.showStatusNotification("✏️ \("두께".loc) · \(Int(self.drawing.lineWidth))pt")
                        return
                    }
                    // 그리기 펜 색은 링 색과 독립 — 발표 중 annotation 색을 바꿔도 커서 링은 그대로.
                    if let name = self.drawing.colorAt(pos),
                       let color = CursorSettings.RingColor(rawValue: name) {
                        self.settings.drawingColor = color
                        self.keystrokeOverlay.showStatusNotification("🎨 \(color.label)")
                        return
                    }
                    self.drawing.startShape(
                        at: pos,
                        modifiers: NSEvent.modifierFlags,
                        color: self.settings.effectiveDrawingColor
                    )
                    return
                }
                let pos = self.runtime.cursorPosition
                if self.settings.clickEffectOnRelease {
                    // mouse-up 모드(제자리 클릭) — 파동 없이 커서 링 자체로 press→release를 잇는다.
                    // 표현 방식(축소·확대 / 기울임)은 clickReleaseStyle로 배타 택일. 단·더블 동일.
                    // scale 확장 정점은 강도(clickReleaseScaleIntensity)로 결정 — begin의 수축과 같은 강도.
                    self.runtime.releaseRingPress(
                        style: self.settings.clickReleaseStyle,
                        scaleIntensity: self.settings.clickReleaseScaleIntensity,
                        mirrored: false   // 좌클릭 = 정방향
                    )
                } else {
                    // 기본 모드(down 즉시) — 파동 + 클릭 pulse (무변경).
                    self.effects.addClickEffect(at: pos, isRight: false, isDouble: isDouble, animationSpeed: self.settings.animationSpeed.multiplier)
                    self.runtime.triggerClickPulse(isDouble: isDouble)
                }
            }
            // 커서 링 press 변형 (mouse-up 클릭 효과 모드) — down에서 스타일별 변형(수축/좌우 열림)을
            // 유지, 드래그/라디얼 소비 시 복귀.
            monitor?.onLeftPressBegin = { [weak self] _ in
                guard let self else { return }
                // 누름도 사용자 활동 — 유지 중 idle이 링을 페이드시키지 않게 활동 등록.
                self.registerCursorActivity()
                self.runtime.beginRingPress(
                    style: self.settings.clickReleaseStyle,
                    scaleIntensity: self.settings.clickReleaseScaleIntensity,
                    tiltAngle: self.settings.clickReleaseTiltAngle,
                    tiltAxis: self.settings.clickReleaseTiltAxis,
                    mirrored: false   // 좌클릭 = 정방향
                )
            }
            // 드래그(deadband 초과)·라디얼 소비 — 확장 pulse 없이 링을 조용히 원래 크기로 복귀.
            monitor?.onLeftPressCancel = { [weak self] in
                guard let self else { return }
                self.runtime.cancelRingPress()
            }
            // 우클릭 press 변형 (mouse-up 클릭 효과 모드) — 좌클릭과 **좌우 미러**. 설정(스타일·강도·각도·방향)은
            // 좌우 공유하고 mirrored: true만 다르다. 기본 즉시 모드의 우클릭 파동은 onRightClick이 그대로 담당(무변경).
            monitor?.onRightPressBegin = { [weak self] _ in
                guard let self else { return }
                self.registerCursorActivity()
                self.runtime.beginRingPress(
                    style: self.settings.clickReleaseStyle,
                    scaleIntensity: self.settings.clickReleaseScaleIntensity,
                    tiltAngle: self.settings.clickReleaseTiltAngle,
                    tiltAxis: self.settings.clickReleaseTiltAxis,
                    mirrored: true    // 우클릭 = 좌우 미러
                )
            }
            // 우클릭 제자리 뗌 — 미러 릴리스(우: 부푼 링이 수축 pulse / 반대방향 닫힘). onRightClick(즉시 파동)과 분리.
            monitor?.onRightPressRelease = { [weak self] _ in
                guard let self else { return }
                self.registerCursorActivity()
                self.runtime.releaseRingPress(
                    style: self.settings.clickReleaseStyle,
                    scaleIntensity: self.settings.clickReleaseScaleIntensity,
                    mirrored: true    // 우클릭 = 좌우 미러
                )
            }
            // 우클릭 드래그·라디얼 소비 — 미러 pulse 없이 링 변형을 조용히 복귀(좌우 공통 rest라 mirrored 무관).
            monitor?.onRightPressCancel = { [weak self] in
                guard let self else { return }
                self.runtime.cancelRingPress()
            }
            monitor?.onDrawingDrag = { [weak self] _ in
                guard let self else { return }
                // Toolbar 이동 드래그 중이면 위치 갱신 (shape 시작 안 했음)
                if let delta = self.drawing.toolbarDragDelta(to: self.runtime.cursorPosition) {
                    let screen = NSScreen.screens.first?.frame.size ?? CGSize(width: 1440, height: 900)
                    // 실제 toolbar 크기 기반 clamp — 측정값 있으면 사용, 없으면 보수적 추정
                    let tbWidth = self.drawing.toolbarSize.width > 0 ? self.drawing.toolbarSize.width : 800
                    let tbHeight = self.drawing.toolbarSize.height > 0 ? self.drawing.toolbarSize.height : 100
                    let safetyMargin: CGFloat = 8  // 화면 가장자리 여유
                    let maxLeading = max(0, screen.width - tbWidth - safetyMargin)
                    let maxBottom = max(0, screen.height - tbHeight - safetyMargin)
                    self.settings.drawingToolbarLeading = max(safetyMargin, min(maxLeading, delta.leading))
                    self.settings.drawingToolbarBottom = max(safetyMargin, min(maxBottom, delta.bottom))
                    return
                }
                self.drawing.updateShape(to: self.runtime.cursorPosition)
            }
            monitor?.onDrawingRelease = { [weak self] _ in
                guard let self else { return }
                if self.drawing.isDraggingToolbar {
                    self.drawing.endToolbarDrag()
                    return
                }
                self.drawing.endShape()
            }
            // 좌클릭 long-press → 라디얼 메뉴 열기 (설정이 .longPress일 때만).
            // 드래그·텍스트 선택과 충돌이 잦아 기본은 가운데 버튼이며, 사용자가 명시적으로 고른 경우에만 동작.
            monitor?.onLongPress = { [weak self] _ in
                guard self?.settings.radialOpenTrigger == .longPress else { return }
                self?.keyboardHotkeyHandler?.openRadialMenu()
            }
            // 라디얼 메뉴를 잡아 끌어 이동 — delta는 Quartz(y-down)라 Cocoa(y-up)로 y 부호 반전.
            // 모니터가 있는 영역으로만 — 인접 모니터로는 넘어가되, 어느 화면에도 없는 위치(빈 방향)는 거부.
            monitor?.onRadialMenuDrag = { [weak self] delta in
                guard let self, self.runtime.isRadialMenuActive else { return }
                var c = self.runtime.radialMenuCenter
                c.x += delta.x
                c.y -= delta.y
                guard NSScreen.screens.contains(where: { $0.frame.contains(c) }) else { return }
                self.runtime.radialMenuCenter = c
            }
            monitor?.onRightClick = { [weak self] _ in
                guard let self else { return }
                self.registerCursorActivity()
                let pos = self.runtime.cursorPosition
                self.effects.addClickEffect(at: pos, isRight: true, animationSpeed: self.settings.animationSpeed.multiplier)
                self.runtime.triggerClickPulse()
            }
            monitor?.onMiddleClick = { [weak self] _ in
                guard let self else { return }
                self.registerCursorActivity()
                // 가운데 버튼이 라디얼 메뉴 트리거면 메뉴를 열고(효과 없음), 아니면 평소대로 클릭 효과.
                if self.settings.radialOpenTrigger == .middleClick {
                    self.keyboardHotkeyHandler?.openRadialMenu()
                } else {
                    let pos = self.runtime.cursorPosition
                    self.effects.addMiddleClickEffect(at: pos, animationSpeed: self.settings.animationSpeed.multiplier)
                    self.runtime.triggerClickPulse()
                }
            }
            monitor?.onShake = { [weak self] _ in
                guard let self else { return }
                guard self.settings.isShakeEnabled else { return }
                self.registerCursorActivity()
                self.effects.triggerShake(at: self.runtime.cursorPosition, animationSpeed: self.settings.animationSpeed.multiplier)
            }
            monitor?.onScroll = { [weak self] _, isPositive, isVertical, magnitude in
                guard let self else { return }
                self.registerCursorActivity()
                self.effects.addScrollEffect(at: self.runtime.cursorPosition, isPositive: isPositive, isVertical: isVertical, magnitude: magnitude, animationSpeed: self.settings.animationSpeed.multiplier)
            }
            monitor?.onDragStart = { [weak self] cgPos in
                guard let self else { return }
                // Quartz(top-left) → Cocoa(bottom-left)
                let cocoaPos = CGPoint(x: cgPos.x, y: self.primaryScreenHeight - cgPos.y)
                self.runtime.startDrag(at: cocoaPos)
            }
            monitor?.onDragAngle = { [weak self] angle, velocity in
                guard let self else { return }
                self.runtime.updateDragAngle(angle)
                self.runtime.updateDragVelocity(velocity)
            }
            monitor?.onDragEnd = { [weak self] in
                guard let self else { return }
                self.runtime.endDrag()
                self.effects.fadeDragTrail()   // #18 — 종료 시 streak fade out
            }
        }
        monitor?.start()
        keyboardHotkeyHandler?.mouseMonitor = monitor  // radial menu 활성 동안 좌클릭 소비 제어
    }

    // MARK: - 오버레이 윈도우

    private func setupOverlays() {
        overlays.forEach { $0.close() }
        overlays = NSScreen.screens.map {
            OverlayWindowController(screen: $0, settings: settings, runtime: runtime, effects: effects, keystroke: keystrokeOverlay, drawing: drawing)
        }
        primaryScreenHeight = NSScreen.screens.first?.frame.height ?? 0
    }

    @objc private func screensChanged() {
        setupOverlays()
        evaluateAutoKeystroke()
    }

    /// 낯선 외장 모니터(신뢰 목록에 없는) 연결 시 키스트로크 표시 자동 ON, 분리 시 원래대로.
    /// 자동 ON 전 사용자가 이미 켜둔 상태였으면 분리해도 그 상태(true) 유지.
    private func evaluateAutoKeystroke() {
        guard settings.autoKeystrokeOnUnknownMonitor else {
            // 기능 OFF — 자동으로 켜둔 게 있으면 직전 상태로 복원
            if autoKeystrokeActive {
                settings.isKeystrokeEnabled = keystrokeStateBeforeAuto
                autoKeystrokeActive = false
            }
            return
        }
        let externals = ExternalMonitor.current()
        let hasUnknown = externals.contains { !settings.isTrustedMonitor($0.uuid) }
        if hasUnknown {
            if !autoKeystrokeActive {
                keystrokeStateBeforeAuto = settings.isKeystrokeEnabled
                autoKeystrokeActive = true
                if !settings.isKeystrokeEnabled {
                    settings.isKeystrokeEnabled = true
                    keystrokeOverlay.showStatusNotification(String(localized: "⌨ 낯선 모니터 감지 — 키스트로크 표시 켜짐"))
                }
            }
        } else {
            if autoKeystrokeActive {
                settings.isKeystrokeEnabled = keystrokeStateBeforeAuto
                autoKeystrokeActive = false
            }
        }
    }
}

// MARK: - 메뉴 열릴 때마다 토글 항목 ✓ state 동기화
extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        // 4개 토글 항목은 v1.0.0에서 제거 (단축키/라디얼 메뉴로 접근).
        // enableMenuItem state는 toggleEnabled에서 즉시 갱신되므로 별도 처리 불필요.
    }
}
