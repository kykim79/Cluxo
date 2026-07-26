import SwiftUI

struct OverlayContentView: View {
    @ObservedObject var settings: CursorSettings
    @ObservedObject var runtime: CursorRuntimeState
    @ObservedObject var effects: EffectsState
    @ObservedObject var keystroke: KeystrokeOverlayState
    @ObservedObject var drawing: DrawingState
    let screenFrame: CGRect

    private var localPos: CGPoint { toLocal(runtime.cursorPosition) }
    private var cursorOnScreen: Bool { screenFrame.contains(runtime.cursorPosition) }
    private var speed: Double { settings.animationSpeed.multiplier }
    private var effectiveColor: Color { settings.effectiveRingColor }

    /// 라디얼이 떠 있는 동안 메뉴 **위로** 올릴 레이어의 zIndex.
    ///
    /// 라디얼은 커서 효과의 설정을 바꾸는 UI인데, ZStack 순서상 메뉴가 그 효과들보다 뒤에 그려져
    /// 덮어버린다. wedge 배경이 검정 0.85라 밑에 깔린 효과는 15%만 통과해 사실상 안 보이고,
    /// **값을 바꿔도 변화를 확인할 수 없다.** 위로 올리면 라이브 프리뷰가 된다.
    ///
    /// **원칙: 라디얼이 바꾸는 효과 중, 메뉴를 가리지 않는 것만 올린다.**
    ///
    ///   올림   링(외곽선) · 좌표 라벨(작은 텍스트) · 트레일/코멧(가는 선)
    ///   안 올림 돋보기 — 200~320pt 불투명 패널이라 올리면 조작 중인 메뉴를 통째로 가린다
    ///          스포트라이트 — 전체 화면 dim이라 메뉴 바깥에서 이미 보인다
    ///          각도 라벨 — 드래그 중에만 뜨는데 라디얼 중엔 드래그가 안 된다
    private var radialPreviewZ: Double { runtime.isRadialMenuVisible ? 1 : 0 }

    var body: some View {
        ZStack {
            // 스포트라이트 — Mousepose 스타일. 항상 마운트하고 isActive로 dim 밝기·반경을 함께 보간:
            // 켤 때 서서히 어두워지며 확장, 끌 때 서서히 밝아지며 수축. (끌 때 애니를 보려면 항상 마운트)
            // 밝은 영역은 별도 설정 없이 커서 링 모양(settings.ringShape)을 그대로 따라간다.
            SpotlightView(position: localPos, radius: settings.spotlightRadius,
                          isActive: runtime.isSpotlightActive, cursorOnScreen: cursorOnScreen,
                          edgeSoftness: settings.spotlightEdgeSoftness,
                          shape: settings.ringShape)

            // 커서 경로 효과 — 트레일/코멧 배타(TrailMode). 좌표 변환은 TrailCanvas 내부에서
            // (body 재계산 시 매번 filter+map 회피)
            switch settings.trailMode {
            case .cursor where !effects.trailPoints.isEmpty:
                TrailCanvas(points: effects.trailPoints, screenFrame: screenFrame,
                            color: effectiveColor, stroke: .cursor)
                    .zIndex(radialPreviewZ)   // 라디얼 중 트레일 라이브 프리뷰
            case .comet where !effects.dragTrailPoints.isEmpty:
                // #18 — 드래그 중에만 그리는 streak
                TrailCanvas(points: effects.dragTrailPoints, screenFrame: screenFrame,
                            color: effectiveColor, stroke: .comet)
                    .zIndex(radialPreviewZ)
            default:
                EmptyView()
            }

            // #17 Anchored Line — settings 토글 + 거리/시간 임계 만족 시만 표시.
            // 짧은 드래그(스크롤바)는 line 안 보임, 의도적 긴 드래그(영역 강조)에 자동 fade in.
            if settings.isAnchoredLineEnabled, let origin = runtime.dragOrigin {
                AnchoredLineView(
                    origin: toLocal(origin),
                    current: localPos,
                    color: effectiveColor,
                    visible: runtime.anchoredLineVisible
                )
            }

            // 커서 링 — idle 시 즉시 제거하지 않고 opacity로 페이드 아웃.
            // 다시 움직이면 빠르게(easeMicro) 페이드 인, 정지하면 부드럽게(easeLong) 사라진다.
            if cursorOnScreen {
                CursorRingView(
                    position: localPos,
                    appearance: RingAppearance(settings: settings, effectiveColor: effectiveColor),
                    motion: RingMotion(runtime: runtime)
                )
                .opacity(runtime.isCursorVisible ? 1 : 0)
                .animation(runtime.isCursorVisible ? Tokens.Motion.easeMicro : Tokens.Motion.easeLong,
                           value: runtime.isCursorVisible)
                .zIndex(radialPreviewZ)   // 라디얼 중 링 설정 라이브 프리뷰 (크기·색·모양·투명도·두께)
            }

            // 정지 펄스 — 1.5초 정지 시 1회 ring shape 확장 fade
            ForEach(effects.idlePulseEffects, id: \.id) { effect in
                if screenFrame.contains(effect.position) {
                    IdlePulseView(position: toLocal(effect.position), color: effectiveColor, ringShape: settings.ringShape, speed: speed)
                }
            }

            // 드래그 각도 라벨 — 도면/일러스트레이션용. cursor 우상단 작은 라벨.
            if settings.isDragAngleLabelEnabled && runtime.isDragging && cursorOnScreen {
                let dragDistance: CGFloat = {
                    guard let origin = runtime.dragOrigin else { return 0 }
                    let dx = runtime.cursorPosition.x - origin.x
                    let dy = runtime.cursorPosition.y - origin.y
                    return sqrt(dx*dx + dy*dy)
                }()
                DragAngleLabel(position: localPos, angleRadians: runtime.dragAngle, distance: dragDistance)
            }
            // Radial Menu (⌃⌥Space hold) — 메인 8개 sector + 서브 fan (해당 sector 활성 시).
            // Radial Menu는 effects/돋보기보다 위 z-order로 렌더 — 아래 magnifier 블록 뒤로 이동 (v0.7.0)

            // 화면 좌표 인스펙터 (⌃⌥I 토글) — cursor 우하단에 Quartz(top-left) 시스템 좌표.
            if runtime.isInspectorActive && cursorOnScreen {
                let quartzY = (NSScreen.main?.frame.height ?? 0) - runtime.cursorPosition.y
                InspectorView(position: localPos, quartzGlobal: CGPoint(x: runtime.cursorPosition.x, y: quartzY))
                    .zIndex(radialPreviewZ)   // 라디얼 중 좌표 라이브 프리뷰 (📐 sector에서 토글)
            }

            // mouse-up 클릭 효과 모드의 press 표현은 **커서 링 자체**가 담당한다(CursorRingView가
            // runtime.ringClickScale을 반영 — 누를 때 수축 유지, 뗄 때 확장 pulse). 별도 후광 뷰 없음.

            // 클릭 파동
            ForEach(effects.clickEffects, id: \.id) { effect in
                if screenFrame.contains(effect.position) {
                    ClickRippleView(
                        position: toLocal(effect.position),
                        isRight: effect.isRight,
                        isDouble: effect.isDouble,
                        color: effectiveColor,
                        rightClickUsesRingColor: settings.rightClickUsesRingColor,
                        ringShape: settings.ringShape,
                        speed: speed
                    )
                }
            }

            // 더블클릭 버스트
            ForEach(effects.doubleClickEffects, id: \.id) { effect in
                if screenFrame.contains(effect.position) {
                    DoubleClickBurstView(position: toLocal(effect.position), color: effectiveColor, ringShape: settings.ringShape, speed: speed)
                }
            }

            // 휠 클릭 (button 2) — 회전 파동
            ForEach(effects.middleClickEffects, id: \.id) { effect in
                if screenFrame.contains(effect.position) {
                    MiddleClickEffectView(position: toLocal(effect.position), color: effectiveColor, ringShape: settings.ringShape, speed: speed)
                }
            }

            // 흔들기
            ForEach(effects.shakeEffects, id: \.id) { effect in
                if screenFrame.contains(effect.position) {
                    ShakeEffectView(position: toLocal(effect.position), color: effectiveColor, ringShape: settings.ringShape, speed: speed)
                }
            }

            // 스크롤 인디케이터
            if settings.isScrollIndicatorEnabled {
                ForEach(effects.scrollEffects, id: \.id) { effect in
                    if screenFrame.contains(effect.position) {
                        ScrollIndicatorView(
                            position: toLocal(effect.position),
                            isPositive: effect.isPositive,
                            isVertical: effect.isVertical,
                            magnitude: effect.magnitude,
                            speed: speed
                        )
                    }
                }
            }

            // 클립보드 인디케이터
            ForEach(effects.clipboardEffects, id: \.id) { effect in
                if screenFrame.contains(effect.position) {
                    ClipboardIndicatorView(position: toLocal(effect.position), emoji: effect.emoji)
                }
            }

            // 트랙패드 시스템 제스처 (4핀치 / 3·4 swipe) — MultitouchService 감지
            ForEach(effects.trackpadGestureEffects, id: \.id) { effect in
                if screenFrame.contains(effect.position) {
                    TrackpadGestureVisualView(
                        position: toLocal(effect.position),
                        gesture: effect.gesture,
                        softReveal: effect.softReveal,
                        color: effectiveColor,
                        speed: speed
                    )
                }
            }

            // 돋보기
            if runtime.isMagnifierActive && cursorOnScreen {
                MagnifierView(
                    // 렌즈를 이미지 캡처 시점 좌표에 그려 내용과 동기화(떨림 방지). 첫 프레임 전엔 cursor 위치.
                    position: toLocal(runtime.magnifierImage != nil ? runtime.magnifierImageCenter : runtime.cursorPosition),
                    image: runtime.magnifierImage,
                    size: settings.magnifierSize,
                    color: effectiveColor,
                    ringShape: settings.ringShape
                )
            }

            // Radial Menu (⌃⌥, toggle) — effects/돋보기 위에 표시. 사용자가 메뉴 활성 중 돋보기 토글해도 메뉴 가려지지 않음.
            // isRadialMenuVisible 기준 — 닫는 중(dismissing, isRadialMenuActive=false)에도 사라짐 애니를 위해 유지.
            if runtime.isRadialMenuVisible && screenFrame.contains(runtime.radialMenuCenter) {
                let currentValues: [String] = (0..<8).map { i in
                    CursorSettings.RadialMenuItem(rawValue: i)?.currentValue(settings: settings, runtime: runtime) ?? ""
                }
                let subActiveStates: [Bool]? = runtime.radialMenuSelectedSector.flatMap { sec in
                    CursorSettings.RadialMenuItem(rawValue: sec).map { item in
                        (0..<item.subCount).map { item.isSubCurrent(at: $0, settings: settings, runtime: runtime) }
                    }
                }
                // 활성 branch sub의 자식 강조 상태
                let subSubActiveStates: [Bool]? = {
                    guard let sec = runtime.radialMenuSelectedSector,
                          let sub = runtime.radialMenuSelectedSubItem,
                          let item = CursorSettings.RadialMenuItem(rawValue: sec),
                          sub < item.subItems.count,
                          let kids = item.subItems[sub].children else { return nil }
                    return (0..<kids.count).map { item.isSubSubCurrent(sub: sub, subSub: $0, settings: settings, runtime: runtime) }
                }()
                RadialMenuView(
                    center: toLocal(runtime.radialMenuCenter),
                    selectedSector: runtime.radialMenuSelectedSector,
                    selectedSubItem: runtime.radialMenuSelectedSubItem,
                    selectedSubSubItem: runtime.radialMenuSelectedSubSubItem,
                    currentValues: currentValues,
                    subActiveStates: subActiveStates,
                    subSubActiveStates: subSubActiveStates,
                    showHelp: runtime.radialMenuShowHelp,
                    showDesc: runtime.radialMenuShowDesc,
                    dismissing: runtime.radialMenuDismissing
                )
                // (메뉴 중 cursor 위치를 알리던 14pt 흰 ring은 제거했다 — 커서 링이 이제 메뉴 위에
                //  그려지므로(radialPreviewZ) 위치 단서 역할을 대신한다. 둘을 함께 두면 링 안에
                //  작은 원이 겹쳐 보여 산만하다.)
            }

            // 그리기 (⌃⌥D) — 도형 + 진행 중 stroke. radial menu·spotlight·magnifier 위에 그려짐.
            ForEach(drawing.shapes) { shape in
                DrawnShapeView(shape: shape, screenFrame: screenFrame)
            }
            if let current = drawing.currentShape {
                DrawnShapeView(shape: current, screenFrame: screenFrame)
            }
            // 그리기 모드 활성 시 cursor 위치에 작은 + 인디케이터 (펜 모드 시각 단서)
            if drawing.isDrawingModeActive && cursorOnScreen {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .shadow(color: .black.opacity(0.6), radius: 2)
                    .position(localPos)
                    .allowsHitTesting(false)
            }

            // 좌측 하단 toolbar — 그리기 모드 활성 중. Cursor 있는 screen에만 표시 (multi-monitor 시 따라옴).
            // 위치는 settings.drawingToolbar(Leading/Bottom)으로 persist — 사용자가 drag handle로 이동.
            // Modern Option B: 라벨/cheat 제거. 모디파이어/단축키는 onboarding capsule + 도구 클릭 알림으로 전달.
            if drawing.isDrawingModeActive && screenFrame.contains(runtime.cursorPosition) {
                VStack {
                    Spacer()
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 8) {
                            // First-time onboarding capsule — 첫 5회만, 6초간. 모디파이어 + 단축키 전체 cheat.
                            if drawing.showOnboarding {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("⇧ 직선 · ⌥ 화살표 · ⌘ 사각형 · ⌘⇧ 타원 · ⌘⌥ 형광펜 · ⇧⌥+클릭 뱃지")
                                    Text("[ / ] 두께 · ⌃⌥1~7 색 · ⌃⌥C 순환 · ⌘Z 되돌리기 · ESC 닫기")
                                        .foregroundColor(.white.opacity(0.75))
                                }
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(RoundedRectangle(cornerRadius: 10).fill(.regularMaterial))
                                .environment(\.colorScheme, .dark)
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(effectiveColor.opacity(0.6), lineWidth: 1))
                                .shadow(color: .black.opacity(0.3), radius: 8, y: 2)
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                            }
                            // 툴바 강조색은 **펜 색** — 선택된 도구·두께·색 dot이 모두 펜 색으로 통일돼
                            // "지금 이 색으로 그린다"가 한눈에 보인다. 커서 링 색과는 무관.
                            DrawingToolbarView(drawing: drawing, settings: settings,
                                               accentColor: settings.effectiveDrawingColor)
                        }
                        .animation(.easeOut(duration: 0.2), value: drawing.showOnboarding)
                        .padding(.leading, settings.drawingToolbarLeading)
                        .padding(.bottom, settings.drawingToolbarBottom)
                        Spacer()
                    }
                }
                .onPreferenceChange(ToolFramePreference.self) { frames in
                    drawing.toolbarFrames = frames.mapValues { swiftUIToCocoa($0) }
                }
                .onPreferenceChange(ThicknessFramePreference.self) { frames in
                    drawing.thicknessFrames = frames.mapValues { swiftUIToCocoa($0) }
                }
                .onPreferenceChange(ColorFramePreference.self) { frames in
                    drawing.colorFrames = frames.mapValues { swiftUIToCocoa($0) }
                }
                .onPreferenceChange(DragHandleFramePreference.self) { frame in
                    drawing.dragHandleFrame = swiftUIToCocoa(frame)
                }
                .onPreferenceChange(ToolbarSizePreference.self) { size in
                    drawing.toolbarSize = size
                }
            }

            // 키스트로크 / 상태 알림 (항상 트리에 포함 - 비활성 시 알림도 표시되어야 함)
            KeystrokeDisplayView(
                text: keystroke.keystrokeText,
                isVisible: keystroke.isKeystrokeVisible,
                position: CGPoint(x: screenFrame.width / 2, y: screenFrame.height - 80)
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    private func toLocal(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x - screenFrame.minX, y: screenFrame.maxY - p.y)
    }

    /// SwiftUI .global frame(top-left origin within overlay window) → Cocoa global rect(bottom-left).
    /// Overlay window는 screenFrame과 일치하므로 변환식: cocoaY = screenFrame.maxY - swiftuiMaxY.
    private func swiftUIToCocoa(_ f: CGRect) -> CGRect {
        CGRect(
            x: screenFrame.minX + f.minX,
            y: screenFrame.maxY - f.maxY,
            width: f.width,
            height: f.height
        )
    }
}

