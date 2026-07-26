import XCTest
import CoreGraphics

// MouseEventMonitor.isStationaryClick(from:to:deadband:) — mouse-up 클릭 효과 모드에서
// "제자리 클릭이냐 드래그냐"를 판정하는 순수 함수 검증.
//
// 규칙: press↔release 이동거리가 deadband 이하면 클릭(true), 초과면 드래그(false).
//   - 경계(정확히 deadband)는 클릭으로 포함(<=).
//   - 거리만 쓰므로 좌표계·원점 무관, 대각선 이동도 유클리드 거리로 판정.
// 실사용 deadband는 Tokens.Radial.longPressDeadband(5pt)를 주입한다.

final class ClickReleaseTests: XCTestCase {

    private let db: CGFloat = 5   // Tokens.Radial.longPressDeadband과 동일 값(테스트 독립성 위해 리터럴)

    // MARK: - 제자리 클릭 (true)

    func test_samePointIsClick() {
        XCTAssertTrue(MouseEventMonitor.isStationaryClick(
            from: CGPoint(x: 100, y: 200), to: CGPoint(x: 100, y: 200), deadband: db))
    }

    func test_tinyJitterWithinDeadbandIsClick() {
        // 3pt 대각 이동(거리 ≈ 4.24) < 5 → 클릭
        XCTAssertTrue(MouseEventMonitor.isStationaryClick(
            from: CGPoint(x: 100, y: 200), to: CGPoint(x: 103, y: 203), deadband: db))
    }

    func test_axisMoveWithinDeadbandIsClick() {
        // x로만 4pt < 5 → 클릭
        XCTAssertTrue(MouseEventMonitor.isStationaryClick(
            from: CGPoint(x: 0, y: 0), to: CGPoint(x: 4, y: 0), deadband: db))
    }

    // MARK: - 경계 (deadband 정확히 == 클릭으로 포함)

    func test_exactlyDeadbandIsClick() {
        // y로 정확히 5pt = deadband → <= 이므로 클릭
        XCTAssertTrue(MouseEventMonitor.isStationaryClick(
            from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: 5), deadband: db))
    }

    // MARK: - 드래그 (false)

    func test_beyondDeadbandIsDrag() {
        // x로 6pt > 5 → 드래그
        XCTAssertFalse(MouseEventMonitor.isStationaryClick(
            from: CGPoint(x: 0, y: 0), to: CGPoint(x: 6, y: 0), deadband: db))
    }

    func test_diagonalBeyondDeadbandIsDrag() {
        // 4,4 대각 이동(거리 ≈ 5.66) > 5 → 드래그. 축별로는 각 4pt라 축 단독 비교로는 못 잡는 케이스.
        XCTAssertFalse(MouseEventMonitor.isStationaryClick(
            from: CGPoint(x: 10, y: 10), to: CGPoint(x: 14, y: 14), deadband: db))
    }

    func test_negativeDirectionMoveIsDrag() {
        // 음의 방향(좌상단으로) 이동도 거리로 판정 — 부호 무관
        XCTAssertFalse(MouseEventMonitor.isStationaryClick(
            from: CGPoint(x: 100, y: 100), to: CGPoint(x: 90, y: 100), deadband: db))
    }

    // MARK: - deadband 파라미터화 (주입값에 따라 동일 이동이 뒤집힘)

    func test_sameMoveFlipsWithDeadband() {
        let from = CGPoint(x: 0, y: 0)
        let to = CGPoint(x: 8, y: 0)   // 8pt 이동
        XCTAssertFalse(MouseEventMonitor.isStationaryClick(from: from, to: to, deadband: 5))
        XCTAssertTrue(MouseEventMonitor.isStationaryClick(from: from, to: to, deadband: 10))
    }

    func test_zeroDeadbandOnlyExactSamePointIsClick() {
        XCTAssertTrue(MouseEventMonitor.isStationaryClick(
            from: .zero, to: .zero, deadband: 0))
        XCTAssertFalse(MouseEventMonitor.isStationaryClick(
            from: .zero, to: CGPoint(x: 1, y: 0), deadband: 0))
    }
}

// MouseEventMonitor.pressUpOutcome(pending:stationary:radialActive:) — 눌림→뗌(press-release)
// 상태 머신 판정. 뗄 때 파동으로 이어받을지(ripple) / 파동 없이 인디케이터만 정리할지(cancel) /
// 처리할 press가 없는지(none)를 가른다.
//
// 규칙: press 없으면 none. 라디얼이 클릭 소비 중이면(메뉴가 가져감) 제자리여도 cancel.
//   그 외 제자리면 ripple, 이동(드래그)이면 cancel.
final class PressReleaseOutcomeTests: XCTestCase {

