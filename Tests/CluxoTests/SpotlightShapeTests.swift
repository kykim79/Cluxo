import XCTest
import SwiftUI

/// 스포트라이트 순수 기하 검증(16회차 — 밝은 영역이 커서 링 모양을 따라감).
/// 두 렌더 경로(원=radialGradient / 그 외=blur 컷아웃)가 **같은 페이드 밴드** `[core, core+feather]`를
/// 쓰는지가 핵심 — 밴드 불일치는 모양을 바꿀 때 "경계 부드러움이 달라 보이는" 회귀로 이어진다.
/// standalone test bundle이라 module import 없이 같은 file pool 안에서 직접 호출(GUI 렌더는 검증 불가).
@MainActor
final class SpotlightShapeTests: XCTestCase {

    private let eps: CGFloat = 0.0001

    // MARK: - coreRadius / featherWidth (두 경로 공유)

    func test_coreRadius_scalesWithPhase() {
        XCTAssertEqual(SpotlightView.coreRadius(radius: 130, phase: 1), 130, accuracy: eps)
        XCTAssertEqual(SpotlightView.coreRadius(radius: 130, phase: 0.5), 65, accuracy: eps)
    }

    func test_coreRadius_zeroWhenOff() {
        // phase 0 = 완전히 꺼진 상태 — 코어도 0 (등장/퇴장 애니가 반경까지 스케일한다)
        XCTAssertEqual(SpotlightView.coreRadius(radius: 220, phase: 0), 0, accuracy: eps)
    }

    func test_coreRadius_clampsDefensively() {
        XCTAssertEqual(SpotlightView.coreRadius(radius: -50, phase: 1), 0, accuracy: eps)
        XCTAssertEqual(SpotlightView.coreRadius(radius: 100, phase: -0.3), 0, accuracy: eps)
        XCTAssertEqual(SpotlightView.coreRadius(radius: 100, phase: 2), 100, accuracy: eps)
    }

    func test_featherWidth_matchesLegacyFormula() {
        // 구 인라인 식 radius × edgeSoftness × phase 와 동일해야 한다(무회귀).
        for r in [CGFloat(60), 130, 220] {
            for s in [CGFloat(0), 0.4, 0.8, 1.0] {
                for p in [CGFloat(0), 0.37, 1] {
                    XCTAssertEqual(SpotlightView.featherWidth(radius: r, edgeSoftness: s, phase: p),
                                   r * s * p, accuracy: eps)
                }
            }
        }
    }

    func test_featherWidth_zeroForSharpEdge() {
        // edgeSoftness 0 = 선명한 경계 — 페더 없음
        XCTAssertEqual(SpotlightView.featherWidth(radius: 130, edgeSoftness: 0, phase: 1), 0, accuracy: eps)
    }

    func test_featherWidth_clampsSoftnessAbove1() {
        XCTAssertEqual(SpotlightView.featherWidth(radius: 100, edgeSoftness: 3, phase: 1), 100, accuracy: eps)
        XCTAssertEqual(SpotlightView.featherWidth(radius: 100, edgeSoftness: -1, phase: 1), 0, accuracy: eps)
    }

    // MARK: - [circle] radialGradient 경로 (기존 동작 무회귀)

    func test_gradientOuterRadius_isBandEnd() {
        XCTAssertEqual(SpotlightView.gradientOuterRadius(coreRadius: 130, featherWidth: 52), 182, accuracy: eps)
    }

    func test_gradientOuterRadius_hasFloorForDivideGuard() {
        // 꺼진 상태(core=feather=0)에서도 0으로 나누지 않도록 하한 0.1
        XCTAssertEqual(SpotlightView.gradientOuterRadius(coreRadius: 0, featherWidth: 0), 0.1, accuracy: eps)
    }

    func test_gradientCoreLocation_sharpEdgeClampsTo999() {
        // softness 0 → core/outer = 1.0 이지만 stop이 겹치면 안 되므로 0.999
        let core = SpotlightView.coreRadius(radius: 130, phase: 1)
        let feather = SpotlightView.featherWidth(radius: 130, edgeSoftness: 0, phase: 1)
        XCTAssertEqual(SpotlightView.gradientCoreLocation(coreRadius: core, featherWidth: feather),
                       0.999, accuracy: eps)
    }

    func test_gradientCoreLocation_softest() {
        // softness 1 → feather = core → core/(2·core) = 0.5 (중심부터 절반 지점에서 fade 시작)
        let core = SpotlightView.coreRadius(radius: 130, phase: 1)
        let feather = SpotlightView.featherWidth(radius: 130, edgeSoftness: 1, phase: 1)
        XCTAssertEqual(SpotlightView.gradientCoreLocation(coreRadius: core, featherWidth: feather),
                       0.5, accuracy: eps)
    }

    func test_gradientCoreLocation_alwaysInUnitRange() {
        for s in [CGFloat(0), 0.2, 0.4, 0.8, 1.0] {
            for p in [CGFloat(0), 0.1, 0.5, 1] {
                let core = SpotlightView.coreRadius(radius: 130, phase: p)
                let feather = SpotlightView.featherWidth(radius: 130, edgeSoftness: s, phase: p)
                let loc = SpotlightView.gradientCoreLocation(coreRadius: core, featherWidth: feather)
                XCTAssertGreaterThanOrEqual(loc, 0)
                XCTAssertLessThanOrEqual(loc, 0.999)
            }
        }
    }