// MARK: - 스포트라이트

/// 커서 주변만 밝히고 나머지를 어둡게 덮는 무대 조명. 밝은 영역은 **커서 링 모양**(`shape`)을 따라간다(16회차).
///
/// **모양별 두 렌더 경로** (`Tokens.Spotlight` 주석에 근거 상세):
/// - `.circle` — 기존 `Canvas` + `.radialGradient` 그대로. 원형 동심 램프가 원을 정확히 표현하므로
///   **무회귀**이고, 가장 흔한 기본 모양에서 offscreen blur 비용도 지지 않는다.
/// - 그 외 — 전체 dim 위에 `shape.anyShape`를 `destinationOut`으로 뚫고, 뚫는 레이어에 gaussian
///   `blur`를 걸어 페더를 만든다. radialGradient는 원형 램프라 마름모·육각형 외곽선을 못 따라가고
///   (`RingFill.gradient`의 15회차 한계와 동일), Canvas에서 동심 path를 N겹 겹치는 근사는 밴딩이
///   남는다. 뷰 합성 + blur는 임의 모양에 진짜 소프트 경계를 주고 CALayer 필터라 GPU 가속이다
///   (`CursorRingView` 글로우 중심 구멍이 쓰는 것과 같은 검증된 destinationOut 합성 패턴).
///
/// 두 경로의 페이드 밴드는 `[core, core+feather]`로 **일치**한다 — 순수함수(`coreRadius`/`featherWidth`/
/// `gradient*`/`cutout*`)가 공유 기하를 계산하고 View는 호출만 한다(unit test: `SpotlightShapeTests`).
struct SpotlightView: View {
    let position: CGPoint
    let radius: CGFloat
    let isActive: Bool
    let cursorOnScreen: Bool
    let edgeSoftness: CGFloat   // 0=선명한 경계, 1=중심부터 fade(매우 부드러움)
    let shape: CursorSettings.RingShape   // 밝은 영역이 따라갈 커서 링 모양 (설정 `ringShape` 그대로)

    // Mousepose식 부드러운 등장/퇴장. phase(0…1)가 dim 밝기와 반경을 함께 스케일한다.
    // Canvas는 withAnimation @State 보간을 매 프레임 redraw하지 않으므로, Timer로 phase @State를
    // 직접 갱신한다. (TimelineView(paused:)는 정지 상태에서 경계·반경 등 prop 변경을 redraw하지
    // 않아 "경계 슬라이더가 안 먹는" 문제가 있었다. @State 갱신 + prop 변경 모두 정상 redraw된다.)
    @State private var phase: CGFloat = 0
    @State private var animTimer: Timer?

    private var duration: Double { Tokens.Motion.easeLongDuration }

    var body: some View {
        // 애니메이션 훅은 **컨테이너**에 단다 — 모양이 바뀌어 자식 뷰가 교체돼도 onAppear가 다시 불려
        // phase가 튀지 않게(기존 등장/퇴장 동작 보존).
        ZStack {
            if shape == .circle {
                circleCutout            // 무회귀 경로 — 항상 마운트(끌 때 애니를 보려면)
            } else if phase > 0.001 {
                shapedCutout            // 꺼진 상태에선 언마운트 — 전체화면 compositingGroup 비용 회피
            }
        }
        .onAppear { phase = isActive ? 1 : 0 }
        .onChange(of: isActive) { active in animate(to: active ? 1 : 0) }
        .onDisappear { animTimer?.invalidate() }
    }

    /// [circle] 어두운 영역을 radialGradient로 직접 그린다 — 중심(코어)은 투명(밝음), 바깥으로 갈수록 dim.
    /// 코어(radius)는 완전히 밝게 유지하고 edgeSoftness만큼 바깥으로 fade를 확장 → 경계가 깃털처럼 번진다.
    /// (.clear blendMode로 "뚫는" 방식은 **Canvas에서** 중간 알파가 부드럽게 안 나와서 직접 그림.
    /// 아래 `shapedCutout`은 Canvas가 아니라 뷰 합성이라 이 제약을 받지 않는다.)
    private var circleCutout: some View {
        Canvas { context, size in
            guard phase > 0.001 else { return }   // 꺼진 상태 — 아무것도 그리지 않음
            let dimColor = Tokens.Surface.dim.opacity(Double(phase))
            let full = Path(CGRect(origin: .zero, size: size))
            guard cursorOnScreen else {           // 커서가 화면 밖이면 전체 dim만
                context.fill(full, with: .color(dimColor))
                return
            }
            let coreR = Self.coreRadius(radius: radius, phase: phase)
            let featherR = Self.featherWidth(radius: radius, edgeSoftness: edgeSoftness, phase: phase)
            let outerR = Self.gradientOuterRadius(coreRadius: coreR, featherWidth: featherR)
            let coreLoc = Self.gradientCoreLocation(coreRadius: coreR, featherWidth: featherR)
            context.fill(
                full,
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .clear, location: coreLoc),
                        .init(color: dimColor, location: 1.0)
                    ]),
                    center: position, startRadius: 0, endRadius: outerR
                )
            )
            // radialGradient는 endRadius 밖을 마지막 stop(dimColor)으로 채우므로 화면 전체가 어두워진다.
        }
    }

    /// [circle 외] 전체 dim 위에 링 모양을 `destinationOut`으로 뚫는다 — 결과 알파 = dim×(1−모양알파)라
    /// 모양 안쪽은 완전히 밝고 경계는 blur가 만든 gaussian 램프로 dim에 녹는다.
    ///
    /// **60Hz 주의:** `blur`는 컷아웃 **모양 프레임**(2r 남짓)에만 걸고 그 뒤에 `position`한다 —
    /// 순서를 뒤집으면 전체화면 레이어를 매 프레임 블러하게 된다. 커서 이동 시 바뀌는 건 위치뿐이라
    /// blur 결과는 CALayer가 재사용한다. dim은 단색 Rectangle이라 비용이 사실상 없다.
    private var shapedCutout: some View {
        let coreR = Self.coreRadius(radius: radius, phase: phase)
        let featherR = Self.featherWidth(radius: radius, edgeSoftness: edgeSoftness, phase: phase)
        let diameter = Self.cutoutDiameter(coreRadius: coreR, featherWidth: featherR)
        return ZStack {
            Rectangle().fill(Tokens.Surface.dim.opacity(Double(phase)))
            if cursorOnScreen {   // 커서가 화면 밖이면 뚫지 않고 전체 dim만
                shape.anyShape
                    .fill(Color.black)   // destinationOut은 알파만 쓰므로 색은 무관 — 글로우 구멍과 동일
                    .frame(width: diameter, height: diameter)
                    .blur(radius: Self.cutoutBlurRadius(featherWidth: featherR))
                    .position(position)
                    .blendMode(.destinationOut)
            }
        }
        .compositingGroup()   // blend를 이 뷰에 격리 (아래 깔린 바탕화면까지 뚫지 않게)
    }

    /// phase를 target까지 easeInOut으로 보간. ~60fps Timer로 @State를 갱신해 Canvas를 redraw.
    private func animate(to target: CGFloat) {
        animTimer?.invalidate()
        let start = phase
        let begin = Date()
        let dur = duration
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { t in
            let p = min(1, Date().timeIntervalSince(begin) / dur)
            let eased = p < 0.5 ? 2 * p * p : 1 - pow(-2 * p + 2, 2) / 2   // easeInOut
            phase = start + (target - start) * CGFloat(eased)
            if p >= 1 { phase = target; t.invalidate() }
        }
        // .common 모드 — 메뉴 트래킹·드래그 중에도 애니메이션이 멈추지 않게.
        RunLoop.main.add(timer, forMode: .common)
        animTimer = timer
    }
}

// MARK: - 스포트라이트 순수 기하 (모양 무관 공유 + 모양 컷아웃)
//
// 두 렌더 경로(원=radialGradient / 그 외=blur 컷아웃)가 **같은 페이드 밴드** `[core, core+feather]`를
// 쓰도록 기하를 한 곳에 모은다. GUI 없이 unit test 가능(`SpotlightShapeTests`).
// (cluxo-swift-patterns: 계산은 static func으로 빼고 View는 호출만 한다.)
extension SpotlightView {

    /// **완전히 밝은** 코어 반지름 — 사용자 반경을 등장/퇴장 `phase`로 스케일. 방어: 음수·1 초과 clamp.
    static func coreRadius(radius: CGFloat, phase: CGFloat) -> CGFloat {
        max(0, radius) * max(0, min(1, phase))
    }

    /// 코어 바깥으로 dim까지 fade하는 **페더 밴드 폭**. `coreRadius × edgeSoftness`
    /// (= `radius × edgeSoftness × phase` — 기존 식과 동일). 방어: edgeSoftness `[0,1]` clamp.
    static func featherWidth(radius: CGFloat, edgeSoftness: CGFloat, phase: CGFloat) -> CGFloat {
        coreRadius(radius: radius, phase: phase) * max(0, min(1, edgeSoftness))
    }

    /// [circle] `.radialGradient`의 `endRadius` — 밴드 바깥 끝(`core + feather`). 0 나눗셈 방어로 하한 0.1.
    static func gradientOuterRadius(coreRadius: CGFloat, featherWidth: CGFloat) -> CGFloat {
        max(coreRadius + featherWidth, 0.1)
    }

    /// [circle] 코어 stop의 정규화 위치(0…0.999) — 여기까지 완전 투명, 그 밖은 dim으로 fade.
    /// `edgeSoftness = 0`이면 1.0이 되어 stop이 겹치므로 0.999로 clamp(선명한 경계).
    static func gradientCoreLocation(coreRadius: CGFloat, featherWidth: CGFloat) -> CGFloat {
        let outer = gradientOuterRadius(coreRadius: coreRadius, featherWidth: featherWidth)
        return max(0, min(0.999, coreRadius / outer))
    }

    /// [circle 외] `destinationOut`으로 뚫을 모양의 **지름**. 모양 외곽선을 페이드 밴드 **중심**에 둔다:
    /// 반지름 = `core + feather × Tokens.Spotlight.featherCenterFraction`. blur가 이 외곽선을 양쪽으로
    /// 번지게 하므로 밝은 끝이 `core`, dim 시작이 `core + feather`가 된다(`cutoutBlurRadius`와 짝).
    static func cutoutDiameter(coreRadius: CGFloat, featherWidth: CGFloat) -> CGFloat {
        2 * max(0, coreRadius + max(0, featherWidth) * Tokens.Spotlight.featherCenterFraction)
    }

    /// [circle 외] 컷아웃 레이어 gaussian blur 반경(σ) = `feather × Tokens.Spotlight.featherBlurFactor`.
    /// 스텝 엣지는 ±2σ에 걸쳐 번지므로 밴드 폭이 정확히 `feather`가 된다. softness 0이면 0 → 선명한 경계.
    static func cutoutBlurRadius(featherWidth: CGFloat) -> CGFloat {
        max(0, featherWidth) * Tokens.Spotlight.featherBlurFactor
    }
}

// MARK: - 앵커 라인 (#17)

/// 드래그 시작점에 작은 dot + 시작점→현재 위치 점선. 디자인·CAD 툴 느낌.
/// 드래그 종료 시 0.3초 fade out (CursorRuntimeState.endDrag가 dragOrigin nil 처리).
struct AnchoredLineView: View {
    let origin: CGPoint
    let current: CGPoint
    let color: Color
    let visible: Bool   // CursorRuntimeState.anchoredLineVisible — 거리/시간 임계 통과 시만 true

    var body: some View {
        ZStack {
            // 점선 라인
            Path { p in
                p.move(to: origin)
                p.addLine(to: current)
            }
            .stroke(
                color.opacity(visible ? 0.65 : 0),
                style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [6, 4])
            )
            // 시작점 dot — 작은 원 + glow
            Circle()
                .fill(color.opacity(visible ? 0.85 : 0))
                .frame(width: 8, height: 8)
                .shadow(color: color.opacity(visible ? 0.6 : 0), radius: 4)
                .position(origin)
        }
        .animation(.easeOut(duration: 0.3), value: visible)
        .allowsHitTesting(false)
    }
}

// MARK: - 커서 트레일 / 코멧 테일

/// 커서 트레일과 코멧 테일(#18)의 공용 렌더러. 굵기·글로우만 `Tokens.TrailStroke`로 갈린다.
///
/// 샘플 점들을 **Catmull-Rom 곡선**으로 잇는다 (`TrailGeometry`). 직선으로 이으면 ~15Hz
/// 샘플링 탓에 빠른 손동작이 각진 폴리라인으로 보인다.
///
/// SwiftUI input(points/screenFrame)이 변경될 때만 body 호출됨.
/// cursorPosition 등 다른 @Published 변경 시는 재계산되지 않아 비용 절감.
struct TrailCanvas: View {
    let points: [EffectsState.TrailPoint]
    let screenFrame: CGRect
    let color: Color
    let stroke: Tokens.TrailStroke