    // MARK: - 처리할 press 없음 (none)

    func test_noPendingIsNone() {
        // pending=false면 stationary/radial과 무관하게 none (즉시 모드 등)
        XCTAssertEqual(MouseEventMonitor.pressUpOutcome(pending: false, stationary: true, radialActive: false), .none)
        XCTAssertEqual(MouseEventMonitor.pressUpOutcome(pending: false, stationary: false, radialActive: true), .none)
    }

    // MARK: - 제자리 클릭 → 파동 (ripple)

    func test_pendingStationaryNonRadialIsRipple() {
        XCTAssertEqual(MouseEventMonitor.pressUpOutcome(pending: true, stationary: true, radialActive: false), .ripple)
    }

    // MARK: - 드래그 → 취소 (cancel)

    func test_pendingMovedNonRadialIsCancel() {
        // 제자리가 아니면(드래그) 파동 없이 취소
        XCTAssertEqual(MouseEventMonitor.pressUpOutcome(pending: true, stationary: false, radialActive: false), .cancel)
    }

    // MARK: - 라디얼 소비 → 취소 (제자리여도 메뉴가 클릭을 가져감)

    func test_radialActiveStationaryIsCancel() {
        // long-press로 라디얼이 열린 상태에서 제자리로 떼도 파동은 안 냄 — 메뉴 클릭으로 라우팅.
        XCTAssertEqual(MouseEventMonitor.pressUpOutcome(pending: true, stationary: true, radialActive: true), .cancel)
    }

    func test_radialActiveMovedIsCancel() {
        XCTAssertEqual(MouseEventMonitor.pressUpOutcome(pending: true, stationary: false, radialActive: true), .cancel)
    }

    // MARK: - radialActive 우선순위 (제자리 판정을 덮어씀)

    func test_radialOverridesStationary() {
        // stationary=true인데도 radialActive=true면 ripple이 아니라 cancel — 라디얼 우선.
        let radial = MouseEventMonitor.pressUpOutcome(pending: true, stationary: true, radialActive: true)
        let normal = MouseEventMonitor.pressUpOutcome(pending: true, stationary: true, radialActive: false)
        XCTAssertEqual(radial, .cancel)
        XCTAssertEqual(normal, .ripple)
    }
}

// CursorRuntimeState.pressHoldTargets(style:scaleIntensity:tiltAngle:tiltAxis:) — "버튼 뗄 때" press
// 유지 상태의 세 채널(scale, 상하 tiltX, 좌우 tiltY) 목표값.
// 핵심 불변: **scale과 tilt는 배타** — 어느 설정이든 정확히 한 채널만 rest에서 벗어난다.
// (rest: scale=1.0, tilt 채널=0°.) tilt일 때 방향(축)이 tiltX/tiltY 중 어디에 각도를 넣을지 가른다.
final class ClickReleasePressHoldTests: XCTestCase {

    // 대표 강도·각도 — 테스트 독립성을 위해 토큰 기본값을 인자로 명시.
    private let intensity = Tokens.ClickPress.scaleIntensityDefault
    private let angle = Tokens.Tilt.pressSwing

    private func targets(_ style: CursorSettings.ClickReleaseStyle,
                         intensity: Double? = nil,
                         angle: Double? = nil,
                         axis: CursorSettings.ClickReleaseTiltAxis = .horizontal,
                         mirrored: Bool = false)
        -> (scale: CGFloat, tiltX: Double, tiltY: Double) {
        CursorRuntimeState.pressHoldTargets(
            style: style,
            scaleIntensity: intensity ?? self.intensity,
            tiltAngle: angle ?? self.angle,
            tiltAxis: axis,
            mirrored: mirrored)
    }

    // MARK: - 스타일별 목표값 매핑

    func test_scaleStyleContractsOnlyScaleChannel() {
        let t = targets(.scale)
        XCTAssertEqual(t.scale, CursorRuntimeState.scaleTargets(intensity: intensity).press)  // 강도 기반 수축
        XCTAssertLessThan(t.scale, 1.0)   // 어떤 강도든 수축
        XCTAssertEqual(t.tiltX, 0)        // 두 틸트 채널 rest
        XCTAssertEqual(t.tiltY, 0)
    }

