import Foundation
import CoreGraphics
import SwiftUI
import ServiceManagement

// MARK: - CursorSettings
//
// UserDefaults에 영구 저장되는 모든 사용자 설정.
// @Persisted PropertyWrapper로 init/didSet boilerplate 없음.
// customRingColor만 Color→RGBA 변환이 필요해 별도 처리.
@MainActor
final class CursorSettings: ObservableObject {
    // MARK: - Persisted Settings
    // v1.0.0: 첫 실행 default는 minimalist preset — 효과 절제, ring 자체로 강조.
    // 발견 가능한 옵션은 환경설정에서 ON. (글로우·정지펄스·앵커라인 등 default OFF로 변경)
    @Persisted("ringColor", default: RingColor.cyan) var ringColor: RingColor
    /// 그리기 모드(⌃⌥D) 펜 색 — **링 색과 독립**이다. 발표 중 annotation 색을 바꿔도
    /// 커서 링 색은 그대로 유지된다. (v1.3.0 이전엔 그리기 색 선택이 ringColor를 직접 바꿨다.)
    @Persisted("drawingColor", default: RingColor.cyan) var drawingColor: RingColor
    @Persisted("ringShape", default: RingShape.circle) var ringShape: RingShape
    /// 링 **테두리를 그리는 방식**(stroke) — 실선/점선/도트. 채움(`ringFillStyle`)·모양(`ringShape`)과 **직교**한다.
    /// 15회차에서 성격이 다른 두 축("테두리 그리는 방식" ↔ "채움·장식")을 분리하며 신설(구 단일 `RingFillStyle`에서
    /// solid/dashed/dotted를 이 축으로 뽑음). 기본 `.solid` = 현행 동작.
    @Persisted("ringBorderStyle", default: RingBorderStyle.solid) var ringBorderStyle: RingBorderStyle
    /// 링 **채움/장식**(fill) — 없음/그라디언트/방사형 눈금. 테두리(`ringBorderStyle`)와 **직교**해 자유 조합된다
    /// (예: 점선 테두리 + 방사형 눈금). 15회차에서 구 단일 `RingFillStyle`(solid/dashed/dotted/radialTicks/gradient)을
    /// 두 축으로 분리하며 재정의(장식만 남김). 기본 `.none`. 저장 키(`ringFillStyle`)는 재사용하되 case가 바뀌어
    /// `migrateLegacyRingStyle`이 구 값을 두 축으로 분해한다.
    @Persisted("ringFillStyle", default: RingFillStyle.none) var ringFillStyle: RingFillStyle
    @Persisted("ringSize", default: RingSize.medium) var ringSize: RingSize
    @Persisted("ringOpacity", default: 1.0, debounce: 0.3) var ringOpacity: Double
    @Persisted("animationSpeed", default: AnimationSpeed.normal) var animationSpeed: AnimationSpeed
    @Persisted("keystrokeTimeout", default: 3.0, debounce: 0.3) var keystrokeTimeout: Double
    @Persisted("spotlightKeyCode", default: UInt16(1)) var spotlightKeyCode: UInt16
    @Persisted("keystrokeKeyCode", default: UInt16(40)) var keystrokeShortcutKeyCode: UInt16
    @Persisted("spotlightRadius", default: CGFloat(130), debounce: 0.3) var spotlightRadius: CGFloat
    @Persisted("spotlightEdgeSoftness", default: CGFloat(0.4), debounce: 0.3) var spotlightEdgeSoftness: CGFloat  // 0=선명한 경계, 1=매우 부드러운 feather
    @Persisted("idleTimeout", default: 3.0, debounce: 0.3) var idleTimeout: TimeInterval
    @Persisted("scrollIndicator", default: true) var isScrollIndicatorEnabled: Bool
    @Persisted("rightClickUsesRingColor", default: false) var rightClickUsesRingColor: Bool
    /// 클릭 효과를 mouse-down(누를 때)이 아니라 mouse-up(뗄 때) 표시. **기본 true = 신규 설치 시 ON.**
    /// ON이면 누른 지점↔뗀 지점 이동이 deadband 초과인 드래그는 효과를 생략하고 순수 클릭(제자리)만 강조한다.
    /// (기존 사용자는 UserDefaults에 저장된 값이 그대로 유지되고, 신규·미설정 사용자만 이 기본값이 적용된다.)
    @Persisted("clickEffectOnRelease", default: true) var clickEffectOnRelease: Bool
    /// "버튼 뗄 때 표시" 모드의 표현 방식 — 링 축소·확대(기존) 또는 여닫이 틸트. **배타 택일.**
    @Persisted("clickReleaseStyle", default: ClickReleaseStyle.scale) var clickReleaseStyle: ClickReleaseStyle
    /// [scale 스타일] 축소·확대 강도(0~1). 하나의 강도가 수축 깊이·확대 정점을 함께 비례 조정한다.
    /// 기본 0.5는 legacy 동작(수축 0.85 / 확대 1.12)의 중점. 매핑 범위는 `Tokens.ClickPress`, 변환은
    /// 순수함수 `CursorRuntimeState.scaleTargets(intensity:)`. 슬라이더라 debounce.
    @Persisted("clickReleaseScaleIntensity", default: Tokens.ClickPress.scaleIntensityDefault, debounce: 0.3) var clickReleaseScaleIntensity: Double
    /// [tilt 스타일] 여닫이 회전 축 — 좌우(Y축, 여닫이 문·기존 기본) 또는 상하(X축). 기본 좌우.
    @Persisted("clickReleaseTiltAxis", default: ClickReleaseTiltAxis.horizontal) var clickReleaseTiltAxis: ClickReleaseTiltAxis
    /// [tilt 스타일] 여닫이 열림 각도(도). 기본값 = `Tokens.Tilt.pressSwing`(45°). 슬라이더 범위는
    /// `Tokens.Tilt.pressSwingMin`~`Max`(10°~90°). 방향(축)과 무관하게 이 각도로 열린다. 슬라이더라 debounce.
    @Persisted("clickReleaseTiltAngle", default: Tokens.Tilt.pressSwing, debounce: 0.3) var clickReleaseTiltAngle: Double
    @Persisted("autoEnableOnRecording", default: false) var autoEnableOnRecording: Bool
    @Persisted("magnifierZoom", default: 2.0, debounce: 0.3) var magnifierZoom: Double
    @Persisted("magnifierSize", default: CGFloat(200), debounce: 0.3) var magnifierSize: CGFloat
    @Persisted("magnifierKeyCode", default: UInt16(46)) var magnifierShortcutKeyCode: UInt16  // M key
    // v0.7.0 추가 — 충돌 회피용 재정의
    @Persisted("radialMenuKeyCode", default: UInt16(43)) var radialMenuKeyCode: UInt16   // , key (콤마)
    @Persisted("drawingKeyCode", default: UInt16(2)) var drawingKeyCode: UInt16          // D key
    @Persisted("inspectorKeyCode", default: UInt16(34)) var inspectorKeyCode: UInt16     // I key
    // 그리기 toolbar 위치 (좌측 padding / 하단 padding, pt). 사용자가 drag로 이동 가능.
    @Persisted("drawingToolbarLeading", default: CGFloat(28)) var drawingToolbarLeading: CGFloat
    @Persisted("drawingToolbarBottom", default: CGFloat(110)) var drawingToolbarBottom: CGFloat
    @Persisted("borderWeight", default: BorderWeight.thin) var borderWeight: BorderWeight
    @Persisted("perspectiveWarping", default: false) var isPerspectiveWarping: Bool
    /// #16 젤리 stretch — 드래그가 빠를수록 링이 이동 방향으로 늘어난다. **default on**(현행 동작 유지).
    /// OFF면 stretch 완전 비활성(드래그해도 원 유지). 세기는 `velocityStretchIntensity`.
    @Persisted("isVelocityStretchEnabled", default: true) var isVelocityStretchEnabled: Bool
    /// #16 젤리 stretch 세기(최대 편차 배율). 기본값 = `Tokens.VelocityStretch.intensityDefault`(1.0)이라
    /// max stretch가 속도 비례화 직후와 픽셀 동일(회귀 없음). 범위 `intensityMin`~`Max`. 슬라이더라 debounce.
    @Persisted("velocityStretchIntensity", default: Tokens.VelocityStretch.intensityDefault, debounce: 0.3) var velocityStretchIntensity: Double
    @Persisted("hasInnerRing", default: false) var hasInnerRing: Bool
    @Persisted("isRingFillEnabled", default: true) var isRingFillEnabled: Bool
    @Persisted("isGlowEnabled", default: false) var isGlowEnabled: Bool
    /// 글로우 세기(baseline 배율). `isGlowEnabled` ON일 때 링 주위 3겹 glow의 불투명도에 곱해진다.
    /// 최종 glow = baseline(이 값 × 계수) × 동적 glowMultiplier(idle·드래그속도로 강해짐) — 사용자가
    /// baseline을, idle이 그 위 배율을 담당한다. 기본값 = `Tokens.Glow.intensityDefault`(1.0)이라
    /// 강도 도입 이전과 픽셀 동일. 범위는 `Tokens.Glow.intensityMin`~`Max`. 슬라이더라 debounce.
    @Persisted("glowIntensity", default: Tokens.Glow.intensityDefault, debounce: 0.3) var glowIntensity: Double
    @Persisted("isKeystrokeEnabled", default: false) var isKeystrokeEnabled: Bool
    @Persisted("trailMode", default: TrailMode.none) var trailMode: TrailMode  // 커서 경로 효과 — 트레일/코멧 배타 (같은 색 streak라 겹치면 뭉갠다)
    @Persisted("isAnchoredLineEnabled", default: false) var isAnchoredLineEnabled: Bool  // #17 — 자동 임계 기반, 평소 비-intrusive
    @Persisted("isDragAngleLabelEnabled", default: false) var isDragAngleLabelEnabled: Bool  // 드래그 중 각도 표시 (도면용 — default off)
    @Persisted("isIdlePulseEnabled", default: true) var isIdlePulseEnabled: Bool  // 1.5초 정지 시 1회 펄스 — "여기 보세요" 자연스러운 강조
    @Persisted("isTrackpadGesturesEnabled", default: false) var isTrackpadGesturesEnabled: Bool  // 4핀치/3·4 swipe 효과 — 비공식 API(MultitouchSupport), default off
    @Persisted("isShakeEnabled", default: true) var isShakeEnabled: Bool  // 마우스 흔들어서 강조 (퍼지는 링) — "커서 어디 갔지?" 찾기용, default on
    @Persisted("shakeSensitivity", default: ShakeSensitivity.normal) var shakeSensitivity: ShakeSensitivity  // 흔들기 감지 민감도 (방향 전환 횟수)
    @Persisted("radialOpenTrigger", default: RadialOpenTrigger.middleClick) var radialOpenTrigger: RadialOpenTrigger  // 라디얼 메뉴를 여는 마우스 동작 (⌃⌥,는 항상 동작)
    @Persisted("radialThreeFingerTap", default: true) var radialThreeFingerTap: Bool  // 트랙패드 세 손가락 탭으로 라디얼 메뉴 열기 (가운데 버튼 없는 트랙패드용)