    var body: some View {
        Canvas { context, _ in
            let positions = TrailGeometry.canvasPositions(
                points.map(\.position), screenFrame: screenFrame
            )
            let count = positions.count
            guard count >= 2 else { return }

            // 구간마다 굵기·투명도가 달라서(꼬리→머리) 통짜 Path가 아니라 조각으로 그린다.
            //
            // **lineCap은 .butt이어야 한다.** .round면 이음새에서 세그먼트 i의 끝 캡과 i+1의
            // 시작 캡이 같은 자리에 겹쳐, 반투명 색이 두 번 합성돼(a₁+a₂(1-a₁) > a₁) 샘플 점마다
            // 밝은 점이 찍힌다. Catmull-Rom은 접선 연속(C1)이라 이웃 세그먼트의 이음새 접선이
            // 동일하고, butt 캡은 접선에 수직이므로 **정확히 맞닿는다** — 겹침도 틈도 없다.
            // (직선 세그먼트였다면 굽은 곳에서 쐐기 틈이 생겨 .round가 필요했다.)
            for i in 0..<(count - 1) {
                let t = Double(i + 1) / Double(count)  // 0=꼬리, 1=머리
                let alpha = t * t                       // 2차 감쇠 — 꼬리 쪽 빠르게 사라짐
                let coreW = stroke.coreWidth(at: t)
                let seg = TrailGeometry.segment(positions, at: i)

                func band(_ extraWidth: CGFloat, _ opacity: Double) {
                    context.stroke(seg, with: .color(color.opacity(opacity)),
                                   style: StrokeStyle(lineWidth: coreW + extraWidth, lineCap: .butt))
                }
                // 외곽 글로우 → 중간 글로우 → 이너 글로우 → 코어
                band(stroke.glowWidths.outer, alpha * stroke.glowOpacities.outer)
                band(stroke.glowWidths.mid,   alpha * stroke.glowOpacities.mid)
                band(stroke.glowWidths.inner, alpha * stroke.glowOpacities.inner)
                band(0,                       min(1.0, alpha + stroke.coreOpacityBoost))
            }
        }
    }
}

// MARK: - 커서 링

// MARK: - 도넛 채우기 Shape (even-odd rule로 안쪽 잘라냄)

struct DonutFillShape: Shape {
    let innerDiameter: CGFloat
    let ringShape: CursorSettings.RingShape

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let inset = (rect.width - innerDiameter) / 2
        let innerRect = rect.insetBy(dx: inset, dy: inset)
        switch ringShape {
        case .circle:
            path.addEllipse(in: rect)
            path.addEllipse(in: innerRect)
        case .squircle:
            path.addPath(RoundedRectangle(cornerRadius: rect.width * 0.28, style: .continuous).path(in: rect))
            path.addPath(RoundedRectangle(cornerRadius: innerRect.width * 0.28, style: .continuous).path(in: innerRect))
        case .rhombus:
            path.addPath(RhombusShape().path(in: rect))
            path.addPath(RhombusShape().path(in: innerRect))
        case .hexagon:
            path.addPath(RoundedHexagonShape().path(in: rect))
            path.addPath(RoundedHexagonShape().path(in: innerRect))
        }
        return path
    }
}

private extension CGPoint {
    /// self에서 p 방향으로 t(0~1) 비율만큼 이동한 점.
    func lerp(to p: CGPoint, t: CGFloat) -> CGPoint {
        CGPoint(x: x + (p.x - x) * t, y: y + (p.y - y) * t)
    }
}

/// 다각형 꼭지점 배열을 모서리 라운딩한 닫힌 path. 각 꼭지점을 control point로 한 quadratic
/// curve로 부드럽게 깎는다. cornerFraction은 인접 꼭지점까지 거리 대비 라운딩 비율(0~0.5).
func roundedPolygonPath(_ verts: [CGPoint], cornerFraction: CGFloat) -> Path {
    var path = Path()
    let n = verts.count
    guard n >= 3 else { return path }
    for i in 0..<n {
        let curr = verts[i]
        let prev = verts[(i + n - 1) % n]
        let next = verts[(i + 1) % n]
        let start = curr.lerp(to: prev, t: cornerFraction)
        let end = curr.lerp(to: next, t: cornerFraction)
        if i == 0 { path.move(to: start) } else { path.addLine(to: start) }
        path.addQuadCurve(to: end, control: curr)
    }
    path.closeSubpath()
    return path
}

/// 둥근 마름모 — 4꼭지점을 모서리 라운딩. (이름은 호환 위해 유지; v1.1.5부터 둥근 형태)
struct RhombusShape: Shape {
    func path(in rect: CGRect) -> Path {
        let verts = [
            CGPoint(x: rect.midX, y: rect.minY),   // 위
            CGPoint(x: rect.maxX, y: rect.midY),   // 오른쪽
            CGPoint(x: rect.midX, y: rect.maxY),   // 아래
            CGPoint(x: rect.minX, y: rect.midY),   // 왼쪽
        ]
        return roundedPolygonPath(verts, cornerFraction: 0.2)
    }
}

/// 둥근 육각형 — pointy-top(위·아래가 꼭지점). 정육각형을 rect에 맞춰 라운딩.
struct RoundedHexagonShape: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX, cy = rect.midY
        let r = min(rect.width, rect.height) / 2
        let verts: [CGPoint] = (0..<6).map { i in
            let angle = (-90.0 + 60.0 * Double(i)) * .pi / 180   // -90°(위)부터 시계방향 60°씩
            return CGPoint(x: cx + r * CGFloat(cos(angle)), y: cy + r * CGFloat(sin(angle)))
        }
        return roundedPolygonPath(verts, cornerFraction: 0.28)
    }
}

/// 둥근 사각형 — cornerRadius를 frame 크기 비율(28%)로 잡아 ring과 동일 외형. 효과에 재사용.
struct SquircleShape: Shape {
    func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: rect.width * 0.28, style: .continuous).path(in: rect)
    }
}

/// 방사형 눈금 링 — 등간격 방사 tick mark(다이얼/게이지). `count`개 눈금을 각 각도에서 **그 모양의 외곽선**까지
/// 그린다(바깥 끝=외곽선, 안쪽 끝=외곽선−`length`). 14회차: 원 전용이던 눈금을 **전 모양**으로 확장 —
/// 각도는 균일, 바깥 반경만 `RingFillGeometry.outlineRadius`(모양별 ray-외곽선 교차)가 모양마다 다르게 준다.
/// 눈금 각도·반지름·외곽선 교차는 순수함수 `RingFillGeometry`가 계산(unit test). stroke lineWidth·색은 호출부.
struct RadialTicksShape: Shape {
    var count: Int
    var length: CGFloat
    var shape: CursorSettings.RingShape
    /// squircle 모서리 반경(호출부가 `size × 0.28` 주입). 그 외 모양은 outlineRadius에서 무시된다.
    var cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let size = min(rect.width, rect.height)
        for a in RingFillGeometry.tickAngles(count: count) {
            // 각도 a에서 모양 외곽선까지의 반경 → 그 지점에서 안쪽으로 length만큼이 눈금 한 개.
            let outer = RingFillGeometry.outlineRadius(shape: shape, angle: a, size: size, cornerRadius: cornerRadius)
            let (innerR, outerR) = RingFillGeometry.tickRadii(outerRadius: outer, length: length)
            let cosA = CGFloat(cos(a)), sinA = CGFloat(sin(a))
            path.move(to: CGPoint(x: center.x + innerR * cosA, y: center.y + innerR * sinA))
            path.addLine(to: CGPoint(x: center.x + outerR * cosA, y: center.y + outerR * sinA))
        }
        return path
    }
}

extension CursorSettings.RingShape {
    /// 클릭·버스트·흔들기·휠클릭 등 모든 효과가 ring shape를 따라가도록 재사용하는 type-erased Shape.
    var anyShape: AnyShape {
        switch self {
        case .circle:   return AnyShape(Circle())
        case .squircle: return AnyShape(SquircleShape())
        case .rhombus:  return AnyShape(RhombusShape())
        case .hexagon:  return AnyShape(RoundedHexagonShape())
        }
    }
}

/// 링의 정적 외형 (settings에서 파생). 옵션 추가 시 호출부 영향 없이 여기에만 한 줄 추가.
struct RingAppearance {
    let color: Color
    let size: CGFloat
    let shape: CursorSettings.RingShape
    let borderStyle: CursorSettings.RingBorderStyle
    let fillStyle: CursorSettings.RingFillStyle
    let opacity: Double
    let borderWeight: CursorSettings.BorderWeight
    let isPerspectiveWarping: Bool
    let hasInnerRing: Bool
    let isRingFillEnabled: Bool
    let isGlowEnabled: Bool
    let glowIntensity: Double
    let isVelocityStretchEnabled: Bool
    let velocityStretchIntensity: Double

    @MainActor
    init(settings: CursorSettings, effectiveColor: Color) {
        self.color = effectiveColor
        self.size = settings.ringSize.diameter
        self.shape = settings.ringShape
        self.borderStyle = settings.ringBorderStyle
        self.fillStyle = settings.ringFillStyle
        self.opacity = settings.ringOpacity
        self.borderWeight = settings.borderWeight
        self.isPerspectiveWarping = settings.isPerspectiveWarping
        self.hasInnerRing = settings.hasInnerRing
        self.isRingFillEnabled = settings.isRingFillEnabled
        self.isGlowEnabled = settings.isGlowEnabled
        self.glowIntensity = settings.glowIntensity
        self.isVelocityStretchEnabled = settings.isVelocityStretchEnabled
        self.velocityStretchIntensity = settings.velocityStretchIntensity
    }
}

/// 링의 동적 모션 (runtime에서 파생). 클릭/드래그/glow 등 매 frame 변하는 값.
struct RingMotion {
    let clickScale: CGFloat
    let clickTiltX: Double      // 상하(X축) — 여닫이 press, 방향=상하 (유지)
    let clickTiltY: Double      // 좌우(Y축) — 여닫이 press, 방향=좌우 (유지)
    let isDragging: Bool
    let dragAngle: Double
    let dragVelocity: CGFloat  // pt/s, #14 Speed Glow용
    let glowMultiplier: Double

    @MainActor
    init(runtime: CursorRuntimeState) {
        self.clickScale = runtime.ringClickScale
        self.clickTiltX = runtime.ringClickTiltX
        self.clickTiltY = runtime.ringClickTiltY
        self.isDragging = runtime.isDragging
        self.dragAngle = runtime.dragAngle
        self.dragVelocity = runtime.dragVelocity
        self.glowMultiplier = runtime.glowMultiplier
    }
}

struct CursorRingView: View {
    let position: CGPoint
    let appearance: RingAppearance
    let motion: RingMotion

    @State private var breathingScale: CGFloat = 0.94

    /// 바깥 링 베이스 스트로크 — 테두리 스타일(`borderStyle`)이 dash 패턴을 결정한다(15회차 축 분리: dash가
    /// 채움이 아니라 테두리 축으로 이동). 채움(gradient/radialTicks)과 **직교**하므로 이 스트로크는 채움과 무관하게
    /// 항상 그려진다(gradient 채움이어도 테두리는 유지).
    /// - `.solid`: 실선(dash 없음).
    /// - `.dashed`/`.dotted`: `RingFillGeometry.dashPattern`이 계산. dotted는 round cap으로 점이 된다.
    private var strokeStyle: StrokeStyle {
        let lw = appearance.borderWeight.lineWidth
        switch appearance.borderStyle {
        case .solid:
            return StrokeStyle(lineWidth: lw, lineCap: .round)
        case .dashed, .dotted:
            return StrokeStyle(
                lineWidth: lw,
                lineCap: appearance.borderStyle == .dotted ? .round : .butt,
                dash: RingFillGeometry.dashPattern(for: appearance.borderStyle, lineWidth: lw)
            )
        }
    }

    /// [gradient] 동심 도넛 밴드 — 그 **모양(RingShape)의 도넛 밴드를 바깥→안쪽으로 여러 겹** 그리며 알파를
    /// 낮춰 외곽선을 정확히 따라가는 페이드를 만든다(15회차 — RadialGradient 원형 램프의 비-원 어긋남 해결).
    /// 밴드 지름·알파는 순수함수 `RingFillGeometry.gradientBandDiameters`/`gradientBandOpacity`가 계산(unit test).
    /// 밴드는 인접(비겹침) 도넛이라 알파 누적이 없고, 안쪽 밴드가 innerSize에서 끝나 중심은 투명(중심 안 채움).
    @ViewBuilder
    private var gradientDonutBands: some View {
        let layers = Tokens.RingFill.gradientLayers
        ForEach(0..<layers, id: \.self) { i in
            let d = RingFillGeometry.gradientBandDiameters(
                index: i, layers: layers, outerSize: appearance.size, innerSize: innerSize)
            let alpha = RingFillGeometry.gradientBandOpacity(
                index: i, layers: layers,
                centerOpacity: Tokens.RingFill.gradientCenterOpacity,
                edgeOpacity: Tokens.RingFill.gradientEdgeOpacity)
            DonutFillShape(innerDiameter: d.inner, ringShape: appearance.shape)
                .fill(appearance.color.opacity(appearance.opacity * alpha), style: FillStyle(eoFill: true))
                .frame(width: d.outer, height: d.outer)
        }
    }

    private var innerStrokeStyle: StrokeStyle {
        let lw = appearance.borderWeight.lineWidth * 0.55
        return StrokeStyle(lineWidth: lw, lineCap: .round)
    }

    private var innerSize: CGFloat { appearance.size * 0.76 }

    /// 링에 적용할 X축 3D 기울기 — 설정(원근 왜곡)만 반영한다.
    /// (클릭 순간 위아래 틸트는 2026-07-26 제거. 상하 press 틸트 `ringClickTiltX`는 별개 채널/모디파이어라
    /// 여기에 합산하지 않는다.) 순수 함수로 분리해 unit test한다 (body는 이 함수를 호출만 한다).
    /// #16 Velocity Stretch — 드래그 속도(0~1 정규화)와 사용자 강도로 링의 x/y 비대칭 배율을 계산.
    ///
    /// **속도에 완전 비례**한다: `velocityRatio=0`이면 `(1.0, 1.0)`=원을 돌려줘 정지·미세 이동·클릭 시
    /// 왜곡이 없다(트랙패드 클릭 미세 이동으로 `isDragging`이 켜져도 원 유지 — 클릭 왜곡 근본 해결).
    /// 속도가 오를수록 x는 늘고 y는 준다. 토글 OFF(`enabled=false`)거나 드래그 아님이면 항상 `(1.0, 1.0)`.
    /// 강도는 최대 편차에 곱해진다(강도 0=편차 없음, 기본 1.0=현행 max와 픽셀 동일).
    /// body는 이 함수를 호출만 한다 — 순수 함수라 unit test.
    /// - Returns: (x배율, y배율). x≥1.0, 0<y≤1.0 (기본 강도·최대 속도에서 1.5 / 0.7).
    static func velocityStretch(isDragging: Bool, enabled: Bool,
                                velocityRatio: CGFloat, intensity: Double) -> (x: CGFloat, y: CGFloat) {
        guard isDragging, enabled else { return (1.0, 1.0) }
        let r = max(0, min(1, velocityRatio))      // 방어적 clamp (호출부도 clamp하지만 순수함수 단독 계약)
        let i = CGFloat(max(0, intensity))
        let x = 1.0 + Tokens.VelocityStretch.xDeviation * r * i
        let y = 1.0 - Tokens.VelocityStretch.yDeviation * r * i
        return (x, y)
    }