    func test_tiltHorizontalOpensOnlyYChannel() {
        // 좌우(여닫이 문) = Y축 — tiltY에 각도, tiltX·scale은 rest.
        let t = targets(.tilt, axis: .horizontal)
        XCTAssertEqual(t.scale, 1.0)
        XCTAssertEqual(t.tiltX, 0)
        XCTAssertEqual(t.tiltY, angle)
    }

    func test_tiltVerticalOpensOnlyXChannel() {
        // 상하 = X축 — tiltX에 각도, tiltY·scale은 rest.
        let t = targets(.tilt, axis: .vertical)
        XCTAssertEqual(t.scale, 1.0)
        XCTAssertEqual(t.tiltX, angle)
        XCTAssertEqual(t.tiltY, 0)
    }

    func test_tiltAngleFollowsSetting() {
        // 각도 슬라이더 값이 그대로 활성 채널에 실린다(방향 무관 크기 동일).
        let h = targets(.tilt, angle: 42, axis: .horizontal)
        let v = targets(.tilt, angle: 42, axis: .vertical)
        XCTAssertEqual(h.tiltY, 42)
        XCTAssertEqual(v.tiltX, 42)
    }

    // MARK: - 배타 불변 (정확히 한 채널만 rest에서 벗어남 — 모든 스타일×방향×강도/각도 경계)

    func test_exactlyOneChannelDepartsRest() {
        for style in CursorSettings.ClickReleaseStyle.allCases {
            for axis in CursorSettings.ClickReleaseTiltAxis.allCases {
                for inten in [0.0, intensity, 1.0] {
                    for ang in [Tokens.Tilt.pressSwingMin, angle, Tokens.Tilt.pressSwingMax] {
                        let t = targets(style, intensity: inten, angle: ang, axis: axis)
                        let scaleActive = t.scale != 1.0
                        let tiltActive = (t.tiltX != 0) || (t.tiltY != 0)
                        // scale XOR tilt — 정확히 하나만.
                        XCTAssertTrue(scaleActive != tiltActive,
                                      "style \(style)/axis \(axis)/i \(inten)/a \(ang): scale↔tilt 배타 위반")
                        // tilt 두 축도 동시 활성 금지(방향은 택일).
                        XCTAssertFalse((t.tiltX != 0) && (t.tiltY != 0),
                                       "style \(style)/axis \(axis): 두 틸트 축 동시 활성")
                    }
                }
            }
        }
    }

    // MARK: - 열림 각도 기본값은 슬라이더 범위 안, "확실히 열림" 이상

    func test_tiltDefaultOpenAngleIsWithinSliderRange() {
        // 기본 열림 각도는 슬라이더 하한~상한(10°~90°) 안에 있어야 하고, 하한보다 확실히 커
        // "열린 문"으로 읽혀야 한다. (범위 확대로 기본 45°는 warp 32°를 넘지만 X/Y 별개 채널이라 무방.)
        XCTAssertGreaterThan(Tokens.Tilt.pressSwing, Tokens.Tilt.pressSwingMin)
        XCTAssertLessThanOrEqual(Tokens.Tilt.pressSwing, Tokens.Tilt.pressSwingMax)
    }
}

// CursorRuntimeState.scaleTargets(intensity:) — scale 스타일 강도(0~1)를 (수축 배율, 확대 정점 배율)로
// 매핑. **강도 0.5를 고정 앵커로 하는 piecewise 선형**이라, 범위를 넓혀도 0.5는 항상 legacy(0.85/1.12).
// 앵커 정확 일치·강/약 끝·piecewise seam 연속성·단조성·clamp를 검증한다.
final class ClickReleaseScaleIntensityTests: XCTestCase {

    private let acc: CGFloat = 1e-6

    // MARK: - 범위 endpoint

    func test_intensityZeroIsWeakest() {
        // 강도 0 = 약 — 가장 얕은 수축(pressScaleMax, 1.0에 가까움)·가장 약한 확대(releaseScaleMin).
        let t = CursorRuntimeState.scaleTargets(intensity: 0)
        XCTAssertEqual(t.press, Tokens.ClickPress.pressScaleMax, accuracy: acc)
        XCTAssertEqual(t.release, Tokens.ClickPress.releaseScaleMin, accuracy: acc)
    }