    // 앱 UI 언어 강제 — .system이면 macOS 시스템 언어 따름.
    // 실제 적용은 main.swift에서 NSApplication 생성 전 AppleLanguages override.
    @Persisted("preferredLanguage", default: PreferredLanguage.system) var preferredLanguage: PreferredLanguage

    // 낯선 외장 모니터(신뢰 목록에 없는) 연결 시 키스트로크 표시 자동 ON — 발표·회의 상황 감지.
    // 자주 쓰는 데스크탑 모니터는 trustedMonitorUUIDs에 등록해 제외.
    @Persisted("autoKeystrokeOnUnknownMonitor", default: false) var autoKeystrokeOnUnknownMonitor: Bool

    // 발표/녹화용 일시 토글 — overlay window의 sharingType을 .readOnly로 풀어 외부 screencapture/OBS가 잡을 수 있게.
    // 평소 .none이라야 Cluxo 자체 돋보기가 자기 overlay를 다시 capture하지 않음. 앱 재시작 시 항상 false.
    @Published var isScreenshotMode: Bool = false

    // 신뢰 모니터 UUID 목록 — 자동 키스트로크 활성화에서 제외할 모니터. [String]이라 @Persisted 미지원, 별도 처리.
    @Published var trustedMonitorUUIDs: [String] = [] {
        didSet { UserDefaults.standard.set(trustedMonitorUUIDs, forKey: "trustedMonitorUUIDs") }
    }