    static func totalTilt(isPerspectiveWarping: Bool) -> Double {
        isPerspectiveWarping ? Tokens.Tilt.warp : 0
    }

    /// glow 한 겹의 최종 불투명도(0~1 clamp). baseline = 계수 × 사용자 강도, 여기에 링 불투명도와
    /// **동적 `glowMultiplier`**(idle·드래그속도 boost)를 곱한다 → `baseline × glowMultiplier` 구조.
    /// 강도 기본값(`Tokens.Glow.intensityDefault`=1.0)이면 강도 도입 이전 식
    /// `min(1, 계수 × 링불투명도 × glowMultiplier)`과 **정확히 동일**(계수에 1.0 곱). 강도에 대해
    /// 단조 비감소(clamp가 단조성 보존). body는 이 함수를 호출만 한다. 순수 함수라 unit test.
    static func glowLayerOpacity(coefficient: Double, ringOpacity: Double,
                                 glowMultiplier: Double, intensity: Double) -> Double {
        min(1, coefficient * intensity * ringOpacity * glowMultiplier)
    }

    /// 링 스트로크를 그린다. `content`는 스트로크 발색(ShapeStyle) — 단색(안쪽 링·solid 바깥 링) 또는
    /// 굵기 방향 그라디언트(gradient 스타일 바깥 링). 색 결정은 호출부, 여기선 모양별 stroke만.
    @ViewBuilder
    private func ringShape(diameter: CGFloat, style: StrokeStyle, content: AnyShapeStyle) -> some View {
        switch appearance.shape {
        case .circle:
            Circle()
                .stroke(content, style: style)
                .frame(width: diameter, height: diameter)
        case .squircle:
            RoundedRectangle(cornerRadius: diameter * 0.28, style: .continuous)
                .stroke(content, style: style)
                .frame(width: diameter, height: diameter)
        case .rhombus:
            RhombusShape()
                .stroke(content, style: style)
                .frame(width: diameter, height: diameter)
        case .hexagon:
            RoundedHexagonShape()
                .stroke(content, style: style)
                .frame(width: diameter, height: diameter)
        }
    }

    var body: some View {
        // #14 Speed Glow — 드래그 속도(pt/s)를 0~1 정규화해 glow에 추가 boost.
        // 1000pt/s에서 +1.5 boost (총 glow multiplier가 약 2배). clamping으로 over-boost 회피.
        let velocityRatio: CGFloat = min(1.0, motion.dragVelocity / 1000.0)
        let speedBoost: Double = motion.isDragging ? Double(velocityRatio) * 1.5 : 0
        let glowM = motion.glowMultiplier + speedBoost

        // #16 Velocity Stretch — jelly stretch를 속도에 **완전 비례**. 속도 0(정지·미세 이동·클릭)이면 원,
        // 빠를수록 타원. 토글·강도는 설정(appearance). 매핑은 순수함수 `velocityStretch`(unit test).
        let stretch = Self.velocityStretch(
            isDragging: motion.isDragging,
            enabled: appearance.isVelocityStretchEnabled,
            velocityRatio: velocityRatio,
            intensity: appearance.velocityStretchIntensity
        )

        let g = CGFloat(glowM)
        let glowBase = appearance.borderWeight.lineWidth * Tokens.Glow.widthFactor + Tokens.Glow.widthBase
        // 사용자 강도(baseline). 3겹 불투명도에 계수와 함께 곱해진다 — 반경은 glowMultiplier가 담당(강도 무관).
        let gi = appearance.glowIntensity
        let totalTilt = Self.totalTilt(
            isPerspectiveWarping: appearance.isPerspectiveWarping
        )
        let glowEnabled = appearance.isGlowEnabled
        ZStack {
            // 채움·테두리는 **직교 축**(15회차)이라 조합해 그린다: (채움 fill 레이어) → (테두리 stroke) 순.
            // fill을 아래, stroke를 위로 깔아 그라디언트/도넛 채움 위에 테두리가 또렷하게 얹힌다.

            // 균일 도넛 채우기 (inner~outer 사이 반투명 fill) — 토글(`isRingFillEnabled`) 독립.
            // gradient 채움과는 배타(같은 도넛 영역을 겹쳐 칠하면 옅음이 0.18 floor로 뭉개짐) — gradient면 건너뛴다.
            if appearance.isRingFillEnabled && appearance.fillStyle != .gradient {
                DonutFillShape(innerDiameter: innerSize, ringShape: appearance.shape)
                    .fill(appearance.color.opacity(appearance.opacity * 0.18), style: FillStyle(eoFill: true))
                    .frame(width: appearance.size, height: appearance.size)
            }
            // [gradient 채움] 동심 도넛 밴드 — 바깥 진함 → 안쪽 옅음, 중심 투명, 모양 외곽선을 정확히 따라감.
            if appearance.fillStyle == .gradient {
                gradientDonutBands
            }
            // 안쪽 링 (반투명) — 단색.
            if appearance.hasInnerRing {
                ringShape(diameter: innerSize, style: innerStrokeStyle,
                          content: AnyShapeStyle(appearance.color.opacity(appearance.opacity * 0.32)))
            }
            // 바깥 링 테두리 — 채움과 무관하게 **항상** borderStyle(실선/점선/도트)대로 그린다.
            ringShape(diameter: appearance.size, style: strokeStyle,
                      content: AnyShapeStyle(appearance.color.opacity(appearance.opacity)))
            // [radialTicks 채움] 방사 눈금 — 전 모양(원/둥근사각형/둥근마름모/둥근육각형)에 적용.
            // 개수는 둘레 비례(tickCount(forOuterRadius:spacing:))라 링이 커지면 눈금 간격이 일정하게 유지된다(15회차).
            // 눈금 바깥 끝이 모양 외곽선에 닿도록 outlineRadius가 모양별 반경을 준다(cornerRadius=size×0.28는 squircle용).
            if appearance.fillStyle == .radialTicks {
                RadialTicksShape(count: RingFillGeometry.tickCount(forOuterRadius: appearance.size / 2,
                                                                  spacing: Tokens.RingFill.tickSpacing,
                                                                  minCount: Tokens.RingFill.tickCountMin,
                                                                  maxCount: Tokens.RingFill.tickCountMax),
                                 length: appearance.size * Tokens.RingFill.tickLengthFactor,
                                 shape: appearance.shape,
                                 cornerRadius: appearance.size * 0.28)
                    .stroke(appearance.color.opacity(appearance.opacity),
                            style: StrokeStyle(lineWidth: appearance.borderWeight.lineWidth * Tokens.RingFill.tickWidthFactor,
                                               lineCap: .round))
                    .frame(width: appearance.size, height: appearance.size)
            }
        }
        .shadow(color: glowEnabled ? appearance.color.opacity(Self.glowLayerOpacity(coefficient: Tokens.Glow.opacityInner, ringOpacity: appearance.opacity, glowMultiplier: glowM, intensity: gi)) : .clear, radius: glowEnabled ? glowBase * Tokens.Glow.radiusInner * g : 0)
        .shadow(color: glowEnabled ? appearance.color.opacity(Self.glowLayerOpacity(coefficient: Tokens.Glow.opacityMid, ringOpacity: appearance.opacity, glowMultiplier: glowM, intensity: gi)) : .clear, radius: glowEnabled ? glowBase * Tokens.Glow.radiusMid * g : 0)
        .shadow(color: glowEnabled ? appearance.color.opacity(Self.glowLayerOpacity(coefficient: Tokens.Glow.opacityOuter, ringOpacity: appearance.opacity, glowMultiplier: glowM, intensity: gi)) : .clear, radius: glowEnabled ? glowBase * Tokens.Glow.radiusOuter * g : 0)
        // 글로우가 링 **안쪽 빈 공간**을 채우지 않게 중심 구멍을 뚫는다(destinationOut). shadow는 스트로크에서
        // 안쪽으로도 번져 링 내부를 채우므로, 링 모양을 따르는 중심 구멍을 파낸다 — 바깥쪽(링 밖) 번짐은 유지.
        // 구멍 지름은 순수함수 glowInnerHoleDiameter(안쪽 장식 링이 있으면 그 링을 온전히 남기도록 안쪽 끝까지).
        // 도넛 채움/gradient(innerSize/2 바깥)은 구멍 밖이라 보존된다. compositingGroup으로 blend를 이 뷰에 격리.
        .overlay {
            let holeDiameter = RingFillGeometry.glowInnerHoleDiameter(
                innerSize: innerSize,
                hasInnerRing: appearance.hasInnerRing,
                innerStrokeWidth: appearance.borderWeight.lineWidth * 0.55)   // innerStrokeStyle와 동일 계수
            appearance.shape.anyShape
                .fill(Color.black)
                .frame(width: holeDiameter, height: holeDiameter)
                .blendMode(.destinationOut)
        }
        .compositingGroup()
        .scaleEffect(x: stretch.x, y: stretch.y)
        .rotationEffect(motion.isDragging ? Angle(radians: motion.dragAngle) : .zero)
        .scaleEffect(motion.clickScale)
        .scaleEffect(motion.isDragging ? 1.0 : breathingScale)
        // 위아래(X축) 틸트 — 원근 왜곡(warp)만. 실제로 있을 때만 rotation3DEffect 적용(고스트 잔상 완화책).
        // 배경·가설·미해결 사항은 RingTilt 정의부와 DESIGN.md "Tilt" 참고.
        .modifier(RingTilt(degrees: totalTilt, axis: (x: 1, y: 0, z: 0)))
        // 상하(X축) 여닫이 press 틸트 — "버튼 뗄 때" tilt 스타일 + 방향=상하. warp와 같은 X축이지만
        // press 전용 별개 채널/모디파이어다(withAnimation 구동).
        // 같은 X축 두 모디파이어는 각도가 합성된다(원근 왜곡 ON일 때 warp+press). rest(0°)면 epsilon 게이팅으로 미적용.
        .modifier(RingTilt(degrees: motion.clickTiltX, axis: (x: 1, y: 0, z: 0)))
        // 좌우(Y축) 여닫이 press 틸트 — tilt 스타일 + 방향=좌우(여닫이 문). X축과 별개 채널/모디파이어라 공존.
        // withAnimation(runtime)이 구동하므로 별도 .animation(value:) 불필요(scale press와 동일 패턴).
        .modifier(RingTilt(degrees: motion.clickTiltY, axis: (x: 0, y: 1, z: 0)))
        .animation(.spring(response: 0.28, dampingFraction: 0.65), value: motion.isDragging)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: motion.dragAngle)
        .animation(.easeInOut(duration: 0.2), value: motion.dragVelocity)  // #14 speed glow 반응성
        .animation(.easeInOut(duration: 0.7), value: motion.glowMultiplier)
        .animation(.spring(response: 0.6, dampingFraction: 0.75), value: appearance.isPerspectiveWarping)
        .animation(.easeInOut(duration: 0.3), value: appearance.hasInnerRing)
        .animation(.none, value: position)
        .position(position)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.9).repeatForever(autoreverses: true)) {
                breathingScale = 1.08
            }
        }
    }
}

/// 링 3D 틸트 — 기울기가 (사실상) 0이면 rotation3DEffect를 아예 적용하지 않는다.
///
/// **왜**: 커서 링 고스트 잔상 버그(외곽 고속 이동 시 프레임버퍼에 남는 흐릿한 노란 잔상)의
/// 완화책. 가설은 "0도에도 perspective를 주면 CALayer가 3D(non-affine) 레이어로 승격돼
/// 컴포지터의 dirty-rect 처리가 stale 픽셀을 남긴다" — **확정된 원인이 아니라 가설이다.**
/// 대안 용의자(shadow 3중, breathingScale repeatForever, compositing 경계 부재)와 미해결
/// 사항(원근 왜곡 ON이면 32°가 상시라 여전히 노출)은 DESIGN.md "Tilt" 참고.
///
/// 두 가지 함정이 있고, **둘 다 방어해야 한다**:
///
/// 1. **`Animatable` 준수 필수.** if 분기는 뷰 아이덴티티를 바꿔서 SwiftUI가 보간을 포기한다.
///    Animatable이라야 애니메이션 중 매 프레임 보간된 degrees로 body가 재평가된다:
///
///      클릭 (원근 왜곡 OFF, 0° → 18°):
///        프레임:  0 ──── 0.4 ── 3.1 ── 9.7 ── 16.2 ── 18 ──(유지)── 4.3 ── 0.2 ── 0
///        분기:   else    if     if     if     if     if           if     if    else
///                (평면)  └───────── 3D 레이어 유지, 스프링 보간 ─────────┘   (평면)
///
///    Animatable 없이는 0→18이 단일 스텝이 되어 툭 튀는 컷이 된다 (실측 확인).
///
/// 2. **`!= 0` 정확 비교 금지.** 스프링이 정확히 0.0에 안착한다는 보장이 없다. 1e-9 같은
///    잔여값에 눌러앉으면 3D 레이어가 **영구히** 승격된 채 남아 잔상이 되살아난다 —
///    "새로 켜면 멀쩡하다가 어느 순간부터 잔상"이라는 누적성의 유력한 용의자다.
///    → `isTiltActive`가 epsilon으로 잘라낸다.
struct RingTilt: ViewModifier, Animatable {
    var degrees: Double
    /// 회전 축. 위아래(원근 왜곡·클릭)는 X축 `(1,0,0)`, 좌우 여닫이(release press)는 Y축 `(0,1,0)`.
    /// 두 축은 **별개 모디파이어**로 각각 epsilon 게이팅된다 — 둘 다 rest면 rotation3DEffect가
    /// 하나도 안 걸려 고스트 완화가 유지되고, 한 축만 활성이면 그 축만 3D 승격된다. (axis는 애니메이션
    /// 대상이 아니라 animatableData에 넣지 않는다.)
    var axis: (x: CGFloat, y: CGFloat, z: CGFloat)

    var animatableData: Double {
        get { degrees }
        set { degrees = newValue }
    }