    func test_intensityOneIsStrongest() {
        // 강도 1 = 강 — 가장 깊은 수축(pressScaleMin)·가장 큰 확대(releaseScaleMax).
        let t = CursorRuntimeState.scaleTargets(intensity: 1)
        XCTAssertEqual(t.press, Tokens.ClickPress.pressScaleMin, accuracy: acc)
        XCTAssertEqual(t.release, Tokens.ClickPress.releaseScaleMax, accuracy: acc)
    }

    // MARK: - 기본 지점 = legacy 동작 (수축 0.85 / 확대 1.12) — piecewise 앵커

    func test_defaultIntensityMatchesLegacyValues() {
        let t = CursorRuntimeState.scaleTargets(intensity: Tokens.ClickPress.scaleIntensityDefault)
        XCTAssertEqual(t.press, 0.85, accuracy: 1e-4)    // legacy pressScale
        XCTAssertEqual(t.release, 1.12, accuracy: 1e-4)  // legacy releaseScale (= endDrag 1.12)
        // 앵커 토큰과도 정확히 일치 — 범위를 넓혀도 0.5가 앵커에 고정됨을 코드로 보장.
        XCTAssertEqual(t.press, Tokens.ClickPress.pressScaleAnchor, accuracy: acc)
        XCTAssertEqual(t.release, Tokens.ClickPress.releaseScaleAnchor, accuracy: acc)
    }

    // MARK: - piecewise seam 연속성 (강도 0.5 양쪽 극한이 앵커로 수렴)

    func test_piecewiseSeamIsContinuousAtAnchor() {
        // 0.5 바로 아래·위가 앵커에 근접 — 두 구간이 앵커에서 끊김 없이 이어진다(seam 연속).
        let below = CursorRuntimeState.scaleTargets(intensity: 0.5 - 1e-4)
        let above = CursorRuntimeState.scaleTargets(intensity: 0.5 + 1e-4)
        XCTAssertEqual(below.press, Tokens.ClickPress.pressScaleAnchor, accuracy: 1e-3)
        XCTAssertEqual(above.press, Tokens.ClickPress.pressScaleAnchor, accuracy: 1e-3)
        XCTAssertEqual(below.release, Tokens.ClickPress.releaseScaleAnchor, accuracy: 1e-3)
        XCTAssertEqual(above.release, Tokens.ClickPress.releaseScaleAnchor, accuracy: 1e-3)
    }

    // MARK: - 강한 끝이 legacy(0.85/1.12)보다 확실히 더 깊고/크다 (범위 확대 확인)

    func test_strongEndExceedsLegacy() {
        let strong = CursorRuntimeState.scaleTargets(intensity: 1.0)
        XCTAssertLessThan(strong.press, 0.85)     // 더 깊은 수축
        XCTAssertGreaterThan(strong.release, 1.12) // 더 큰 확대
    }

    // MARK: - clamp (범위 밖 입력)

    func test_intensityClampsBelowZero() {
        let t = CursorRuntimeState.scaleTargets(intensity: -0.5)
        XCTAssertEqual(t.press, Tokens.ClickPress.pressScaleMax, accuracy: acc)
        XCTAssertEqual(t.release, Tokens.ClickPress.releaseScaleMin, accuracy: acc)
    }

    func test_intensityClampsAboveOne() {
        let t = CursorRuntimeState.scaleTargets(intensity: 2.0)
        XCTAssertEqual(t.press, Tokens.ClickPress.pressScaleMin, accuracy: acc)
        XCTAssertEqual(t.release, Tokens.ClickPress.releaseScaleMax, accuracy: acc)
    }

    // MARK: - 단조성 (강도↑ → 더 깊이 수축·더 크게 확장)

    func test_monotonic() {
        // piecewise 두 구간·앵커 seam을 가로질러 전 구간 단조여야 한다(0.05 간격 sweep).
        var prev = CursorRuntimeState.scaleTargets(intensity: 0)
        for i in stride(from: 0.05, through: 1.0, by: 0.05) {
            let cur = CursorRuntimeState.scaleTargets(intensity: i)
            XCTAssertLessThan(cur.press, prev.press, "intensity \(i): 수축이 단조 감소가 아님")
            XCTAssertGreaterThan(cur.release, prev.release, "intensity \(i): 확대가 단조 증가가 아님")
            prev = cur
        }
    }

    // MARK: - 유지 배율은 항상 <1, 확대 배율은 항상 >1 (불변)