    func isTrustedMonitor(_ uuid: String) -> Bool { trustedMonitorUUIDs.contains(uuid) }

    func setTrusted(_ uuid: String, trusted: Bool) {
        if trusted {
            if !trustedMonitorUUIDs.contains(uuid) { trustedMonitorUUIDs.append(uuid) }
        } else {
            trustedMonitorUUIDs.removeAll { $0 == uuid }
        }
    }

    // customRingColor는 Color → NSColor → [Double] RGBA 변환 필요해서 @Persisted 미지원, 별도 처리
    @Published var customRingColor: Color = Color(red: 1, green: 0.5, blue: 0) {
        didSet { scheduleCustomColorSave() }
    }

    /// 사용자가 설정한 active accent color — ringColor가 .custom이면 customRingColor, 아니면 미리 정의된 색.
    /// 클릭/드래그/radial accent/그리기 stroke 등 모든 Active 효과가 이 값을 따른다 (DESIGN.md Color Rule).
    var effectiveRingColor: Color {
        ringColor == .custom ? customRingColor : ringColor.color
    }

    /// 그리기 펜 색 — 링 색과 독립. `.custom`은 그리기 팔레트에 없지만 방어적으로 같이 처리한다.
    var effectiveDrawingColor: Color {
        drawingColor == .custom ? customRingColor : drawingColor.color
    }

    // ColorPicker 드래그 중 매 변화마다 NSColor 변환+UserDefaults set 회피 (@Persisted와 동일한 0.3초 debounce)
    private var saveCustomColorTask: DispatchWorkItem?

    init() {
        if let rgba = UserDefaults.standard.array(forKey: "customRingColor") as? [Double], rgba.count >= 3 {
            customRingColor = Color(red: rgba[0], green: rgba[1], blue: rgba[2],
                                    opacity: rgba.count > 3 ? rgba[3] : 1.0)
        }
        if let uuids = UserDefaults.standard.array(forKey: "trustedMonitorUUIDs") as? [String] {
            trustedMonitorUUIDs = uuids
        }
    }

    // MARK: - 레거시 설정 마이그레이션

    /// v1.3.0 이전: 트레일·코멧이 독립 Bool 2개(`isTrailEnabled`/`isCometTailEnabled`)라 둘 다 켤 수 있었다.
    /// 둘 다 켜면 드래그 중 같은 색 streak가 겹쳐 서로 뭉개지므로 `TrailMode` 하나로 접었다.
    ///
    /// **`CursorSettings`를 만들기 전에 불러야 한다.** `@Persisted`는 property wrapper의 init에서
    /// UserDefaults를 즉시 읽으므로(`Persisted.swift`), `CursorSettings.init()` 본문에서 옮기면 이미 늦다.
    /// 호출부: `main.swift` (AppDelegate 생성 전).
    ///
    ///   isTrail  isComet  →  trailMode
    ///   ───────────────────────────────
    ///    false    false   →  .none      (기본값 — 키를 쓰지 않고 넘어간다)
    ///    true     false   →  .cursor
    ///    false    true    →  .comet
    ///    true     true    →  .comet     (더 강한 효과를 의도했다고 본다)
    nonisolated static func migrateLegacyTrailFlags(_ defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: "trailMode") == nil else { return }  // 이미 마이그레이션됨