    /// 3D 레이어를 적용할지 여부. **false여야 잔상이 안 남는다** — 이 판정을 없애고
    /// rotation3DEffect를 상시 적용하면 커서 링 고스트 잔상 버그가 재발한다.
    ///
    /// `!= 0` 정확 비교를 쓰면 안 된다. 스프링이 정확히 0.0에 안착한다는 보장이 없어서
    /// 1e-9 같은 잔여값에 눌러앉으면 3D 레이어가 **영구히** 승격된 채로 남는다 —
    /// "앱을 새로 켜면 멀쩡하다가 어느 순간부터 잔상이 나온다"는 누적성의 유력한 용의자다.
    static func isTiltActive(_ degrees: Double) -> Bool {
        abs(degrees) > Tokens.Tilt.activationEpsilon
    }

    func body(content: Content) -> some View {
        if Self.isTiltActive(degrees) {
            content.rotation3DEffect(
                .degrees(degrees),
                axis: axis,
                perspective: Tokens.Tilt.perspective
            )
        } else {
            content
        }
    }
}

// MARK: - 돋보기

struct MagnifierView: View {
    let position: CGPoint
    let image: CGImage?
    let size: CGFloat
    let color: Color
    let ringShape: CursorSettings.RingShape

    var body: some View {
        ZStack {
            if let image {
                // 이미지가 이미 표시 해상도(magnifierSize × captureScale)로 업스케일돼 있으므로,
                // scale을 이미지 px ÷ 표시 pt로 정확히 맞춰 SwiftUI의 추가 리샘플을 최소화한다.
                let imgScale = size > 0 ? CGFloat(image.width) / size : 1
                Image(decorative: image, scale: imgScale)
                    .interpolation(.high)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(ringShape.anyShape)
            } else {
                ringShape.anyShape
                    .fill(Color.black.opacity(0.6))
                    .frame(width: size, height: size)
            }
            ringShape.anyShape
                .stroke(color, lineWidth: 3)
                .frame(width: size, height: size)
        }
        .shadow(color: .black.opacity(0.5), radius: 24)
        .position(position)
        .transition(.opacity.combined(with: .scale(scale: 0.85)))
    }
}

// MARK: - 클릭 파동

struct ClickRippleView: View {
    let position: CGPoint
    let isRight: Bool
    let isDouble: Bool
    let color: Color
    let rightClickUsesRingColor: Bool
    let ringShape: CursorSettings.RingShape
    let speed: Double

    var rippleColor: Color {
        if isRight { return rightClickUsesRingColor ? color : .orange }
        return isDouble ? color : .white
    }

    var body: some View {
        if isRight {
            RightClickRippleView(position: position, color: rippleColor, ringShape: ringShape, speed: speed)
        } else {
            LeftClickRippleView(position: position, color: rippleColor, isDouble: isDouble, ringShape: ringShape, speed: speed)
        }
    }
}

// 좌클릭: 원형 파동
struct LeftClickRippleView: View {
    let position: CGPoint
    let color: Color
    let isDouble: Bool
    let ringShape: CursorSettings.RingShape
    let speed: Double
    // 파동 시작 배율 0.4 — 이 뷰 고유값(다른 파동 뷰들처럼 미토큰화 리터럴). mouse-up 모드는 이제 파동이
    // 아니라 커서 링으로 press를 표현하므로, 예전 ClickPress.holdScale 단일 출처 결합은 해제됐다.
    @State private var scale: CGFloat = 0.4
    @State private var opacity: Double = 0.9

    var body: some View {
        ringShape.anyShape
            .stroke(color.opacity(opacity), lineWidth: isDouble ? 3 : 2.5)
            .frame(width: 52, height: 52)
            .scaleEffect(scale)
            .position(position)
            .onAppear {
                withAnimation(.easeOut(duration: 0.55 * speed)) {
                    scale = isDouble ? 2.0 : 1.6
                    opacity = 0
                }
            }
    }
}

// 우클릭: 마름모 2중 파동
struct RightClickRippleView: View {
    let position: CGPoint
    let color: Color
    let ringShape: CursorSettings.RingShape
    let speed: Double
    @State private var scale1: CGFloat = 0.3
    @State private var scale2: CGFloat = 0.3
    @State private var opacity1: Double = 0.95
    @State private var opacity2: Double = 0.7
    @State private var rotation: Double = 0

    var body: some View {
        ZStack {
            ringShape.anyShape
                .stroke(color.opacity(opacity1), lineWidth: 2.5)
                .frame(width: 52, height: 52)
                .scaleEffect(scale1)
                .rotationEffect(.degrees(rotation))
            ringShape.anyShape
                .stroke(color.opacity(opacity2), lineWidth: 1.5)
                .frame(width: 52, height: 52)
                .scaleEffect(scale2)
                .rotationEffect(.degrees(rotation + 45))
        }
        .position(position)
        .onAppear {
            withAnimation(.easeOut(duration: 0.5 * speed)) {
                scale1 = 1.8
                opacity1 = 0
                rotation = 30
            }
            withAnimation(.easeOut(duration: 0.7 * speed).delay(0.08)) {
                scale2 = 2.3
                opacity2 = 0
            }
        }
    }
}

// MARK: - 더블클릭 버스트

struct DoubleClickBurstView: View {
    let position: CGPoint
    let color: Color
    let ringShape: CursorSettings.RingShape
    let speed: Double
    @State private var scale: CGFloat = 0.2
    @State private var opacity: Double = 1.0

    var body: some View {
        ZStack {
            ringShape.anyShape.fill(color.opacity(0.25)).frame(width: 65, height: 65)
            ringShape.anyShape.stroke(color, lineWidth: 2.5).frame(width: 85, height: 85)
        }
        .scaleEffect(scale)
        .opacity(opacity)
        .position(position)
        .onAppear {
            withAnimation(.easeOut(duration: 0.45 * speed)) { scale = 1.7; opacity = 0 }
        }
    }
}

// MARK: - 키스트로크 표시

struct KeystrokeDisplayView: View {
    let text: String
    let isVisible: Bool
    let position: CGPoint

    var body: some View {
        Text(text.isEmpty ? " " : text)
            .font(.system(size: 30, weight: .semibold, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, 26)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Tokens.Radius.xl)
                    .fill(Tokens.Surface.panel)
                    .shadow(color: .black.opacity(0.4), radius: 12)
            )
            .opacity(isVisible ? 1 : 0)
            .position(position)
            .animation(.easeInOut(duration: 0.2), value: isVisible)
    }
}

// MARK: - 스크롤 인디케이터

struct ScrollIndicatorView: View {
    let position: CGPoint
    let isPositive: Bool
    let isVertical: Bool
    let magnitude: CGFloat   // 스크롤 양 — 화살표 크기 비례
    let speed: Double
    // 시작: 커서 위 36pt baseline. onAppear에서 스크롤 방향으로 ±dist 추가 이동.
    @State private var opacity: Double = 0.9
    @State private var offset: CGSize = CGSize(width: 0, height: -36)

    private var arrow: String {
        if isVertical { return isPositive ? "↑" : "↓" }
        else          { return isPositive ? "→" : "←" }
    }

    /// magnitude→폰트 사이즈 매핑. 트랙패드 1지손(~5) = 18pt(기본), 휠 한 칸(~10) = 22pt, 강한 swipe(50+) = 36pt.
    private var fontSize: CGFloat {
        let clamped = min(max(magnitude, 3), 60)
        return 16 + clamped * 0.36   // 3→17.1, 10→19.6, 30→26.8, 60→37.6
    }

    var body: some View {
        Text(arrow)
            .font(.system(size: fontSize, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(Tokens.Surface.panel))
            .opacity(opacity)
            .offset(offset)
            .position(position)
            .onAppear {
                let dist: CGFloat = 14
                let baselineY: CGFloat = -36
                withAnimation(.easeOut(duration: 0.5 * speed)) {
                    if isVertical {
                        // 위 스크롤이면 더 위로, 아래 스크롤이면 baseline에서 아래로
                        offset = CGSize(width: 0, height: baselineY + (isPositive ? -dist : dist))
                    } else {
                        // 가로 스크롤은 baseline 유지하며 좌/우로 이동
                        offset = CGSize(width: isPositive ? dist : -dist, height: baselineY)
                    }
                    opacity = 0
                }
            }
    }
}

// MARK: - 휠 클릭 (button 2) — 회전 파동
//
// 두 개의 짧은 호(arc)가 반대 방향으로 회전하며 확장 fade out — 좌/우 클릭의 단순 파동과 차별.
// "휠 클릭"의 회전 의미가 시각적으로 전달됨.
struct MiddleClickEffectView: View {
    let position: CGPoint
    let color: Color
    let ringShape: CursorSettings.RingShape
    let speed: Double
    @State private var scale: CGFloat = 0.3
    @State private var opacity: Double = 1.0
    @State private var rotation: Double = 0

    var body: some View {
        // ring shape 2개가 반대 방향으로 회전하며 확장 — "휠 클릭"의 회전 의미.
        // 원형은 회전이 안 보이지만 2중 확장으로 구별, 둥근 사각형·마름모는 회전이 뚜렷.
        ZStack {
            ringShape.anyShape
                .stroke(color, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .frame(width: 64, height: 64)
                .rotationEffect(.degrees(rotation))
            ringShape.anyShape
                .stroke(color.opacity(0.55), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: 64, height: 64)
                .rotationEffect(.degrees(-rotation))
        }
        .scaleEffect(scale)
        .opacity(opacity)
        .position(position)
        .onAppear {
            withAnimation(.easeOut(duration: 0.7 * speed)) {
                scale = 1.6
                opacity = 0
                rotation = 90
            }
        }
    }
}

// MARK: - 드래그 각도 라벨
//
// 드래그 중 cursor 우상단에 작은 라벨 "↗ 45°". 도면/일러스트레이션에서 각도 확인용.
// CGEvent y축이 top-left이라 atan2(dy, dx)는 -π~+π. 우리는 +y가 아래로 향하는 화면 좌표라
// "양수 각도 = 시계방향". 사용자 직관에 맞게 시계 12시=0°, 3시=90°로 표기 (CW positive).
struct DragAngleLabel: View {
    let position: CGPoint
    let angleRadians: Double
    let distance: CGFloat

    var body: some View {
        let degrees = Self.clockwiseDegrees(fromAtan2: angleRadians)
        Text("\(Self.directionArrow(forCWDegrees: degrees)) \(degrees)° · \(Int(distance))px")
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Capsule().fill(Tokens.Surface.panel))
            .offset(x: 36, y: -28)
            .position(position)
            .allowsHitTesting(false)
    }

    // MARK: - 순수 함수 (Tests/DragAngleTests.swift에서 검증)

    /// atan2(dy, dx) 결과(라디안)를 시계방향 12시=0° 기준 0~359° 정수로 변환.
    /// CGEvent y축이 top-left이라 dy 양수=아래. atan2 표준은 -π~+π → +90° 회전 후 mod 360.
    /// 예: dx=0,dy=-1 (위) → atan2=-π/2 → -90° + 90° = 0°. dx=1,dy=0 (오른쪽) → atan2=0 → 0+90 = 90°.
    static func clockwiseDegrees(fromAtan2 angleRadians: Double) -> Int {
        let raw = angleRadians * 180 / .pi
        let cw = raw + 90
        return ((Int(cw.rounded()) % 360) + 360) % 360
    }

    /// CW degrees → 8방향 화살표. 각 방향 ±22.5° 범위.
    static func directionArrow(forCWDegrees degrees: Int) -> String {
        switch degrees {
        case 338...360, 0..<23:   return "↑"
        case 23..<68:             return "↗"
        case 68..<113:            return "→"
        case 113..<158:           return "↘"
        case 158..<203:           return "↓"
        case 203..<248:           return "↙"
        case 248..<293:           return "←"
        case 293..<338:           return "↖"
        default:                  return "•"
        }
    }
}

// MARK: - Radial Menu (⌃⌥Space hold)

/// 메인 8개 sector. 12시=0, 시계방향 45°씩. 카테고리 분리:
///   위쪽 4(7·0·1·6) = 모드/표시 토글류, 아래쪽 4(5·4·3·2) = 외형 cycle류.
/// 강조된 sector는 고정 흰색 액센트(`Tokens.Radial.accent`) + 살짝 확대.
/// **ringColor를 따르지 않는다** — 크롬까지 사용자 색으로 물들이면 노랑·흰색을 고른 순간
/// 밝은 wedge 위에 흰 라벨이 얹혀 읽을 수 없다 (DESIGN.md "Radial Accent").
/// dead zone 40pt — 중심 근처에서 떼면 cancel (sector=nil).
struct RadialMenuView: View {
    let center: CGPoint           // overlay 내 위치(toLocal 변환됨)
    let selectedSector: Int?
    let selectedSubItem: Int?
    let selectedSubSubItem: Int?  // 3번째 ring(branch 자식)
    let currentValues: [String]   // 각 sector의 현재 값 (8개) — 중심 컨텍스트에 표시
    let subActiveStates: [Bool]?  // 활성 sector sub들의 현재 활성 상태 — sub 라벨 강조
    let subSubActiveStates: [Bool]?  // 활성 branch의 자식 강조
    let showHelp: Bool            // 처음 5회 동안만 하단에 사용법 한 줄 표시 (학습성)
    let showDesc: Bool            // 항목 위 dwell 시 하단에 해당 항목 설명 표시
    let dismissing: Bool          // 닫는 중 — true가 되면 wedge가 역순으로 빙 둘러 사라진다
    // 강조색은 인자로 받지 않는다 — ringColor와 무관하게 Tokens.Radial.accent(흰색) 고정.
    // 크롬까지 사용자 색으로 물들이면 밝은 색을 고른 순간 라벨이 안 보인다 (DESIGN.md "Radial Accent").

    // 메인 sector 8종 — RadialMenuItem이 icon(SF Symbol)/label 단일 source.
    private var items: [(icon: String, label: String)] {
        CursorSettings.RadialMenuItem.allCases.map { ($0.icon, $0.label) }
    }

    // MARK: - wedge 상태 → tint / 라벨 색 (순수 함수 — unit test)

    /// sub wedge의 강조 tint. 어두운 바탕 위에 얹히는 흰색의 불투명도.
    /// 우선순위: 선택 > 현재값 > branch > leaf(tint 없음).
    static func subTint(isSelected: Bool, isCurrent: Bool, isBranch: Bool) -> Double {
        if isSelected { return Tokens.Radial.Tint.selected }
        if isCurrent  { return Tokens.Radial.Tint.current }
        if isBranch   { return Tokens.Radial.Tint.branch }
        return 0
    }