    func test_pressAlwaysBelowOne_releaseAlwaysAboveOne() {
        for i in stride(from: 0.0, through: 1.0, by: 0.1) {
            let t = CursorRuntimeState.scaleTargets(intensity: i)
            XCTAssertLessThan(t.press, 1.0, "intensity \(i): 수축 배율이 1 이상")
            XCTAssertGreaterThan(t.release, 1.0, "intensity \(i): 확대 배율이 1 이하")
        }
    }
}

// 좌우 미러 (우클릭) — CursorRuntimeState.mirrorScale / mirrorAngle / mirrorTargets +
// pressHoldTargets(mirrored:). 우클릭은 좌클릭을 rest 기준으로 반사한 값이어야 한다:
//   - scale: rest 1.0 기준 반사 `2 − s` (수축 0.85 ↔ 확대 1.15, 확장 pulse 1.12 ↔ 수축 pulse 0.88)
//   - tilt : rest 0° 기준 부호 반전 (반대 방향 열림)
// 반사는 rest 고정점 involution이라 **활성 채널을 안 바꾼다**(배타 XOR가 좌·우 모두 성립).
final class ClickReleaseMirrorTests: XCTestCase {

    private let acc: CGFloat = 1e-9
    private let intensity = Tokens.ClickPress.scaleIntensityDefault
    private let angle = Tokens.Tilt.pressSwing

    private func targets(_ style: CursorSettings.ClickReleaseStyle,
                         intensity: Double? = nil,
                         angle: Double? = nil,
                         axis: CursorSettings.ClickReleaseTiltAxis = .horizontal,
                         mirrored: Bool)
        -> (scale: CGFloat, tiltX: Double, tiltY: Double) {
        CursorRuntimeState.pressHoldTargets(
            style: style,
            scaleIntensity: intensity ?? self.intensity,
            tiltAngle: angle ?? self.angle,
            tiltAxis: axis,
            mirrored: mirrored)
    }

    // MARK: - 단위 반사 함수

    func test_mirrorScaleReflectsAboutOne() {
        // 1.0 기준 반사 — 수축 ↔ 확대. legacy 값들로 확인.
        XCTAssertEqual(CursorRuntimeState.mirrorScale(0.85), 1.15, accuracy: acc)   // 수축 → 확대
        XCTAssertEqual(CursorRuntimeState.mirrorScale(1.12), 0.88, accuracy: acc)   // 확장 pulse → 수축 pulse
        XCTAssertEqual(CursorRuntimeState.mirrorScale(1.0), 1.0, accuracy: acc)     // rest 고정점
    }

    func test_mirrorScaleIsInvolution() {
        for s in stride(from: 0.5, through: 1.5, by: 0.05) {
            let once = CursorRuntimeState.mirrorScale(CGFloat(s))
            XCTAssertEqual(CursorRuntimeState.mirrorScale(once), CGFloat(s), accuracy: 1e-6)
        }
    }

    func test_mirrorAngleFlipsSign() {
        XCTAssertEqual(CursorRuntimeState.mirrorAngle(45), -45, accuracy: 1e-12)
        XCTAssertEqual(CursorRuntimeState.mirrorAngle(-30), 30, accuracy: 1e-12)
        XCTAssertEqual(CursorRuntimeState.mirrorAngle(0), 0, accuracy: 1e-12)      // rest 고정점
    }

    // MARK: - mirrorTargets: rest 고정점 · involution

    func test_mirrorTargetsFixesRest() {
        // rest (1.0, 0, 0)은 미러해도 그대로 — 활성 채널이 안 생긴다.
        let m = CursorRuntimeState.mirrorTargets((scale: 1.0, tiltX: 0, tiltY: 0))
        XCTAssertEqual(m.scale, 1.0, accuracy: acc)
        XCTAssertEqual(m.tiltX, 0, accuracy: 1e-12)
        XCTAssertEqual(m.tiltY, 0, accuracy: 1e-12)
    }

    func test_mirrorTargetsIsInvolution() {
        // 두 번 미러하면 원상복귀(우클릭의 미러의 미러 = 좌클릭).
        for style in CursorSettings.ClickReleaseStyle.allCases {
            for axis in CursorSettings.ClickReleaseTiltAxis.allCases {
                let fwd = targets(style, axis: axis, mirrored: false)
                let twice = CursorRuntimeState.mirrorTargets(CursorRuntimeState.mirrorTargets(fwd))
                XCTAssertEqual(twice.scale, fwd.scale, accuracy: 1e-6)
                XCTAssertEqual(twice.tiltX, fwd.tiltX, accuracy: 1e-9)
                XCTAssertEqual(twice.tiltY, fwd.tiltY, accuracy: 1e-9)
            }
        }
    }