        let hadTrail = defaults.bool(forKey: "isTrailEnabled")
        let hadComet = defaults.bool(forKey: "isCometTailEnabled")
        defer {
            defaults.removeObject(forKey: "isTrailEnabled")
            defaults.removeObject(forKey: "isCometTailEnabled")
        }
        guard let mode = legacyTrailMode(hadTrail: hadTrail, hadComet: hadComet) else { return }
        defaults.set(mode.rawValue, forKey: "trailMode")
    }

    /// 마이그레이션 결정 로직 — 순수 함수로 분리해 unit test한다.
    /// nil이면 "쓸 게 없다"(둘 다 꺼짐) → 기본값 `.none`이 그대로 적용된다.
    nonisolated static func legacyTrailMode(hadTrail: Bool, hadComet: Bool) -> TrailMode? {
        if hadComet { return .comet }   // 둘 다 켰어도 코멧 우선
        if hadTrail { return .cursor }
        return nil
    }

    /// v1.4.x 이전: 링을 **그리는 방식**이 단일 `RingFillStyle`(solid/dashed/dotted/radialTicks/gradient)이라
    /// 성격이 다른 둘 — "테두리 그리는 방식"(실선/점선/도트)과 "채움·장식"(그라디언트/방사형 눈금) — 을 한 enum에
    /// 섞고 있었다. 15회차에서 **테두리 축(`RingBorderStyle`)** 과 **채움 축(`RingFillStyle`)** 으로 분리해 자유
    /// 조합하게 했다. 저장 키(`ringFillStyle`)는 재사용하되 case 의미가 바뀌므로, 구 단일 값을 두 축으로 분해해
    /// `ringBorderStyle`/`ringFillStyle` 두 키에 다시 쓴다(무회귀).
    ///
    /// **`CursorSettings`를 만들기 전에 불러야 한다.** `@Persisted`는 wrapper init에서 UserDefaults를
    /// 즉시 읽으므로(`Persisted.swift`), `CursorSettings.init()` 본문에서 옮기면 이미 늦다.
    /// 호출부: `main.swift` (AppDelegate 생성 전).
    ///
    /// **멱등:** 이미 분리된 형식(`ringBorderStyle` 키 존재)이면 no-op — 재실행해도 안전. 분해할 레거시 원자가
    /// 하나도 없으면(신규 사용자) @Persisted 기본값(solid/none)에 맡기고 손대지 않는다. 12회차 이전의 죽은
    /// `borderStyle`(실선/대시) 키가 남아 있으면(=12회차를 건너뛴 직행 업그레이드) 대시를 원자 `"dashed"`로 흡수한다.
    nonisolated static func migrateLegacyRingStyle(_ defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: "ringBorderStyle") == nil else { return }  // 이미 두 축 — 멱등 no-op
        let legacyFill = defaults.string(forKey: "ringFillStyle")               // 12~14회차 단일 값
        let ancientBorder = defaults.string(forKey: "borderStyle")             // pre-12회차 죽은 키
        defer { defaults.removeObject(forKey: "borderStyle") }                  // 죽은 레거시 키 정리
        // 분해할 원자가 하나도 없으면 신규 사용자 — 기본값(solid/none)이 그대로 적용되게 손대지 않는다.
        guard legacyFill != nil || ancientBorder != nil else { return }
        let atom = legacyFill ?? (ancientBorder == "dashed" ? "dashed" : "solid")
        let split = legacyRingStyleSplit(atom)
        defaults.set(split.border, forKey: "ringBorderStyle")
        defaults.set(split.fill, forKey: "ringFillStyle")
    }

    /// 구 단일 `RingFillStyle` 문자열 → 분리된 (테두리 축, 채움 축) 원자. 순수 함수로 분리해 unit test한다.
    /// 반환은 각 enum의 rawValue 문자열이다(`RingBorderStyle`: solid/dashed/dotted, `RingFillStyle`: none/gradient/radialTicks).
    ///   solid       → (solid,  none)        dashed → (dashed, none)      dotted → (dotted, none)
    ///   gradient    → (solid,  gradient)    radialTicks → (solid, radialTicks)    미지정/기타 → (solid, none)
    nonisolated static func legacyRingStyleSplit(_ raw: String) -> (border: String, fill: String) {
        switch raw {
        case "solid":       return ("solid", "none")
        case "dashed":      return ("dashed", "none")
        case "dotted":      return ("dotted", "none")
        case "gradient":    return ("solid", "gradient")
        case "radialTicks": return ("solid", "radialTicks")
        default:            return ("solid", "none")
        }
    }

    private func scheduleCustomColorSave() {
        saveCustomColorTask?.cancel()
        let color = customRingColor
        let task = DispatchWorkItem {
            let ns = NSColor(color).usingColorSpace(.deviceRGB) ?? .orange
            UserDefaults.standard.set([
                Double(ns.redComponent), Double(ns.greenComponent),
                Double(ns.blueComponent), Double(ns.alphaComponent)
            ], forKey: "customRingColor")
        }
        saveCustomColorTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: task)
    }

    // MARK: - Launch at Login
    var launchAtLoginEnabled: Bool {
        if #available(macOS 13.0, *) { return SMAppService.mainApp.status == .enabled }
        return false
    }
    func setLaunchAtLogin(_ enabled: Bool) {
        guard #available(macOS 13.0, *) else { return }
        do {
            if enabled { try SMAppService.mainApp.register() }
            else       { try SMAppService.mainApp.unregister() }
        } catch { print("LaunchAtLogin: \(error)") }
    }

    // MARK: - Enums
    /// 단축키 순서로 정렬 (⌃⌥1~7) — toolbar dot 자동 정렬, ⌃⌥C 순환도 같은 순.
    /// custom은 환경설정에서 별도 선택, allCases.filter { $0 != .custom }로 제외.
    enum RingColor: String, CaseIterable, Identifiable {
        case yellow, red, blue, green, cyan, purple, white, custom
        var id: String { rawValue }

        var color: Color {
            switch self {
            case .yellow: return .yellow
            case .red:    return Color(red: 1, green: 0.3, blue: 0.3)
            case .blue:   return Color(red: 0.3, green: 0.6, blue: 1)
            case .green:  return Color(red: 0.3, green: 1, blue: 0.5)
            case .white:  return .white
            case .cyan:   return Color(red: 0, green: 0.9, blue: 1)
            case .purple: return Color(red: 0.8, green: 0.3, blue: 1)
            case .custom: return .orange  // placeholder; actual via customRingColor
            }
        }
        var label: String {
            switch self {
            case .yellow: return "노란색".loc
            case .red:    return "빨간색".loc
            case .blue:   return "파란색".loc
            case .green:  return "초록색".loc
            case .white:  return "흰색".loc
            case .cyan:   return "하늘색".loc
            case .purple: return "보라색".loc
            case .custom: return "커스텀".loc
            }
        }

        /// 색 위에 어두운 텍스트가 가독성 좋은가 — Color.needsDarkText에 위임 (휘도 기준, custom 색도 자동).
        var needsDarkText: Bool { color.needsDarkText }
    }

    /// Radial Menu (⌃⌥,) 8개 메인 sector — rawValue = sector index (12시=0, 시계방향 45°).
    /// 서브 라벨은 marking menu fan에 표시되고, 없으면 메인 액션(토글/cycle)만 실행.
    enum RadialMenuItem: Int, CaseIterable {
        case spotlight = 0   // 12시
        case magnifier       // 1:30
        case glow            // 3시
        case ringSize        // 4:30
        case color           // 6시
        case ringShape       // 7:30
        case inspector       // 9시
        case keystroke       // 10:30

        var subCount: Int { subItems.count }

        /// 메인 sector SF Symbol — RadialMenuView 메인 wedge 및 중심 컨텍스트에 표시.
        var icon: String {
            switch self {
            case .spotlight: return "flashlight.on.fill"
            case .magnifier: return "plus.magnifyingglass"
            case .glow:      return "sparkles"
            case .ringSize:  return "circle.dashed"
            case .color:     return "paintpalette.fill"
            case .ringShape: return "square.on.circle"
            case .inspector: return "ruler.fill"
            case .keystroke: return "keyboard.fill"
            }
        }

        /// 메인 sector 한글 라벨.
        var label: String {
            switch self {
            case .spotlight: return "스포트라이트".loc
            case .magnifier: return "돋보기".loc
            case .glow:      return "효과".loc
            case .ringSize:  return "링 외형".loc
            case .color:     return "링 색".loc
            case .ringShape: return "링 모양".loc
            case .inspector: return "좌표/각도".loc
            case .keystroke: return "키 입력".loc
            }
        }

        /// 항목 위에 커서가 잠시 머무르면(dwell) 표시되는 설명 한 줄 — 메뉴 하단 캡슐.
        /// sub/leaf 자체 desc가 없으면 이 sector desc로 폴백된다(RadialMenuView.hoverDescription).
        var desc: String {
            switch self {
            case .spotlight: return "커서 주변만 밝히고 나머지 화면을 어둡게 덮어 시선을 모읍니다.".loc
            case .magnifier: return "커서 주변을 실시간 확대해 작은 글씨·UI를 키워 봅니다.".loc
            case .glow:      return "글로우·트레일·정지 펄스·코멧 등 커서 강조 효과를 켜고 끕니다.".loc
            case .ringSize:  return "커서를 감싸는 링의 크기·투명도·두께·선 스타일을 조절합니다.".loc
            case .color:     return "커서 강조 링의 색을 바꿉니다.".loc
            case .ringShape: return "링의 형태(원·둥근 사각형·마름모·육각형)를 바꿉니다.".loc
            case .inspector: return "커서 좌표와 드래그 각도를 화면에 표시합니다.".loc
            case .keystroke: return "누른 단축키를 화면에 자막처럼 표시합니다.".loc
            }
        }

        /// 현재 설정/상태값을 짧게 표현 (radial menu 중심에 "라벨 / 값"으로 표시).
        @MainActor
        func currentValue(settings: CursorSettings, runtime: CursorRuntimeState) -> String {
            switch self {
            case .spotlight: return runtime.isSpotlightActive ? "\("켜짐".loc) · \(Int(settings.spotlightRadius))pt" : "꺼짐".loc
            case .magnifier: return runtime.isMagnifierActive ? "\("켜짐".loc) · \(String(format: "%.1f", settings.magnifierZoom))×" : "꺼짐".loc
            case .glow:
                // ✨ 효과는 독립 토글 묶음이라 단일 ON/OFF 부정확 — 켜진 개수 노출.
                // 트레일은 3값(none/cursor/comet)이지만 "쓰고 있냐"로 접어서 함께 센다.
                let on = [settings.isGlowEnabled,
                          settings.trailMode != .none,
                          settings.isIdlePulseEnabled].filter { $0 }.count
                return "\(on)/3 \("켜짐".loc)"
            case .ringSize:  return settings.ringSize.label
            case .color:     return settings.ringColor.label
            case .ringShape: return settings.ringShape.label
            case .inspector:
                // 📐 좌표/각도는 2개 독립 토글 묶음
                let on = [runtime.isInspectorActive, settings.isDragAngleLabelEnabled].filter { $0 }.count
                return "\(on)/2 \("켜짐".loc)"
            case .keystroke: return settings.isKeystrokeEnabled ? "\("켜짐".loc) · \(Int(settings.keystrokeTimeout))\("초".loc)" : "꺼짐".loc
            }
        }

        /// 서브 항목 i가 현재 설정/상태와 일치하는가 — radial menu에서 "지금 어떤 게 활성인지" 시각 강조용.
        /// 토글류(spotlight/magnifier/keystroke의 sub 0, glow의 모든 sub)는 isEnabled 직접 반영,
        /// 값 선택류는 현재 값과 sub i의 값이 일치할 때 true.
        @MainActor
        func isSubCurrent(at i: Int, settings: CursorSettings, runtime: CursorRuntimeState) -> Bool {
            switch self {
            case .spotlight:
                return i == 0 ? runtime.isSpotlightActive : false   // sub 1·2는 branch(자식 강조는 isSubSubCurrent)
            case .magnifier:
                return i == 0 ? runtime.isMagnifierActive : false
            case .glow:
                switch i {
                case 0: return settings.isGlowEnabled
                case 1: return settings.trailMode != .none   // branch — 자식 강조는 isSubSubCurrent
                case 2: return settings.isIdlePulseEnabled
                default: return false
                }
            case .ringSize:
                return false   // 전부 branch(크기/투명도/두께/스타일) — 자식 강조는 isSubSubCurrent
            case .color:
                let cases = RingColor.allCases.filter { $0 != .custom }
                return i < cases.count && cases[i] == settings.ringColor
            case .ringShape:
                let cases = RingShape.allCases
                return i < cases.count && cases[i] == settings.ringShape
            case .keystroke:
                if i == 0 { return settings.isKeystrokeEnabled }
                let times: [Double] = [1, 2, 4, 8]
                guard i - 1 < times.count else { return false }
                return abs(settings.keystrokeTimeout - times[i - 1]) < 0.05
            case .inspector:
                switch i {
                case 0: return runtime.isInspectorActive
                case 1: return settings.isDragAngleLabelEnabled
                default: return false
                }
            }
        }

        // branch sub의 자식 값들 — 데이터(children 라벨)·isSubSubCurrent·실행이 공유.
        static let spotlightRadii: [CGFloat] = [60, 100, 140, 180, 220]
        static let spotlightSoftnesses: [CGFloat] = [0, 0.4, 0.8]   // 또렷/보통/부드럽게
        static let magnifierZooms: [Double] = [1.5, 2, 2.5, 3, 4]
        static let magnifierSizes: [CGFloat] = [160, 200, 260, 320] // 작게/보통/크게/매우 크게
        static let ringOpacities: [Double] = [1.0, 0.8, 0.6, 0.4, 0.2]  // 100/80/60/40/20%

        /// branch sub의 자식 j가 현재 설정과 일치하는가 — subSub fan 강조용.
        @MainActor
        func isSubSubCurrent(sub: Int, subSub j: Int, settings: CursorSettings, runtime: CursorRuntimeState) -> Bool {
            switch self {
            case .spotlight:
                if sub == 1 { return j < Self.spotlightRadii.count && abs(settings.spotlightRadius - Self.spotlightRadii[j]) < 0.5 }
                if sub == 2 { return j < Self.spotlightSoftnesses.count && abs(settings.spotlightEdgeSoftness - Self.spotlightSoftnesses[j]) < 0.05 }
                return false
            case .magnifier:
                if sub == 1 { return j < Self.magnifierZooms.count && abs(settings.magnifierZoom - Self.magnifierZooms[j]) < 0.05 }
                if sub == 2 { return j < Self.magnifierSizes.count && abs(settings.magnifierSize - Self.magnifierSizes[j]) < 0.5 }
                return false
            case .ringSize:   // 링 외형: 크기/투명도/두께/스타일
                switch sub {
                case 0: let c = RingSize.allCases; return j < c.count && c[j] == settings.ringSize
                case 1: return j < Self.ringOpacities.count && abs(settings.ringOpacity - Self.ringOpacities[j]) < 0.025
                case 2: let c = BorderWeight.allCases; return j < c.count && c[j] == settings.borderWeight
                case 3: let c = RingFillStyle.allCases; return j < c.count && c[j] == settings.ringFillStyle
                default: return false
                }
            case .glow:   // sub 1 = 트레일 branch (none/cursor/comet). sub 0·2는 leaf 토글.
                guard sub == 1 else { return false }
                let c = TrailMode.allCases
                return j < c.count && c[j] == settings.trailMode
            default: return false
            }
        }

        /// 서브 fan 각도(°) — 항목 개수가 아니라 **라벨 내용 폭**에 맞춘다. 긴 라벨("매우 크게"/"Extra Large")이면
        /// 적은 개수라도 넓혀 라벨이 붙지 않게. 옆 sector 침범하지만 활성 sector만 표시라 시각 충돌 없음.
        /// 렌더(이 값)와 hittest(주입)가 같은 함수를 쓰도록 RadialMenuItem이 단일 source.
        var subSpan: Double {
            Self.contentSpan(labels: subItems.map(\.label),
                             radius: (Tokens.Radial.mainOuter + Tokens.Radial.subOuter) / 2)
        }

        /// branch sub의 자식 fan 각도 — 자식 라벨 내용 기반.
        func subSubSpan(of subIndex: Int) -> Double {
            guard subIndex < subItems.count, let kids = subItems[subIndex].children, !kids.isEmpty else { return 0 }
            return Self.contentSpan(labels: kids.map(\.label),
                                    radius: (Tokens.Radial.subOuter + Tokens.Radial.subSubOuter) / 2)
        }

        /// 라벨 폭(추정) × 개수를 반경에서 각도로 환산한 fan span. 각 항목이 자기 라벨을 담을 호 길이를
        /// 갖도록 — maxWidth 기준 균등 분할. 50°~150° clamp.
        static func contentSpan(labels: [String], radius: CGFloat) -> Double {
            let n = labels.count
            guard n > 0, radius > 1 else { return 50 }
            let maxW = labels.map(estLabelWidth).max() ?? 20
            let perItemDeg = (maxW + 14) / Double(radius) * 180 / .pi   // 호 길이(라벨폭+gap) → 각도
            return min(150, max(50, perItemDeg * Double(n)))
        }

        /// 라벨 폭 추정(pt) — CJK(한글 등)는 wide(~12pt), 그 외(숫자·영문)는 narrow(~7pt). branch ▸ 여유 포함은 gap에서 흡수.
        static func estLabelWidth(_ s: String) -> Double {
            s.unicodeScalars.reduce(0) { acc, u in
                let v = u.value
                let wide = (0xAC00...0xD7A3).contains(v) || (0x3000...0x9FFF).contains(v) || (0xFF00...0xFFEF).contains(v)
                return acc + (wide ? 12.0 : 7.0)
            }
        }

        /// 서브 항목 — 아이콘(optional SF Symbol)이 있으면 라벨 앞에 렌더링.
        /// 값 선택형 sub(spotlight/magnifier/ringSize/color/ringShape/keystroke)는 icon=nil — 순수 텍스트.
        /// 카테고리형 sub(glow 효과 4종, inspector 좌표/각도 2종)은 SF Symbol로 시각 단서 제공.
        ///
        /// children이 있으면 branch(2단계) — 클릭 대신 더 바깥으로 drag하면 자식 값들이 3번째 ring에
        /// fan으로 펼쳐진다. nil/빈 배열이면 leaf로, 클릭 시 즉시 액션(기존 1단계 동작).
        struct SubItem {
            let icon: String?
            let label: String
            let children: [SubItem]?
            /// dwell 설명 — branch/토글 leaf처럼 라벨만으론 모호한 항목에만 채운다.
            /// nil이면 상위(branch→sector) desc로 폴백. 색/모양/숫자 leaf는 자명해 nil.
            let desc: String?
            var isBranch: Bool { children?.isEmpty == false }

            init(icon: String? = nil, label: String, desc: String? = nil, children: [SubItem]? = nil) {
                self.icon = icon
                self.label = label
                self.desc = desc
                self.children = children
            }
        }

        var subItems: [SubItem] {
            switch self {
            case .spotlight: return [
                SubItem(label: "토글".loc, desc: "스포트라이트를 켜거나 끕니다.".loc),   // leaf — 클릭 즉시 토글
                SubItem(label: "반경".loc, desc: "밝게 남길 원의 반경을 정합니다.".loc, children: [
                    SubItem(label: "60pt"), SubItem(label: "100pt"), SubItem(label: "140pt"),
                    SubItem(label: "180pt"), SubItem(label: "220pt"),
                ]),
                SubItem(label: "경계".loc, desc: "밝은 영역과 어두운 영역 사이 경계의 부드러움을 정합니다.".loc, children: [
                    SubItem(label: "또렷".loc), SubItem(label: "보통".loc), SubItem(label: "부드럽게".loc),
                ]),
            ]
            case .magnifier: return [
                SubItem(label: "토글".loc, desc: "돋보기를 켜거나 끕니다.".loc),
                SubItem(label: "배율".loc, desc: "확대 배율을 정합니다.".loc, children: [
                    SubItem(label: "1.5×"), SubItem(label: "2×"), SubItem(label: "2.5×"),
                    SubItem(label: "3×"), SubItem(label: "4×"),
                ]),
                SubItem(label: "크기".loc, desc: "돋보기 창의 크기를 정합니다.".loc, children: [
                    SubItem(label: "작게".loc), SubItem(label: "보통".loc),
                    SubItem(label: "크게".loc), SubItem(label: "매우 크게".loc),
                ]),
            ]
            case .glow: return [
                SubItem(icon: "lightbulb.fill", label: "글로우".loc, desc: "커서 주위에 은은한 빛 번짐을 더합니다.".loc),
                // 트레일·코멧은 배타(TrailMode) — 토글 2개가 아니라 branch 1개로 값을 고른다.
                SubItem(icon: "wind",           label: "트레일".loc, desc: "커서 경로 효과를 고릅니다 — 둘 중 하나만 켜집니다.".loc,
                        children: TrailMode.allCases.map { SubItem(label: $0.label, desc: $0.desc) }),
                SubItem(icon: "target",         label: "정지펄스".loc, desc: "커서가 잠시 멈추면 물결 펄스로 위치를 알립니다.".loc),
            ]
            case .ringSize: return [   // "링 외형" — 4개 branch
                SubItem(label: "크기".loc, desc: "링의 지름을 정합니다.".loc, children: RingSize.allCases.map { SubItem(label: $0.label) }),
                SubItem(label: "투명도".loc, desc: "링의 불투명도를 정합니다.".loc, children: Self.ringOpacities.map { SubItem(label: "\(Int($0 * 100))%") }),
                SubItem(label: "두께".loc, desc: "링 외곽선의 두께를 정합니다.".loc, children: BorderWeight.allCases.map { SubItem(label: $0.label) }),
                SubItem(label: "채움 스타일".loc, desc: "링에 더하는 채움·장식(없음·그라디언트·방사형 눈금)을 정합니다. 테두리 스타일은 환경설정에서 조절합니다.".loc, children: RingFillStyle.allCases.map { SubItem(label: $0.label) }),
            ]
            case .color:     return RingColor.allCases.filter { $0 != .custom }.map { SubItem(icon: nil, label: $0.label) }
            case .ringShape: return RingShape.allCases.map { SubItem(icon: nil, label: $0.label) }
            case .inspector: return [
                SubItem(icon: "viewfinder",     label: "좌표".loc, desc: "커서의 화면 좌표(x, y)를 실시간 표시합니다.".loc),
                SubItem(icon: "arrow.up.right", label: "드래그각도".loc, desc: "드래그 중 이동 방향의 각도를 표시합니다.".loc),
            ]
            case .keystroke: return [
                SubItem(icon: nil, label: "토글".loc),
                SubItem(icon: nil, label: "1초".loc),
                SubItem(icon: nil, label: "2초".loc),
                SubItem(icon: nil, label: "4초".loc),
                SubItem(icon: nil, label: "8초".loc),
            ]
            }
        }
    }

    enum RingShape: String, CaseIterable, Identifiable {
        case circle, squircle, rhombus, hexagon
        var id: String { rawValue }
        var label: String {
            switch self {
            case .circle:   return "원형".loc
            case .squircle: return "둥근 사각형".loc
            case .rhombus:  return "둥근 마름모".loc
            case .hexagon:  return "둥근 육각형".loc
            }
        }
    }

    /// 커서 링 **테두리를 그리는 방식**(stroke) — 채움(`RingFillStyle`)·모양(`RingShape`)과 직교한다.
    /// 링의 외곽선을 실선으로 그릴지·점선/도트로 끊어 그릴지를 정한다. dash 패턴은 순수함수
    /// `RingFillGeometry.dashPattern(for:lineWidth:)`이 계산(unit test). 기본 `.solid` = 현행 동작.
    ///
    /// **축 분리(15회차):** 구 단일 `RingFillStyle`이 "테두리 그리는 방식"과 "채움·장식"을 섞고 있어, 실선/점선/도트를
    /// 이 축으로 뽑아 채움 축과 자유 조합하게 했다(예: 점선 테두리 + 방사형 눈금). 레거시 단일 값 분해는
    /// `migrateLegacyRingStyle`. `allCases` 순서 = 환경설정 Picker 표시 순서.
    enum RingBorderStyle: String, CaseIterable, Identifiable {
        /// 실선 스트로크 (기본·현행).
        case solid
        /// 링 스트로크를 균등 대시(점선)로.
        case dashed
        /// 링 스트로크를 점(round-cap dot)들로.
        case dotted

        var id: String { rawValue }
        var label: String {
            switch self {
            case .solid:  return "실선".loc
            case .dashed: return "점선".loc
            case .dotted: return "도트".loc
            }
        }
    }

    /// 커서 링 **채움/장식**(fill) — 테두리(`RingBorderStyle`)·모양(`RingShape`)과 직교한다. 테두리는 항상
    /// `RingBorderStyle`대로 그려지고, 이 값은 그 위에 더할 장식(그라디언트 도넛 밴드 · 방사형 눈금)을 정한다.
    /// 기본 `.none` = 장식 없음(테두리만).
    ///
    /// **축 분리(15회차):** 구 단일 `RingFillStyle`(solid/dashed/dotted/radialTicks/gradient)에서 solid/dashed/dotted를
    /// 테두리 축(`RingBorderStyle`)으로 뽑고, 여기엔 장식(그라디언트·방사형 눈금)만 남겼다. `.radialTicks`는
    /// **전 모양**(원·둥근사각형·둥근마름모·둥근육각형)에 방사 눈금을 그린다(14회차 — 각 각도에서 모양 외곽선까지,
    /// `RingFillGeometry.outlineRadius`). `.gradient`는 그 모양의 동심 도넛 밴드를 바깥→안쪽으로 여러 겹 그려
    /// 바깥 진함→안쪽 옅음 페이드를 만든다(15회차). `allCases` 순서 = 환경설정 Picker 표시 순서.
    enum RingFillStyle: String, CaseIterable, Identifiable {
        /// 장식 없음 — 테두리만(기본).
        case none
        /// 링 도넛 폭을 굵기 방향(바깥 진함→안쪽 옅음)으로 페이드 — 단색 링 색 알파 램프.
        case gradient
        /// 원주를 따라 짧은 방사형 눈금(tick)을 배열 — 다이얼/게이지 느낌. 전 모양에 그린다.
        case radialTicks

        var id: String { rawValue }
        var label: String {
            switch self {
            case .none:        return "없음".loc
            case .gradient:    return "그라디언트".loc
            case .radialTicks: return "방사형 눈금".loc
            }
        }
    }

    /// "버튼 뗄 때 표시"(clickEffectOnRelease) 모드에서 press-release를 커서 링으로 표현하는 방식.
    /// **두 표현은 배타** — 한 press에 축소·확대와 좌우 틸트가 동시에 걸리지 않는다(하나만 택일).
    /// `allCases` 순서 = 환경설정 Picker 세그먼트 순서.
    enum ClickReleaseStyle: String, CaseIterable, Identifiable {
        /// 누를 때 링이 수축해 유지 → 뗄 때 확장 pulse 후 복귀. 수축·확대 정도는 강도로 조절. (기본)
        case scale
        /// 누를 때 링이 `Tokens.Tilt.pressSwing` 각도로 기울어 열려 유지 → 뗄 때 닫히며 복귀. 방향(좌우 Y축 /
        /// 상하 X축)은 `clickReleaseTiltAxis`, 각도는 `clickReleaseTiltAngle`로 조절.
        case tilt

        var id: String { rawValue }

        /// UI 라벨. 코드 case명 `tilt`는 호환 유지, 표시는 "기울임"(방향은 별도 세그먼트로 고른다).
        var label: String {
            switch self {
            case .scale: return "링 축소·확대".loc
            case .tilt:  return "기울임".loc
            }
        }
    }

    /// [tilt 스타일] 여닫이 press의 회전 축(방향). horizontal=좌우(Y축 회전, 여닫이 문·기존 동작),
    /// vertical=상하(X축 회전). `ringClickTiltY`/`ringClickTiltX` 채널로 각각 렌더된다.
    /// `allCases` 순서 = 환경설정 세그먼트 순서.
    enum ClickReleaseTiltAxis: String, CaseIterable, Identifiable {
        case horizontal   // 좌우 — Y축 회전
        case vertical     // 상하 — X축 회전
        var id: String { rawValue }

        var label: String {
            switch self {
            case .horizontal: return "좌우".loc
            case .vertical:   return "상하".loc
            }
        }
    }

    enum RingSize: String, CaseIterable, Identifiable {
        case small, medium, large, xlarge
        var id: String { rawValue }

        var diameter: CGFloat {
            switch self {
            case .small:  return 36
            case .medium: return 54
            case .large:  return 72
            case .xlarge: return 96
            }
        }
        var label: String {
            switch self {
            case .small:  return "작게 (36pt)".loc
            case .medium: return "보통 (54pt)".loc
            case .large:  return "크게 (72pt)".loc
            case .xlarge: return "매우 크게 (96pt)".loc
            }
        }
    }

    enum AnimationSpeed: String, CaseIterable, Identifiable {
        case slow, normal, fast
        var id: String { rawValue }

        var multiplier: Double {
            switch self {
            case .slow:   return 1.7
            case .normal: return 1.0
            case .fast:   return 0.5
            }
        }
        var label: String {
            switch self {
            case .slow:   return "느리게".loc
            case .normal: return "보통".loc
            case .fast:   return "빠르게".loc
            }
        }
    }

    /// 커서 경로 효과 — **트레일과 코멧은 배타**다. 둘 다 같은 색 streak라, 함께 켜면 드래그 중
    /// 겹쳐 그려져 서로 뭉갠다. 배타를 규칙이 아니라 **타입**으로 박아 "둘 다 켜짐"을 표현 불가능하게 했다.
    /// (v1.3.0 이전의 Bool 2개는 `migrateLegacyTrailFlags`가 접어 넣는다.)
    /// `allCases` 순서 = 환경설정 Picker · 라디얼 자식 fan의 표시 순서.
    enum TrailMode: String, CaseIterable, Identifiable {
        case none
        /// 커서가 지나간 자리에 상시 남는 옅은 잔상 (26 샘플).
        case cursor
        /// 드래그 중에만 그리는 굵고 진한 streak (#18, 14 샘플).
        case comet

        var id: String { rawValue }

        var label: String {
            switch self {
            case .none:   return "없음".loc
            case .cursor: return "커서 트레일".loc
            case .comet:  return "코멧 테일".loc
            }
        }

        var desc: String {
            switch self {
            case .none:   return "커서 경로 효과를 쓰지 않습니다.".loc
            case .cursor: return "커서가 지나간 자리에 짧은 잔상을 남깁니다.".loc
            case .comet:  return "드래그할 때 혜성 같은 꼬리를 그립니다.".loc
            }
        }
    }

    /// 흔들기 감지 민감도 — 방향 전환 횟수로 매핑. 적을수록 살짝 흔들어도 발동(민감), 많을수록 둔감.
    /// 라디얼 메뉴를 여는 마우스 동작. `⌃⌥,` 단축키는 이 설정과 무관하게 항상 동작한다.
    /// 좌클릭 길게는 드래그·텍스트 선택 등과 충돌이 잦아 기본값은 가운데 버튼.
    /// (트랙패드엔 가운데 버튼이 없으므로 트랙패드 사용자는 '좌클릭 길게' 또는 `⌃⌥,`를 쓴다.)
    enum RadialOpenTrigger: String, CaseIterable, Identifiable {
        case middleClick, longPress, off
        var id: String { rawValue }
        var label: String {
            switch self {
            case .middleClick: return "가운데 버튼".loc
            case .longPress:   return "좌클릭 길게".loc
            case .off:         return "끄기 (단축키만)".loc
            }
        }
    }

    enum ShakeSensitivity: String, CaseIterable, Identifiable {
        case sensitive, normal, insensitive
        var id: String { rawValue }

        /// 감지에 필요한 0.5초 내 방향 전환 횟수.
        var requiredDirChanges: Int {
            switch self {
            case .sensitive:   return 3
            case .normal:      return 5
            case .insensitive: return 8
            }
        }
        var label: String {
            switch self {
            case .sensitive:   return "민감".loc
            case .normal:      return "보통".loc
            case .insensitive: return "둔감".loc
            }
        }
    }

    enum BorderWeight: String, CaseIterable, Identifiable {
        case thin, normal, bold, heavy
        var id: String { rawValue }
        var lineWidth: CGFloat {
            switch self {
            case .thin:   return 1.5
            case .normal: return 3.0
            case .bold:   return 5.5
            case .heavy:  return 9.0
            }
        }
        var label: String {
            switch self {
            case .thin:   return "얇게".loc
            case .normal: return "보통".loc
            case .bold:   return "굵게".loc
            case .heavy:  return "두껍게".loc
            }
        }
    }

    /// UI 표시 언어 — .system이면 macOS 시스템 설정 따름.
    /// 실제 적용은 main.swift에서 NSApplication 인스턴스 생성 전에 AppleLanguages override.
    enum PreferredLanguage: String, CaseIterable, Identifiable {
        case system, ko, en
        var id: String { rawValue }

        /// AppleLanguages override에 사용할 코드. .system은 nil — override 해제.
        var languageCode: String? {
            switch self {
            case .system: return nil
            case .ko:     return "ko"
            case .en:     return "en"
            }
        }

        /// 환경설정·메뉴 표시용 라벨 — 자기 언어로 표기 (사용자가 모르는 언어로 적혀 있어도 알아볼 수 있게).
        var label: String {
            switch self {
            case .system: return "시스템 기본"
            case .ko:     return "한국어"
            case .en:     return "English"
            }
        }
    }
}