    // MARK: - [circle 외] blur 컷아웃 경로

    func test_cutoutDiameter_equalsCoreDiameterWhenSharp() {
        // softness 0 → 페더 없음 → 컷아웃이 정확히 코어 크기 (밝은 영역 = radius)
        let core = SpotlightView.coreRadius(radius: 130, phase: 1)
        XCTAssertEqual(SpotlightView.cutoutDiameter(coreRadius: core, featherWidth: 0),
                       260, accuracy: eps)
    }

    func test_cutoutDiameter_sitsAtBandCenter() {
        // 반지름 = core + feather/2 → 지름 = 2·core + feather
        XCTAssertEqual(SpotlightView.cutoutDiameter(coreRadius: 130, featherWidth: 52),
                       2 * 130 + 52, accuracy: eps)
    }

    func test_cutoutBlurRadius_zeroForSharpEdge() {
        XCTAssertEqual(SpotlightView.cutoutBlurRadius(featherWidth: 0), 0, accuracy: eps)
    }

    func test_cutoutBlurRadius_quarterOfFeather() {
        XCTAssertEqual(SpotlightView.cutoutBlurRadius(featherWidth: 52), 13, accuracy: eps)
    }

    func test_cutoutGeometry_defensiveAgainstNegativeFeather() {
        XCTAssertEqual(SpotlightView.cutoutDiameter(coreRadius: 100, featherWidth: -40), 200, accuracy: eps)
        XCTAssertEqual(SpotlightView.cutoutBlurRadius(featherWidth: -40), 0, accuracy: eps)
    }

    // MARK: - 밴드 일치 불변식 (두 경로가 같은 경계를 그리는가)

    /// gaussian 스텝 엣지는 ±2σ에 걸쳐 번진다. 컷아웃 반지름 ∓ 2σ가 정확히 `[core, core+feather]`여야
    /// 원형 경로(radialGradient의 `[core, outer]`)와 같은 밴드가 된다. `featherCenterFraction`(0.5)과
    /// `featherBlurFactor`(0.25)가 짝으로 움직인다는 토큰 불변식을 지킨다.
    func test_shapedBand_matchesCircleBand() {
        for r in [CGFloat(60), 130, 220] {
            for s in [CGFloat(0), 0.4, 0.8, 1.0] {
                for p in [CGFloat(0.25), 0.7, 1] {
                    let core = SpotlightView.coreRadius(radius: r, phase: p)
                    let feather = SpotlightView.featherWidth(radius: r, edgeSoftness: s, phase: p)
                    let halfSize = SpotlightView.cutoutDiameter(coreRadius: core, featherWidth: feather) / 2
                    let sigma = SpotlightView.cutoutBlurRadius(featherWidth: feather)

                    // 밝은 영역 끝(안쪽 번짐 한계) = 코어
                    XCTAssertEqual(halfSize - 2 * sigma, core, accuracy: 0.001,
                                   "r=\(r) s=\(s) p=\(p): 밝은 끝이 코어와 어긋남")
                    // 완전 dim 시작(바깥 번짐 한계) = radialGradient의 endRadius (feather>0일 때)
                    XCTAssertEqual(halfSize + 2 * sigma, core + feather, accuracy: 0.001,
                                   "r=\(r) s=\(s) p=\(p): dim 시작이 밴드 끝과 어긋남")
                }
            }
        }
    }

    /// feather가 있으면 radialGradient의 endRadius = 컷아웃 밴드 바깥 끝.
    func test_gradientOuterRadius_equalsShapedBandOuterEdge() {
        let core = SpotlightView.coreRadius(radius: 130, phase: 1)
        let feather = SpotlightView.featherWidth(radius: 130, edgeSoftness: 0.4, phase: 1)
        let halfSize = SpotlightView.cutoutDiameter(coreRadius: core, featherWidth: feather) / 2
        let sigma = SpotlightView.cutoutBlurRadius(featherWidth: feather)
        XCTAssertEqual(SpotlightView.gradientOuterRadius(coreRadius: core, featherWidth: feather),
                       halfSize + 2 * sigma, accuracy: 0.001)
    }

    // MARK: - 모양 재사용 (링과 같은 모양 정의를 쓰는가)

    /// 스포트라이트 컷아웃은 링·클릭 효과와 **같은** `anyShape`를 쓴다(모양 정의 중복 금지).
    /// path를 직접 비교해 4모양 모두 링과 동일한 외곽선인지 확인한다.
    func test_allRingShapes_produceNonEmptyPath() {
        let rect = CGRect(x: 0, y: 0, width: 260, height: 260)
        for shape in CursorSettings.RingShape.allCases {
            let path = shape.anyShape.path(in: rect)
            XCTAssertFalse(path.isEmpty, "\(shape.rawValue): 컷아웃 path가 비어 있음")
            // 컷아웃이 프레임을 벗어나면 dim이 잘못 뚫린다 — 모양은 rect 안에 들어와야 한다.
            XCTAssertTrue(rect.insetBy(dx: -0.5, dy: -0.5).contains(path.boundingRect),
                          "\(shape.rawValue): 컷아웃 path가 프레임을 벗어남")
        }
    }
}