    /// tint가 얹힌 wedge 위 라벨 색. **tint가 밝으면 검정으로 뒤집는다** —
    /// 안 뒤집으면 밝은 바탕에 흰 글씨가 되어 안 보인다 (이 변경의 핵심).
    /// 임계값은 branch(0.18)와 current(0.55) 사이. 강조색이 흰색 고정이라 판정도 고정이다.
    static func labelColor(tint: Double) -> Color {
        tint >= Tokens.Radial.Tint.current ? Tokens.Radial.labelOnLight : .white
    }

    /// 현재 hover 중인 항목(leaf→branch→sector 순)의 설명. leaf/sub에 desc가 없으면 상위로 폴백.
    private var hoverDescription: String? {
        guard let sec = selectedSector,
              let item = CursorSettings.RadialMenuItem(rawValue: sec) else { return nil }
        if let sub = selectedSubItem, sub < item.subItems.count {
            let subItem = item.subItems[sub]
            if let ss = selectedSubSubItem, let kids = subItem.children, ss < kids.count {
                return kids[ss].desc ?? subItem.desc ?? item.desc
            }
            return subItem.desc ?? item.desc
        }
        return item.desc
    }
    // DESIGN.md "Radial" 토큰
    private let deadRadius = Tokens.Radial.deadRadius
    private let mainOuter = Tokens.Radial.mainOuter
    private let subOuter = Tokens.Radial.subOuter
    private let subSubOuter = Tokens.Radial.subSubOuter

    private var canvasSize: CGFloat { Tokens.Radial.canvasSize }

    // 등장/퇴장 연출 — wedge가 빙 둘러 순차로 나타나고(12시→시계방향), 닫을 땐 역순으로 사라진다.
    @State private var appeared = false
    @State private var subAppeared = false      // sector 선택 시 sub fan 순차 등장
    @State private var subSubAppeared = false   // branch 선택 시 subSub fan 순차 등장
    private let appearStep = 0.035       // sector당 지연
    private func appearAnim(_ i: Int) -> Animation {
        let order = appeared ? i : (7 - i)   // 등장 12시부터, 퇴장 역순
        return .easeOut(duration: 0.22).delay(Double(order) * appearStep)
    }

    var body: some View {
        ZStack {
            // 메인 영역 경계 — wedge가 다 등장한 뒤(마지막 순서) 나타나게 해서 외곽 원을 미리 그리지 않는다.
            Circle()
                .stroke(Tokens.Stroke.guideMedium, lineWidth: 1)
                .frame(width: mainOuter * 2, height: mainOuter * 2)
                .opacity(appeared ? 1 : 0)
                .animation(appearAnim(7), value: appeared)

            // 8개 메인 wedge (pie slice)
            ForEach(0..<8, id: \.self) { i in
                let centerAngleDeg = Double(i) * 45 - 90  // SwiftUI: 0°=오른쪽, +y=아래
                let start = Angle.degrees(centerAngleDeg - 22.5)
                let end = Angle.degrees(centerAngleDeg + 22.5)
                let isActiveSector = selectedSector == i
                let isMainSelected = isActiveSector && selectedSubItem == nil
                // 어두운 바탕을 먼저 깔고 그 위에 tint를 얹는다 — tint만 그리면 흰 문서 위에서
                // 옅어져 아이콘·라벨이 묻힌다 (바탕화면과 무관한 대비 보장).
                let tint: Double = isMainSelected ? Tokens.Radial.Tint.selected
                    : (isActiveSector ? Tokens.Radial.Tint.branch : 0)
                PieWedge(startAngle: start, endAngle: end, innerRadius: deadRadius, outerRadius: mainOuter)
                    .fill(Tokens.Surface.mainIdle)
                    .overlay(
                        PieWedge(startAngle: start, endAngle: end, innerRadius: deadRadius, outerRadius: mainOuter)
                            .fill(Tokens.Radial.accent.opacity(tint))
                    )
                    .overlay(
                        PieWedge(startAngle: start, endAngle: end, innerRadius: deadRadius, outerRadius: mainOuter)
                            .stroke(Tokens.Stroke.guideMedium, lineWidth: 1)
                    )
                    .opacity(appeared ? 1 : 0)
                    .scaleEffect(appeared ? 1 : 0.85)
                    .animation(appearAnim(i), value: appeared)        // 순차 등장
                    .animation(Tokens.Motion.select, value: isMainSelected)
            }

            // 메인 wedge 위에 아이콘만 (라벨은 중심 컨텍스트에 표시 — 반경 축소 + "텍스트는 가운데서 인지")
            ForEach(0..<8, id: \.self) { i in
                let centerAngleDeg = Double(i) * 45 - 90
                let r = (deadRadius + mainOuter) / 2
                let rad = centerAngleDeg * .pi / 180
                // 선택된 wedge는 밝아지므로(tint 0.92) 아이콘을 검정으로 뒤집는다.
                let isMainSelected = selectedSector == i && selectedSubItem == nil
                Image(systemName: items[i].icon)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundColor(isMainSelected ? Tokens.Radial.labelOnLight : .white)
                    .opacity(appeared ? 1 : 0)
                    .animation(appearAnim(i), value: appeared)
                    .offset(x: cos(rad) * r, y: sin(rad) * r)
            }

            // 활성 sector의 외곽 호(arc)만 — sub fan 경계 강조. 비활성은 그리지 않아 sub 영역을 미리 노출 안 함.
            if let sec = selectedSector,
               (CursorSettings.RadialMenuItem(rawValue: sec)?.subCount ?? 0) > 0 {
                let centerAngleDeg = Double(sec) * 45 - 90
                let start = Angle.degrees(centerAngleDeg - 22.5)
                let end = Angle.degrees(centerAngleDeg + 22.5)
                ArcStroke(startAngle: start, endAngle: end, radius: mainOuter - 1.5)
                    .stroke(Tokens.Radial.accent.opacity(0.95), lineWidth: 3.0)
            }

            // 서브 wedge들 — 활성 sector에 서브가 있을 때 메인 sector 안에 균등 분할로 외부 확장
            if let sec = selectedSector,
               let item = CursorSettings.RadialMenuItem(rawValue: sec),
               item.subCount > 0 {
                let subItems = item.subItems
                let mainCenterDeg = Double(sec) * 45 - 90
                let subSpan = item.subSpan  // 항목 많을수록 확장(최대 120°) — 라벨 겹침 방지
                let step = subSpan / Double(item.subCount)
                let subStart = mainCenterDeg - subSpan/2
                ForEach(0..<item.subCount, id: \.self) { i in
                    let s = Angle.degrees(subStart + step * Double(i))
                    let e = Angle.degrees(subStart + step * Double(i + 1))
                    let isSubSelected = selectedSubItem == i
                    let isCurrentSub = subActiveStates?[i] ?? false
                    let subItem = subItems[i]
                    let isBranch = subItem.isBranch
                    // 상태 tint: 선택(0.92) > 현재값(0.55) > branch(0.18, 펼침 가능) > leaf(0).
                    // **어두운 바탕(subtle)을 먼저 깔고 그 위에 얹는다** — tint만 그리면 흰 문서 위에서
                    // 옅어져 라벨이 묻힌다. 밝아지는 두 상태(current/selected)는 라벨을 검정으로 뒤집는다.
                    let tint = Self.subTint(isSelected: isSubSelected, isCurrent: isCurrentSub, isBranch: isBranch)
                    PieWedge(startAngle: s, endAngle: e, innerRadius: mainOuter, outerRadius: subOuter)
                        .fill(Tokens.Surface.subtle)
                        .overlay(
                            PieWedge(startAngle: s, endAngle: e, innerRadius: mainOuter, outerRadius: subOuter)
                                .fill(Tokens.Radial.accent.opacity(tint))
                        )
                        .overlay(
                            PieWedge(startAngle: s, endAngle: e, innerRadius: mainOuter, outerRadius: subOuter)
                                .stroke(Tokens.Stroke.guideMedium, lineWidth: 1)
                        )
                        .animation(Tokens.Motion.select, value: isSubSelected)
                        .animation(Tokens.Motion.easeShort, value: isCurrentSub)
                        .opacity(subAppeared ? 1 : 0)
                        .scaleEffect(subAppeared ? 1 : 0.7, anchor: .center)   // 메인과 같은 scale+fade. 좁은 fan이라 stagger를 더 크게.
                        .animation(.easeOut(duration: 0.24).delay(Double(i) * 0.06), value: subAppeared)
                    let subCenterDeg = subStart + step * (Double(i) + 0.5)
                    let rSub = (mainOuter + subOuter) / 2
                    let radSub = subCenterDeg * .pi / 180
                    HStack(spacing: 4) {
                        if let iconName = subItem.icon {
                            Image(systemName: iconName)
                                .font(.system(size: 12, weight: .semibold))
                        }
                        Text(subItem.label)
                            .font(.system(size: 12, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(Tokens.Radial.labelScale)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundColor(Self.labelColor(tint: tint))   // 밝은 tint면 검정으로 뒤집힘
                    .frame(maxWidth: Tokens.Radial.subLabelWidth)
                    .opacity(subAppeared ? 1 : 0)
                    .offset(x: cos(radSub) * rSub, y: sin(radSub) * rSub)
                    .animation(.easeOut(duration: 0.24).delay(Double(i) * 0.06), value: subAppeared)
                    // branch면 바깥(subSub가 펼쳐질 방향)으로 chevron — "더 drag하면 값이 나온다" 암시.
                    if subItem.isBranch {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(Self.labelColor(tint: tint).opacity(0.85))
                            .rotationEffect(.degrees(subCenterDeg))   // 방사 외향으로 회전
                            .offset(x: cos(radSub) * (subOuter - 9), y: sin(radSub) * (subOuter - 9))
                    }
                }
            }

            // 3번째 ring — 활성 branch sub의 자식 fan (sub의 중심각을 기준으로 펼침)
            if let sec = selectedSector,
               let subI = selectedSubItem,
               let item = CursorSettings.RadialMenuItem(rawValue: sec),
               subI < item.subItems.count, item.subItems[subI].isBranch,
               let kids = item.subItems[subI].children {
                let mainCenterDeg = Double(sec) * 45 - 90
                let subSpan = item.subSpan
                let subStep = subSpan / Double(item.subCount)
                let subStart = mainCenterDeg - subSpan/2
                let subCenterDeg = subStart + subStep * (Double(subI) + 0.5)   // 이 branch sub의 중심각
                let ssSpan = item.subSubSpan(of: subI)
                let ssStep = ssSpan / Double(kids.count)
                let ssStart = subCenterDeg - ssSpan/2
                ForEach(0..<kids.count, id: \.self) { j in
                    let s = Angle.degrees(ssStart + ssStep * Double(j))
                    let e = Angle.degrees(ssStart + ssStep * Double(j + 1))
                    let isSel = selectedSubSubItem == j
                    let isCur = subSubActiveStates?[j] ?? false
                    // sub wedge와 동일 구조 — 어두운 바탕 + 상태 tint. 자식은 branch가 없다.
                    let ssTint = Self.subTint(isSelected: isSel, isCurrent: isCur, isBranch: false)
                    PieWedge(startAngle: s, endAngle: e, innerRadius: subOuter, outerRadius: subSubOuter)
                        .fill(Tokens.Surface.subtle)
                        .overlay(
                            PieWedge(startAngle: s, endAngle: e, innerRadius: subOuter, outerRadius: subSubOuter)
                                .fill(Tokens.Radial.accent.opacity(ssTint))
                        )
                        .overlay(
                            PieWedge(startAngle: s, endAngle: e, innerRadius: subOuter, outerRadius: subSubOuter)
                                .stroke(Tokens.Stroke.guideMedium, lineWidth: 1)
                        )
                        .animation(Tokens.Motion.select, value: isSel)
                        .animation(Tokens.Motion.easeShort, value: isCur)
                        .opacity(subSubAppeared ? 1 : 0)
                        .scaleEffect(subSubAppeared ? 1 : 0.7, anchor: .center)
                        .animation(.easeOut(duration: 0.24).delay(Double(j) * 0.06), value: subSubAppeared)
                    let ssCenterDeg = ssStart + ssStep * (Double(j) + 0.5)
                    let rSS = (subOuter + subSubOuter) / 2
                    let radSS = ssCenterDeg * .pi / 180
                    Text(kids[j].label)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Self.labelColor(tint: ssTint))   // 밝은 tint면 검정으로 뒤집힘
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(Tokens.Radial.labelScale)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: Tokens.Radial.subSubLabelWidth)
                        .opacity(subSubAppeared ? 1 : 0)
                        .offset(x: cos(radSS) * rSS, y: sin(radSS) * rSS)
                        .animation(.easeOut(duration: 0.24).delay(Double(j) * 0.06), value: subSubAppeared)
                }
            }

            // 중심 배경 — 흰 배경에서도 ✕/라벨(흰색)이 보이도록 어두운 원 (dead zone 크기).
            Circle()
                .fill(Tokens.Surface.veil)
                .frame(width: deadRadius * 2, height: deadRadius * 2)
                .opacity(appeared ? 1 : 0)
                .animation(appearAnim(0), value: appeared)

            // 중심(dead zone) 컨텍스트 — sector hover 시: 라벨+현재값 / dead zone 진입 시: ✕ 취소 affordance.
            // dead zone release는 원래도 cancel(80pt 안전선 미달)이지만, 명시 표시 없으면 사용자가 알기 어려움.
            // ESC/modifier release와 별개의 시각적 cancel 단서.
            if let sec = selectedSector {
                // 메인 wedge에 라벨이 없으므로 중심에서 컨텍스트를 보여준다:
                //   sub hover → sub 라벨("반경"), subSub hover → "반경 · 140pt", 아니면 sector 현재값.
                let detail: String = {
                    guard let item = CursorSettings.RadialMenuItem(rawValue: sec) else { return currentValues[sec] }
                    if let sub = selectedSubItem, sub < item.subItems.count {
                        let subItem = item.subItems[sub]
                        if let ss = selectedSubSubItem, let kids = subItem.children, ss < kids.count {
                            return "\(subItem.label) · \(kids[ss].label)"
                        }
                        return subItem.label
                    }
                    return currentValues[sec]
                }()
                VStack(spacing: 3) {
                    Image(systemName: items[sec].icon)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(Tokens.Stroke.textActive)
                    Text(items[sec].label)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Tokens.Stroke.textActive)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(Tokens.Radial.labelScale)
                        .frame(maxWidth: Tokens.Radial.centerLabelWidth)
                    Text(detail)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(Tokens.Stroke.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(Tokens.Radial.labelScale)
                        .frame(maxWidth: Tokens.Radial.centerLabelWidth)
                }
                .transition(.opacity)
                .animation(Tokens.Motion.easeMicro, value: selectedSector)
            } else {
                VStack(spacing: 1) {
                    Text("✕")
                        .font(.system(size: 24, weight: .light))
                        .foregroundColor(Tokens.Stroke.textActive)
                    Text("닫기")
                        .font(Tokens.Text.labelTiny)
                        .foregroundColor(Tokens.Stroke.textMuted)
                }
                .transition(.opacity)
            }

            // 항목 dwell 설명 — 항목 위에 잠시 머무르면 메뉴 외곽 아래에 설명 한 줄. help보다 우선.
            if showDesc, let desc = hoverDescription {
                Text(desc)
                    .font(Tokens.Text.hint)
                    .foregroundColor(.white.opacity(0.92))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .frame(maxWidth: Tokens.Radial.descWidth)
                    .background(RoundedRectangle(cornerRadius: Tokens.Radius.lg).fill(Tokens.Surface.veil))
                    .offset(y: subOuter + 18)
                    .transition(.opacity)
            }
            // 헬프 텍스트 — 처음 5회 동안만 메뉴 외곽 아래에 사용법 한 줄 (학습성 보조). 설명 표시 중엔 양보.
            else if showHelp {
                Text("방향 이동 · 클릭 실행 · ⌃⌥, 또는 ESC 닫기")
                    .font(Tokens.Text.hint)
                    .foregroundColor(.white.opacity(0.75))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Tokens.Surface.veil))
                    .offset(y: subOuter + 18)
            }
        }
        .frame(width: canvasSize, height: canvasSize)
        .position(center)
        .allowsHitTesting(false)
        .transition(.opacity)  // cursor 위치에서 그 자리 페이드인 (scale은 frame 중심 anchor 때문에 화면 가운데에서 이동하는 느낌)
        .onAppear { appeared = true }                          // wedge 순차 등장 시작
        .onChange(of: dismissing) { appeared = !$0 }           // 닫는 중이면 역순 사라짐, 재열기면 다시 등장
        // sector/sub 선택 시 sub·subSub fan을 다시 순차로 슬라이딩 등장 (한 프레임 리셋 후 트리거)
        .onChange(of: selectedSector) { sec in
            subAppeared = false
            if sec != nil { DispatchQueue.main.async { subAppeared = true } }
        }
        .onChange(of: selectedSubItem) { sub in
            subSubAppeared = false
            if sub != nil { DispatchQueue.main.async { subSubAppeared = true } }
        }
    }
}