    // MARK: - 스타일별 좌↔우 대칭

    func test_scaleStyleMirrorsAboutOne() {
        // 좌: 수축(<1). 우: 1.0 기준 반사 확대(>1). 정확히 2 − 좌.
        let left = targets(.scale, mirrored: false)
        let right = targets(.scale, mirrored: true)
        XCTAssertLessThan(left.scale, 1.0)
        XCTAssertGreaterThan(right.scale, 1.0)
        XCTAssertEqual(right.scale, 2 - left.scale, accuracy: acc)
        XCTAssertEqual(right.scale, CursorRuntimeState.mirrorScale(left.scale), accuracy: acc)
        // tilt 채널은 둘 다 rest.
        XCTAssertEqual(right.tiltX, 0, accuracy: 1e-12)
        XCTAssertEqual(right.tiltY, 0, accuracy: 1e-12)
    }

    func test_tiltHorizontalMirrorsOppositeDirection() {
        // 좌우 여닫이(Y축): 좌 = +angle, 우 = −angle (반대 방향으로 열림). X·scale은 rest.
        let left = targets(.tilt, axis: .horizontal, mirrored: false)
        let right = targets(.tilt, axis: .horizontal, mirrored: true)
        XCTAssertEqual(left.tiltY, angle, accuracy: 1e-12)
        XCTAssertEqual(right.tiltY, -angle, accuracy: 1e-12)
        XCTAssertEqual(right.tiltX, 0, accuracy: 1e-12)
        XCTAssertEqual(right.scale, 1.0, accuracy: acc)
    }

    func test_tiltVerticalMirrorsOppositeDirection() {
        // 상하(X축): 좌 = +angle, 우 = −angle. Y·scale은 rest.
        let left = targets(.tilt, axis: .vertical, mirrored: false)
        let right = targets(.tilt, axis: .vertical, mirrored: true)
        XCTAssertEqual(left.tiltX, angle, accuracy: 1e-12)
        XCTAssertEqual(right.tiltX, -angle, accuracy: 1e-12)
        XCTAssertEqual(right.tiltY, 0, accuracy: 1e-12)
        XCTAssertEqual(right.scale, 1.0, accuracy: acc)
    }

    // MARK: - 배타 XOR 불변이 미러(우클릭)에서도 성립

    func test_mirrorPreservesExclusiveChannel() {
        for style in CursorSettings.ClickReleaseStyle.allCases {
            for axis in CursorSettings.ClickReleaseTiltAxis.allCases {
                for inten in [0.0, intensity, 1.0] {
                    for ang in [Tokens.Tilt.pressSwingMin, angle, Tokens.Tilt.pressSwingMax] {
                        let t = targets(style, intensity: inten, angle: ang, axis: axis, mirrored: true)
                        let scaleActive = t.scale != 1.0
                        let tiltActive = (t.tiltX != 0) || (t.tiltY != 0)
                        XCTAssertTrue(scaleActive != tiltActive,
                                      "mirror style \(style)/axis \(axis)/i \(inten)/a \(ang): scale↔tilt 배타 위반")
                        XCTAssertFalse((t.tiltX != 0) && (t.tiltY != 0),
                                       "mirror style \(style)/axis \(axis): 두 틸트 축 동시 활성")
                    }
                }
            }
        }
    }

    // MARK: - scale 릴리스 pulse도 미러 (좌 확장 ↔ 우 수축)

    func test_scaleReleasePulseMirrors() {
        // 좌 릴리스 = 확장 정점(>1). 우 릴리스 = 1.0 기준 반사(수축 pulse<1). AppDelegate가
        // releaseRingPress(mirrored:)에서 mirrorScale(release)로 쓰는 값과 동일.
        let releaseLeft = CursorRuntimeState.scaleTargets(intensity: intensity).release
        let releaseRight = CursorRuntimeState.mirrorScale(releaseLeft)
        XCTAssertGreaterThan(releaseLeft, 1.0)                        // 좌: 확장
        XCTAssertLessThan(releaseRight, 1.0)                          // 우: 수축
        XCTAssertEqual(releaseRight, 2 - releaseLeft, accuracy: acc)  // 1.0 기준 반사
        XCTAssertEqual(releaseLeft, 1.12, accuracy: 1e-4)            // 기본 강도 legacy
        XCTAssertEqual(releaseRight, 0.88, accuracy: 1e-4)          // 미러 정점
    }
}