/// 호(arc) stroke — 서브 있는 sector의 외곽 강조선용.
struct ArcStroke: Shape {
    let startAngle: Angle
    let endAngle: Angle
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var p = Path()
        p.addArc(center: c, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        return p
    }
}

/// 도넛 부채꼴 — 두 동심원 사이의 sector 영역. radial menu pie wedge용.
struct PieWedge: Shape {
    let startAngle: Angle
    let endAngle: Angle
    let innerRadius: CGFloat
    let outerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        path.addArc(center: c, radius: outerRadius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        path.addArc(center: c, radius: innerRadius, startAngle: endAngle, endAngle: startAngle, clockwise: true)
        path.closeSubpath()
        return path
    }
}

// MARK: - 화면 좌표 인스펙터

/// ⌃⌥I 토글로 활성. cursor 우하단에 Quartz(top-left) 시스템 좌표 라벨.
/// 화면 캡처 좌표·디자인 도구 좌표계와 일치 — 디자이너·개발자 디버깅용.
struct InspectorView: View {
    let position: CGPoint
    let quartzGlobal: CGPoint

    var body: some View {
        Text("(\(Int(quartzGlobal.x)), \(Int(quartzGlobal.y)))")
            .font(Tokens.Text.mono)
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Capsule().fill(Tokens.Surface.panel))
            .offset(x: 36, y: 28)  // cursor 우하단 — 드래그 각도 라벨(우상단)과 충돌 회피
            .position(position)
            .allowsHitTesting(false)
    }
}

// MARK: - 흔들기 효과

struct ShakeEffectView: View {
    let position: CGPoint
    let color: Color
    let ringShape: CursorSettings.RingShape
    let speed: Double

    var body: some View {
        ZStack {
            ExpandingRing(delay: 0.00, color: color, ringShape: ringShape, speed: speed)
            ExpandingRing(delay: 0.12, color: color, ringShape: ringShape, speed: speed)
            ExpandingRing(delay: 0.24, color: color, ringShape: ringShape, speed: speed)
        }
        .position(position)
    }
}

struct ExpandingRing: View {
    let delay: Double
    let color: Color
    let ringShape: CursorSettings.RingShape
    let speed: Double
    @State private var scale: CGFloat = 0.3
    @State private var opacity: Double = 1.0

    var body: some View {
        ringShape.anyShape
            .stroke(color, lineWidth: 3)
            .frame(width: 110, height: 110)
            .scaleEffect(scale)
            .opacity(opacity)
            .onAppear {
                withAnimation(.easeOut(duration: 0.7 * speed).delay(delay)) { scale = 1.8 }
                withAnimation(.easeIn(duration: 0.5 * speed).delay(delay + 0.35 * speed)) { opacity = 0 }
            }
    }
}

// MARK: - 정지 펄스

/// 정지 펄스 — 1.5초 정지 시 1회 확장 fade. 현재 ring 색·모양을 따라 자연스럽게.
struct IdlePulseView: View {
    let position: CGPoint
    let color: Color
    let ringShape: CursorSettings.RingShape
    let speed: Double
    @State private var scale: CGFloat = 0.85
    @State private var opacity: Double = 0.7

    var body: some View {
        ringShape.anyShape
            .stroke(color, lineWidth: 2.5)
            .frame(width: 70, height: 70)
            .scaleEffect(scale)
            .opacity(opacity)
            .position(position)
            .onAppear {
                withAnimation(.easeOut(duration: 0.8 * speed)) {
                    scale = 1.7
                    opacity = 0
                }
            }
    }
}

// MARK: - 클립보드 인디케이터

struct ClipboardIndicatorView: View {
    let position: CGPoint
    let emoji: String
    @State private var opacity: Double = 0
    @State private var yOffset: CGFloat = 0

    var body: some View {
        Text(emoji)
            .font(.system(size: 40))
            .opacity(opacity)
            .offset(y: yOffset)
            .position(position)
            .onAppear {
                withAnimation(.easeOut(duration: 0.2)) { opacity = 1.0 }
                withAnimation(.easeOut(duration: 0.6)) { yOffset = -28 }
                withAnimation(.easeIn(duration: 0.3).delay(0.75)) { opacity = 0 }
            }
    }
}

// MARK: - 트랙패드 시스템 제스처 (4핀치 / 3·4손가락 swipe)

/// 디스패처 — gesture 종류에 맞는 시각 뷰 선택. softReveal은 swipe에만 의미 있음
/// (Space 전환 종료 후 부드러운 합류). pinch는 시스템 애니가 다른 종류라 무관.
struct TrackpadGestureVisualView: View {
    let position: CGPoint
    let gesture: TrackpadGesture
    let softReveal: Bool
    let color: Color
    let speed: Double

    var body: some View {
        switch gesture {
        case .fourFingerPinchIn:
            PinchVisualView(position: position, dotCount: 4, isPinchIn: true,  color: color, speed: speed)
        case .fourFingerPinchOut:
            PinchVisualView(position: position, dotCount: 4, isPinchIn: false, color: color, speed: speed)
        case .fiveFingerPinchIn:
            PinchVisualView(position: position, dotCount: 5, isPinchIn: true,  color: color, speed: speed)
        case .fiveFingerPinchOut:
            PinchVisualView(position: position, dotCount: 5, isPinchIn: false, color: color, speed: speed)
        default:
            if let dir = swipeDirection(for: gesture) {
                SwipeVisualView(
                    position: position,
                    direction: dir,
                    fingerCount: gesture.fingerCount,
                    softReveal: softReveal,
                    color: color,
                    speed: speed
                )
            }
        }
    }

    /// SwiftUI 화면 좌표 단위 벡터 — y는 위가 음수.
    private func swipeDirection(for g: TrackpadGesture) -> CGPoint? {
        switch g {
        case .threeFingerSwipeUp, .fourFingerSwipeUp:       return CGPoint(x: 0,  y: -1)
        case .threeFingerSwipeDown, .fourFingerSwipeDown:   return CGPoint(x: 0,  y: 1)
        case .threeFingerSwipeLeft, .fourFingerSwipeLeft:   return CGPoint(x: -1, y: 0)
        case .threeFingerSwipeRight, .fourFingerSwipeRight: return CGPoint(x: 1,  y: 0)
        default: return nil
        }
    }
}

/// 4·5손가락 핀치 — N개 dot이 중심으로 수축(In=Launchpad) 또는 바깥으로 확산(Out=Show Desktop).
/// dot 개수가 실제 손가락 수와 일치 — 4핀치는 4개, 5핀치는 5개.
struct PinchVisualView: View {
    let position: CGPoint
    let dotCount: Int       // 4 또는 5
    let isPinchIn: Bool
    let color: Color
    let speed: Double
    @State private var scale: CGFloat
    @State private var opacity: Double = 0.9

    private let outerRadius: CGFloat = 42

    init(position: CGPoint, dotCount: Int, isPinchIn: Bool, color: Color, speed: Double) {
        self.position = position
        self.dotCount = dotCount
        self.isPinchIn = isPinchIn
        self.color = color
        self.speed = speed
        _scale = State(initialValue: isPinchIn ? 1.0 : 0.1)
    }

    /// dot 개수에 따라 원주 균등 분포한 offset 계산 (SwiftUI 좌표: -y가 위).
    /// 시작 각도는 위(12시)로 — 시각적으로 안정적.
    private func offset(for i: Int) -> CGSize {
        let angle = -.pi / 2 + (2 * .pi * Double(i)) / Double(dotCount)
        return CGSize(width: cos(angle) * Double(outerRadius), height: sin(angle) * Double(outerRadius))
    }

    var body: some View {
        ZStack {
            ForEach(0..<dotCount, id: \.self) { i in
                let off = offset(for: i)
                Circle()
                    .fill(color.opacity(opacity))
                    .frame(width: 11, height: 11)
                    .offset(x: off.width * scale, y: off.height * scale)
            }
        }
        .position(position)
        .onAppear {
            withAnimation(.easeOut(duration: 0.58 * speed)) {
                scale = isPinchIn ? 0.1 : 1.35
                opacity = 0
            }
        }
    }
}

/// 3·4손가락 스와이프 — N개 평행 capsule이 direction으로 이동하며 페이드 + cursor anchor pulse.
///
/// 진단 로그 검증 (log show ... Multitouch): mid-fire가 gesture 시작 t+0.06~0.13s에
/// 즉시 발사됨. 시스템 슬라이드 시작 전에 effect는 이미 화면에 있음. 사용자가 "느리게
/// 나타난다"고 체감하는 건 slide 동안 시선이 슬라이드 따라가서 cursor 위치 effect를 놓치다가
/// slide 끝(~t=0.4)에 시선 돌아오면 그제야 보이기 때문.
///
/// 대응: effect를 slide(~0.4s) 동안은 bright 유지 → slide 끝난 뒤에도 peak 상태로 시선 catch
/// → 부드러운 페이드. fade-in 빠르게, hold 길게, fade-out 부드럽게.
struct SwipeVisualView: View {
    let position: CGPoint
    let direction: CGPoint    // 단위 벡터 (SwiftUI 좌표; -y가 위)
    let fingerCount: Int      // 3 또는 4
    let softReveal: Bool      // true면 슬라이드 종료 후 합류용 느린 fade-in
    let color: Color
    let speed: Double
    @State private var offset: CGFloat = 0
    @State private var opacity: Double = 0.0
    @State private var anchorScale: CGFloat = 0.5
    @State private var anchorOpacity: Double = 0.65

    private let travelDistance: CGFloat = 44
    private let lateralSpacing: CGFloat = 15

    var body: some View {
        let perpX = -direction.y
        let perpY = direction.x
        let angle = atan2(direction.y, direction.x) + .pi / 2

        ZStack {
            Circle()
                .fill(color.opacity(anchorOpacity))
                .frame(width: 56, height: 56)
                .scaleEffect(anchorScale)
                .blur(radius: 7)

            ForEach(0..<fingerCount, id: \.self) { i in
                let lateral = (CGFloat(i) - CGFloat(fingerCount - 1) / 2) * lateralSpacing
                Capsule()
                    .fill(color.opacity(opacity))
                    .frame(width: 10, height: 36)
                    .rotationEffect(.radians(Double(angle)))
                    .offset(
                        x: perpX * lateral + direction.x * offset,
                        y: perpY * lateral + direction.y * offset
                    )
            }
        }
        .position(position)
        .onAppear {
            // softReveal: 슬라이드 종료 후 재발사 — 느린 fade-in으로 갑작스러움 회피.
            // 0.50s fade-in → 슬라이드 마무리 시점에 천천히 emerge, 사용자가 fade-in 전체 다 봄.
            // 일반: 즉시 punchy 등장 (양끝단·수직·핀치).
            let fadeInDuration = softReveal ? 0.50 : 0.10
            let anchorOpacityStart = softReveal ? 0.45 : 0.65
            let anchorDuration = softReveal ? 1.00 : 0.70

            // anchor pulse 초기값 보정 (softReveal면 낮은 시작)
            if softReveal {
                anchorOpacity = 0.45
            }

            withAnimation(.easeInOut(duration: fadeInDuration * speed)) {
                opacity = 1.0
            }
            // softReveal면 이동도 천천히 + 페이드 아웃 더 늦게 (fade-in이 끝난 뒤 peak hold가 있어야 또렷이 인지)
            let travelDuration = softReveal ? 1.10 : 0.85
            let fadeOutDelay = softReveal ? 0.80 : 0.55
            let fadeOutDuration = softReveal ? 0.65 : 0.60
            withAnimation(.easeOut(duration: travelDuration * speed)) {
                offset = travelDistance
            }
            withAnimation(.easeIn(duration: fadeOutDuration * speed).delay(fadeOutDelay * speed)) {
                opacity = 0
            }
            // anchor pulse — softReveal면 더 천천히 확산, peak도 부드럽게.
            withAnimation(.easeOut(duration: anchorDuration * speed)) {
                anchorScale = 1.9
                anchorOpacity = 0
            }
            _ = anchorOpacityStart  // (placeholder — 향후 더 미세 조정시 사용)
        }
    }
}

// MARK: - 그리기 도형 (#19, ⌃⌥D)

/// Quartz 좌표(원점 top-left) → overlay 로컬 좌표(원점 top-left, screenFrame 기준) 변환 후 Canvas로 stroke.
/// 도구 7종: 펜·직선·화살표·사각형·타원·형광펜·뱃지 — 각각 다른 렌더 분기.
struct DrawnShapeView: View {
    let shape: DrawingState.Shape
    let screenFrame: CGRect

    private let headLen = Tokens.Drawing.arrowHeadLength
    private let headAngle = Tokens.Drawing.arrowHeadAngle

    var body: some View {
        Canvas { context, _ in
            // Cocoa→overlay 변환 (overlay window는 NSWindow contentRect = screenFrame, y-flip은 SwiftUI가 처리)
            let pts = shape.points.map { p in
                CGPoint(x: p.x - screenFrame.minX, y: screenFrame.maxY - p.y)
            }
            guard pts.count >= 1 else { return }
            let lw = shape.lineWidth
            let stroke = StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)

            switch shape.tool {
            case .pen:
                var path = Path()
                path.move(to: pts[0])
                for p in pts.dropFirst() { path.addLine(to: p) }
                context.stroke(path, with: .color(shape.color), style: stroke)
            case .line:
                guard pts.count >= 2 else { return }
                var path = Path()
                path.move(to: pts[0])
                path.addLine(to: pts[1])
                context.stroke(path, with: .color(shape.color), style: stroke)
            case .arrow:
                guard pts.count >= 2 else { return }
                let start = pts[0]
                let end = pts[1]
                var shaft = Path()
                shaft.move(to: start)
                shaft.addLine(to: end)
                context.stroke(shaft, with: .color(shape.color), style: stroke)
                let dx = end.x - start.x
                let dy = end.y - start.y
                let angle = atan2(dy, dx)
                let p1 = CGPoint(x: end.x - headLen * cos(angle - headAngle),
                                 y: end.y - headLen * sin(angle - headAngle))
                let p2 = CGPoint(x: end.x - headLen * cos(angle + headAngle),
                                 y: end.y - headLen * sin(angle + headAngle))
                var head = Path()
                head.move(to: p1)
                head.addLine(to: end)
                head.addLine(to: p2)
                context.stroke(head, with: .color(shape.color), style: stroke)
            case .rectangle:
                guard pts.count >= 2 else { return }
                let r = CGRect(x: min(pts[0].x, pts[1].x), y: min(pts[0].y, pts[1].y),
                               width: abs(pts[1].x - pts[0].x), height: abs(pts[1].y - pts[0].y))
                context.stroke(Path(r), with: .color(shape.color), style: stroke)
            case .ellipse:
                guard pts.count >= 2 else { return }
                let r = CGRect(x: min(pts[0].x, pts[1].x), y: min(pts[0].y, pts[1].y),
                               width: abs(pts[1].x - pts[0].x), height: abs(pts[1].y - pts[0].y))
                context.stroke(Path(ellipseIn: r), with: .color(shape.color), style: stroke)
            case .highlighter:
                // pen과 같은 path지만 굵고 반투명 — "이 영역 보세요"
                var path = Path()
                path.move(to: pts[0])
                for p in pts.dropFirst() { path.addLine(to: p) }
                let hStroke = StrokeStyle(lineWidth: Tokens.Drawing.highlighterWidth, lineCap: .round, lineJoin: .round)
                context.stroke(path, with: .color(shape.color.opacity(Tokens.Drawing.highlighterOpacity)), style: hStroke)
            case .badge:
                // 번호 뱃지 — 채워진 원 + 외곽선 + 가운데 숫자. 휘도 기준으로 contrast 자동 (밝은 색 = 검정 텍스트).
                guard let number = shape.badgeNumber else { return }
                let center = pts[0]
                let radius = Tokens.Drawing.badgeRadius
                let rect = CGRect(x: center.x - radius, y: center.y - radius,
                                  width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(shape.color))
                let darkText = shape.color.needsDarkText
                let strokeColor: Color = darkText ? .black.opacity(0.55) : .white.opacity(0.85)
                context.stroke(Path(ellipseIn: rect),
                               with: .color(strokeColor),
                               style: StrokeStyle(lineWidth: Tokens.Drawing.badgeBorderWidth))
                let text = Text("\(number)")
                    .font(.system(size: Tokens.Drawing.badgeFontSize, weight: .bold))
                    .foregroundColor(darkText ? .black : .white)
                context.draw(text, at: center, anchor: .center)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 그리기 모드 toolbar (v0.7.0)

/// 도구 버튼 영역(SwiftUI .global 좌표) 측정용. OverlayContentView가 Cocoa global로 변환해 drawing.toolbarFrames에 저장.
struct ToolFramePreference: PreferenceKey {
    static var defaultValue: [DrawingState.Tool: CGRect] = [:]
    static func reduce(value: inout [DrawingState.Tool: CGRect], nextValue: () -> [DrawingState.Tool: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

/// 두께 dot 영역 측정.
struct ThicknessFramePreference: PreferenceKey {
    static var defaultValue: [CGFloat: CGRect] = [:]
    static func reduce(value: inout [CGFloat: CGRect], nextValue: () -> [CGFloat: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

/// 색 dot 영역 측정. 키는 RingColor.rawValue.
struct ColorFramePreference: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

/// Drag handle 영역 측정 — 단일 frame.
struct DragHandleFramePreference: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let n = nextValue()
        if n != .zero { value = n }
    }
}

/// Toolbar 전체 크기 측정 — clamp 계산에 사용 (실제 너비 알아야 정확한 한계).
struct ToolbarSizePreference: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let n = nextValue()
        if n != .zero { value = n }
    }
}

/// 좌측 하단 modern floating panel — 도구 7 + 두께 5 + 색 7. Modifier에 따라 active 도구 실시간 강조.
/// 라벨/cheat sheet 제거 (Apple Notes·Figma·Linear 패턴). 모디파이어/단축키는 onboarding capsule 5회 + 도구 클릭 알림으로 전달.
/// Vibrancy material + 통일된 selection ring으로 modern feel.
struct DrawingToolbarView: View {
    @ObservedObject var drawing: DrawingState
    @ObservedObject var settings: CursorSettings
    let accentColor: Color

    private struct ToolSpec {
        let tool: DrawingState.Tool
        let icon: String
    }

    private let specs: [ToolSpec] = [
        .init(tool: .pen,         icon: "scribble.variable"),
        .init(tool: .line,        icon: "line.diagonal"),
        .init(tool: .arrow,       icon: "arrow.up.right"),
        .init(tool: .rectangle,   icon: "rectangle"),
        .init(tool: .ellipse,     icon: "circle"),
        .init(tool: .highlighter, icon: "highlighter"),
        .init(tool: .badge,       icon: "1.circle.fill"),
    ]

    var body: some View {
        let active = drawing.previewTool
        HStack(spacing: Tokens.Drawing.Toolbar.groupSpacing) {
            // Drag handle (좌측, 작게) — 클릭+드래그로 toolbar 이동
            dragHandle
            // 7 도구 — primary 영역, 라벨/모디파이어 hint 제거
            HStack(spacing: 6) {
                ForEach(specs.indices, id: \.self) { i in
                    toolButton(specs[i], isActive: specs[i].tool == active)
                }
            }
            // 두께 5단계 — section 라벨 제거, dot만
            HStack(spacing: 4) {
                ForEach(Tokens.Drawing.lineWidthSteps, id: \.self) { w in
                    thicknessButton(width: w)
                }
            }
            // 색 7가지 — section 라벨 제거, dot만. 각 dot에 단축키 번호 overlay (a11y).
            HStack(spacing: 4) {
                ForEach(CursorSettings.RingColor.allCases.filter { $0 != .custom }) { c in
                    colorButton(color: c)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        // Vibrancy material — modern macOS Sonoma+ floating panel 컨벤션. Dark mode 강제로 발표 콘텐츠와 색 충돌 회피.
        .background(.regularMaterial)
        .environment(\.colorScheme, .dark)
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.Drawing.Toolbar.cornerRadius)
                .stroke(Color.white.opacity(Tokens.Drawing.Toolbar.borderOpacity), lineWidth: 0.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: Tokens.Drawing.Toolbar.cornerRadius))
        .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
        // 전체 size 측정 — clamp 계산용
        .background(
            GeometryReader { geo in
                Color.clear.preference(key: ToolbarSizePreference.self, value: geo.size)
            }
        )
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func toolButton(_ spec: ToolSpec, isActive: Bool) -> some View {
        let isSelected = drawing.selectedTool == spec.tool
        // 색은 외곽 ring(작은 면적)에만 들어가고 배경/glyph는 ringColor 무관 고정.
        // → ringColor 변경 시 luminance contrast 문제 발생 안 함.
        ZStack {
            Circle()
                .fill(isActive ? Color.white.opacity(0.18) : Color.white.opacity(0.08))
                .frame(width: Tokens.Drawing.Toolbar.toolCircle, height: Tokens.Drawing.Toolbar.toolCircle)
            // active(preview) = 진한 ringColor ring / sticky-only = 옅은 ring (modifier 떼면 복귀할 곳)
            if isActive {
                Circle()
                    .stroke(accentColor, lineWidth: Tokens.Drawing.Toolbar.selectionRingWidth)
                    .frame(width: Tokens.Drawing.Toolbar.toolCircle, height: Tokens.Drawing.Toolbar.toolCircle)
            } else if isSelected {
                Circle()
                    .stroke(accentColor.opacity(0.45), lineWidth: 1)
                    .frame(width: Tokens.Drawing.Toolbar.toolCircle, height: Tokens.Drawing.Toolbar.toolCircle)
            }
            Image(systemName: spec.icon)
                .font(.system(size: Tokens.Drawing.Toolbar.toolGlyph, weight: .semibold))
                .foregroundColor(.white)
        }
        .background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: ToolFramePreference.self,
                    value: [spec.tool: geo.frame(in: .global)]
                )
            }
        )
        .animation(.easeOut(duration: 0.12), value: isActive)
    }

    @ViewBuilder
    private func thicknessButton(width w: CGFloat) -> some View {
        let isSelected = abs(w - drawing.lineWidth) < 0.01
        // 두께 dot은 "두께"를 시각화 — 색은 무관(고정 grayscale). selection은 외곽 ringColor ring.
        ZStack {
            // hit-test 영역 — 작은 dot이라도 클릭 area 넓게
            Color.clear.frame(width: Tokens.Drawing.Toolbar.thicknessHitArea, height: Tokens.Drawing.Toolbar.thicknessHitArea)
            Circle()
                .fill(Color.white.opacity(isSelected ? 0.85 : 0.30))
                .frame(width: w * 0.6 + 4, height: w * 0.6 + 4)  // 두께 비례
            if isSelected {
                Circle()
                    .stroke(accentColor, lineWidth: Tokens.Drawing.Toolbar.selectionRingWidth)
                    .frame(width: w * 0.6 + 8, height: w * 0.6 + 8)
            }
        }
        .background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: ThicknessFramePreference.self,
                    value: [w: geo.frame(in: .global)]
                )
            }
        )
        .animation(.easeOut(duration: 0.12), value: isSelected)
    }

    /// Compact drag grip (좌측). 4 dot (2x2)으로 6 dot 대비 시각 노이즈 ↓ — modern minimal.
    /// 클릭 + 드래그로 toolbar 이동.
    private var dragHandle: some View {
        VStack(spacing: Tokens.Drawing.Toolbar.dragHandleDotSpacing) {
            ForEach(0..<2) { _ in
                HStack(spacing: Tokens.Drawing.Toolbar.dragHandleDotSpacing) {
                    Circle().fill(Color.white.opacity(drawing.isDraggingToolbar ? 0.95 : 0.4))
                        .frame(width: Tokens.Drawing.Toolbar.dragHandleDot, height: Tokens.Drawing.Toolbar.dragHandleDot)
                    Circle().fill(Color.white.opacity(drawing.isDraggingToolbar ? 0.95 : 0.4))
                        .frame(width: Tokens.Drawing.Toolbar.dragHandleDot, height: Tokens.Drawing.Toolbar.dragHandleDot)
                }
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 14)
        .background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: DragHandleFramePreference.self,
                    value: geo.frame(in: .global)
                )
            }
        )
        .animation(.easeOut(duration: 0.12), value: drawing.isDraggingToolbar)
    }

    /// 색 → 단축키 번호 매핑 (a11y secondary 채널 — 색맹 사용자도 식별 가능).
    /// ⌃⌥1~7 색 직접, ⌃⌥C 색 순환. 숫자는 색 전용 (확장 안전).
    private func keyHint(for color: CursorSettings.RingColor) -> String? {
        switch color {
        case .yellow: return "1"
        case .red:    return "2"
        case .blue:   return "3"
        case .green:  return "4"
        case .cyan:   return "5"
        case .purple: return "6"
        case .white:  return "7"
        case .custom: return nil
        }
    }

    @ViewBuilder
    private func colorButton(color: CursorSettings.RingColor) -> some View {
        // 그리기 툴바의 색 = 펜 색(drawingColor). 링 색과 독립이다.
        let isSelected = settings.drawingColor == color
        let hint = keyHint(for: color)
        ZStack {
            Color.clear.frame(width: Tokens.Drawing.Toolbar.colorHitArea, height: Tokens.Drawing.Toolbar.colorHitArea)
            Circle()
                .fill(color.color)
                .overlay(Circle().stroke(Color.white.opacity(0.4), lineWidth: 1))
                .frame(width: Tokens.Drawing.Toolbar.colorDot, height: Tokens.Drawing.Toolbar.colorDot)
            if isSelected {
                // 짝수 hit area(24) - 2 = 22 짝수 → ZStack 중심선 픽셀 정렬 (sub-pixel 어긋남 X)
                // 밝은 dot(흰·노란·하늘)은 흰 ring이 본체와 union되므로 검정으로 반전
                Circle()
                    .stroke(color.needsDarkText ? Color.black.opacity(0.85) : Color.white.opacity(0.95),
                            lineWidth: Tokens.Drawing.Toolbar.selectionRingWidth)
                    .frame(width: Tokens.Drawing.Toolbar.colorHitArea - 2, height: Tokens.Drawing.Toolbar.colorHitArea - 2)
            }
            // 단축키 번호 overlay — 색 외 두번째 식별 채널.
            // 휘도 기준 contrast: 밝은 색(yellow/white/green/cyan)엔 검정, 어두운 색(red/blue/purple)엔 흰. 양쪽 다 반대 색 그림자로 대비 강화.
            if let hint {
                let darkText = color.needsDarkText
                Text(hint)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(darkText ? .black.opacity(0.85) : .white.opacity(0.95))
                    .shadow(color: (darkText ? Color.white : Color.black).opacity(0.4), radius: 0.5)
                    .frame(width: Tokens.Drawing.Toolbar.colorDot, height: Tokens.Drawing.Toolbar.colorDot, alignment: .center)
            }
        }
        .background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: ColorFramePreference.self,
                    value: [color.rawValue: geo.frame(in: .global)]
                )
            }
        )
        .animation(.easeOut(duration: 0.12), value: isSelected)
    }
}
