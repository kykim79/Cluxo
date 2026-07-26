import XCTest
import CoreGraphics

/// 커서 링 채움 스타일의 순수 기하 검증 — 방사형 눈금 각도/반지름, dash 패턴.
///
/// GUI(눈금 렌더·그라디언트 발색)는 test host 없는 번들이라 검증 불가 — 여기서는 View가 호출하는
/// `RingFillGeometry`의 값 매핑만 못박는다. dash 값은 리터럴이 아니라 `Tokens.RingFill`과 대조해
/// (토큰과 단일 출처) 토큰을 튜닝해도 테스트가 함께 따라가게 한다.
final class RingFillTests: XCTestCase {

    private let accuracy: Double = 1e-9

    // MARK: - tickAngles — 12시(-90°)부터 시계방향 등간격

    func test_tickAngles_emptyForNonPositiveCount() {
        XCTAssertTrue(RingFillGeometry.tickAngles(count: 0).isEmpty)
        XCTAssertTrue(RingFillGeometry.tickAngles(count: -3).isEmpty)
    }

    func test_tickAngles_startsAtTopAndIsEvenlySpaced() {
        let a = RingFillGeometry.tickAngles(count: 4)
        XCTAssertEqual(a.count, 4)
        XCTAssertEqual(a[0], -Double.pi / 2, accuracy: accuracy)  // 12시(위)
        XCTAssertEqual(a[1],  0,             accuracy: accuracy)  // 3시(오른쪽)
        XCTAssertEqual(a[2],  Double.pi / 2, accuracy: accuracy)  // 6시(아래)
        XCTAssertEqual(a[3],  Double.pi,     accuracy: accuracy)  // 9시(왼쪽)
    }

    func test_tickAngles_countAndUniformStep() {
        let n = 24
        let a = RingFillGeometry.tickAngles(count: n)
        XCTAssertEqual(a.count, n)
        let step = 2 * Double.pi / Double(n)
        for i in 1..<n {
            XCTAssertEqual(a[i] - a[i - 1], step, accuracy: accuracy)
        }
    }

    // MARK: - tickRadii — 링 반지름에서 안쪽으로 length

    func test_tickRadii_drawsInward() {
        let r = RingFillGeometry.tickRadii(outerRadius: 27, length: 8)
        XCTAssertEqual(r.outer, 27, accuracy: accuracy)
        XCTAssertEqual(r.inner, 19, accuracy: accuracy)  // 27 - 8
    }

    func test_tickRadii_clampsWhenLengthExceedsRadius() {
        let r = RingFillGeometry.tickRadii(outerRadius: 10, length: 30)
        XCTAssertEqual(r.inner, 0, accuracy: accuracy)   // 음수 방지
        XCTAssertEqual(r.outer, 10, accuracy: accuracy)
    }

    func test_tickRadii_defensiveOnNegativeInputs() {
        let r = RingFillGeometry.tickRadii(outerRadius: -5, length: -5)
        XCTAssertEqual(r.inner, 0, accuracy: accuracy)
        XCTAssertEqual(r.outer, 0, accuracy: accuracy)
    }

    // MARK: - outlineRadius — 모양별 ray-외곽선 교차 반경 r(θ) (14회차, 방사 눈금 전 모양 확장)

    private let radAccuracy: Double = 1e-6
    /// 대표 각도(라디안): 0=+x(3시), 30·45·60·90·135·180·270°.
    private func rad(_ deg: Double) -> Double { deg * Double.pi / 180 }

    func test_outlineRadius_circleIsConstant() {
        // 원: 각도 무관 상수 = size/2.
        let size: CGFloat = 54, half: CGFloat = 27
        for deg in stride(from: 0.0, to: 360.0, by: 13.0) {
            XCTAssertEqual(RingFillGeometry.outlineRadius(shape: .circle, angle: rad(deg), size: size, cornerRadius: size * 0.28),
                           half, accuracy: radAccuracy, "원은 \(deg)°에서도 상수 반경")
        }
    }

    func test_outlineRadius_defensiveOnNonPositiveSize() {
        for shape in CursorSettings.RingShape.allCases {
            XCTAssertEqual(RingFillGeometry.outlineRadius(shape: shape, angle: 0.7, size: 0, cornerRadius: 0), 0)
            XCTAssertEqual(RingFillGeometry.outlineRadius(shape: shape, angle: 0.7, size: -40, cornerRadius: 10), 0)
        }
    }

    func test_outlineRadius_rhombusVertexAndEdge() {
        // 마름모: 변 중앙 45°는 그대로 a/√2(정확). 꼭지점(0°/90°)은 둥근 보정으로 날카로운 a보다 안쪽 =
        // vertexRatio·a = (1 − ½·0.2·(1−cos90°))·a = 0.9a (cornerFraction 0.2, 15회차 overshoot 보정).
        let size: CGFloat = 100, a: CGFloat = 50
        let vertexRatio: CGFloat = 1 - 0.5 * 0.2 * (1 - CGFloat(cos(Double.pi / 2)))   // 0.9
        XCTAssertEqual(RingFillGeometry.outlineRadius(shape: .rhombus, angle: rad(0),  size: size, cornerRadius: 0), vertexRatio * a, accuracy: radAccuracy)
        XCTAssertEqual(RingFillGeometry.outlineRadius(shape: .rhombus, angle: rad(90), size: size, cornerRadius: 0), vertexRatio * a, accuracy: radAccuracy)
        XCTAssertEqual(RingFillGeometry.outlineRadius(shape: .rhombus, angle: rad(45), size: size, cornerRadius: 0),
                       a / CGFloat(2.0.squareRoot()), accuracy: radAccuracy)
        // 보정은 꼭지점을 **안쪽으로만** 당긴다(날카로운 a보다 작아야 눈금이 외곽선 밖으로 안 나감).
        XCTAssertLessThan(RingFillGeometry.outlineRadius(shape: .rhombus, angle: rad(0), size: size, cornerRadius: 0), a)
    }

    func test_outlineRadius_hexagonNormalAndVertex() {
        // 정육각형(pointy-top): +x(0°)는 변 법선 → apothem = a·cos30(정확·불변). 꼭지점(30°/90°)은 둥근 보정 =
        // vertexRatio·a = (1 − ½·0.28·(1−cos60°))·a = 0.93a (cornerFraction 0.28, 15회차 overshoot 보정).
        let size: CGFloat = 100, a: CGFloat = 50
        let apothem = a * CGFloat(cos(Double.pi / 6))
        let vertexRatio: CGFloat = 1 - 0.5 * 0.28 * (1 - CGFloat(cos(Double.pi / 3)))   // 0.93
        XCTAssertEqual(RingFillGeometry.outlineRadius(shape: .hexagon, angle: rad(0),  size: size, cornerRadius: 0), apothem, accuracy: radAccuracy)
        XCTAssertEqual(RingFillGeometry.outlineRadius(shape: .hexagon, angle: rad(30), size: size, cornerRadius: 0), vertexRatio * a, accuracy: radAccuracy)
        XCTAssertEqual(RingFillGeometry.outlineRadius(shape: .hexagon, angle: rad(90), size: size, cornerRadius: 0), vertexRatio * a, accuracy: radAccuracy)
        XCTAssertLessThan(RingFillGeometry.outlineRadius(shape: .hexagon, angle: rad(30), size: size, cornerRadius: 0), a)
    }

    func test_outlineRadius_vertexCorrectionOnlyNearVertex() {
        // 꼭지점 보정은 **꼭지점 부근에서만** 적용된다 — 변(edge) 위에선 날카로운 값 그대로(정확).
        // 마름모 변 중앙(45°)·육각형 변 법선(0°)은 보정 계수 1이라 sharp와 동일해야 한다(위 두 테스트가 이미
        // 확인). 여기선 꼭지점이 항상 [apothem, 원둘레반경 a) 안쪽으로 당겨졌는지 경계를 못박는다.
        let size: CGFloat = 120, a: CGFloat = 60
        // 마름모 꼭지점: apothem(a/√2) < 보정된 꼭지점(0.9a) < a.
        let rV = RingFillGeometry.outlineRadius(shape: .rhombus, angle: rad(0), size: size, cornerRadius: 0)
        XCTAssertGreaterThan(rV, a / CGFloat(2.0.squareRoot()))
        XCTAssertLessThan(rV, a)
        // 육각형 꼭지점: apothem(a·cos30) < 보정된 꼭지점(0.93a) < a.
        let hV = RingFillGeometry.outlineRadius(shape: .hexagon, angle: rad(30), size: size, cornerRadius: 0)
        XCTAssertGreaterThan(hV, a * CGFloat(cos(Double.pi / 6)))
        XCTAssertLessThan(hV, a)
    }

    func test_outlineRadius_squircleFlatEdgeAndRoundedCorner() {
        // 둥근 사각형: 변 중앙(0°/90°)은 평면 변 → a. 모서리(45°)는 둥글어 날카로운 a√2보다 작고 a보다 큼.
        let size: CGFloat = 100, a: CGFloat = 50, cr: CGFloat = size * 0.28   // 28% 비율(실제 squircle)
        XCTAssertEqual(RingFillGeometry.outlineRadius(shape: .squircle, angle: rad(0),  size: size, cornerRadius: cr), a, accuracy: radAccuracy)
        XCTAssertEqual(RingFillGeometry.outlineRadius(shape: .squircle, angle: rad(90), size: size, cornerRadius: cr), a, accuracy: radAccuracy)
        let corner = RingFillGeometry.outlineRadius(shape: .squircle, angle: rad(45), size: size, cornerRadius: cr)
        XCTAssertGreaterThan(corner, a)                              // 모서리가 변보다 멀다
        XCTAssertLessThan(corner, a * CGFloat(2.0.squareRoot()))     // 둥글어 날카로운 코너보다 안쪽
        // 폐형식 값 대조: b=a−cr, 45°에서 t = b√2 + cr.
        let b = a - cr
        XCTAssertEqual(corner, b * CGFloat(2.0.squareRoot()) + cr, accuracy: radAccuracy)
    }

    func test_outlineRadius_squircleDegeneratesToSquareAndCircle() {
        // cornerRadius=0 → 날카로운 사각형: 45°에서 코너 = a√2. cornerRadius=a → 원: 모든 각도 = a.
        let size: CGFloat = 100, a: CGFloat = 50
        XCTAssertEqual(RingFillGeometry.outlineRadius(shape: .squircle, angle: rad(45), size: size, cornerRadius: 0),
                       a * CGFloat(2.0.squareRoot()), accuracy: radAccuracy)
        for deg in [0.0, 33.0, 45.0, 61.0, 90.0] {
            XCTAssertEqual(RingFillGeometry.outlineRadius(shape: .squircle, angle: rad(deg), size: size, cornerRadius: a),
                           a, accuracy: radAccuracy, "cornerRadius=a면 원과 동일(\(deg)°)")
        }
    }

    func test_outlineRadius_symmetryAcrossAxes() {
        // 네 모양 모두 x축·y축 대칭: r(θ)=r(−θ)=r(π−θ).
        let size: CGFloat = 80
        let cr = size * 0.28
        for shape in CursorSettings.RingShape.allCases {
            for deg in [7.0, 22.0, 38.0, 51.0, 74.0] {
                let base = RingFillGeometry.outlineRadius(shape: shape, angle: rad(deg), size: size, cornerRadius: cr)
                let mirroredX = RingFillGeometry.outlineRadius(shape: shape, angle: rad(-deg), size: size, cornerRadius: cr)
                let mirroredY = RingFillGeometry.outlineRadius(shape: shape, angle: rad(180 - deg), size: size, cornerRadius: cr)
                XCTAssertEqual(base, mirroredX, accuracy: radAccuracy, "\(shape) x축 대칭 \(deg)°")
                XCTAssertEqual(base, mirroredY, accuracy: radAccuracy, "\(shape) y축 대칭 \(deg)°")
            }
        }
    }

    func test_outlineRadius_polygonRadiusWithinApothemAndCircumradius() {
        // 다각형 반경은 apothem(최소) ~ circumradius(최대) 범위 안. 눈금이 링을 벗어나거나 파묻히지 않게 하는 경계.
        let size: CGFloat = 120, a: CGFloat = 60
        for shape: CursorSettings.RingShape in [.rhombus, .hexagon] {
            let minR: CGFloat = shape == .rhombus ? a / CGFloat(2.0.squareRoot()) : a * CGFloat(cos(Double.pi / 6))
            for deg in stride(from: 0.0, to: 360.0, by: 9.0) {
                let r = RingFillGeometry.outlineRadius(shape: shape, angle: rad(deg), size: size, cornerRadius: 0)
                XCTAssertGreaterThanOrEqual(r, minR - 1e-6, "\(shape) \(deg)° ≥ apothem")
                XCTAssertLessThanOrEqual(r, a + 1e-6, "\(shape) \(deg)° ≤ circumradius")
            }
        }
    }

    // MARK: - dashPattern — 테두리 스타일별 dash 배열 (토큰과 단일 출처, 15회차: 채움→테두리 축 이동)

    func test_dashPattern_emptyForSolid() {
        // 실선 테두리는 dash가 없다. (dashed/dotted만 dash 배열을 낸다.)
        XCTAssertTrue(RingFillGeometry.dashPattern(for: .solid, lineWidth: 3).isEmpty,
                      "실선은 dash가 없어야 한다")
    }

    func test_dashPattern_dashedMatchesTokens() {
        let lw: CGFloat = 3
        let dash = RingFillGeometry.dashPattern(for: .dashed, lineWidth: lw)
        XCTAssertEqual(dash, [lw * Tokens.RingFill.dashOnFactor, lw * Tokens.RingFill.dashOffFactor])
    }

    func test_dashPattern_dottedMatchesTokens() {
        let lw: CGFloat = 4
        let dash = RingFillGeometry.dashPattern(for: .dotted, lineWidth: lw)
        XCTAssertEqual(dash, [Tokens.RingFill.dotOnLength, lw * Tokens.RingFill.dotGapFactor])
    }

    func test_dashPattern_clampsNegativeLineWidth() {
        // 방어적 clamp — 음수 두께가 들어와도 음수 dash를 내지 않는다.
        let dash = RingFillGeometry.dashPattern(for: .dashed, lineWidth: -3)
        XCTAssertEqual(dash, [0, 0])
    }

    // MARK: - tickCount — 둘레 비례 눈금 개수(간격 일정 유지, 15회차)

    func test_tickCount_matchesLegacyDensityAtMediumRing() {
        // medium 링(size 54 → outerRadius 27)에서 spacing 2.8이면 기존 고정 60개와 사실상 동일 밀도.
        // round(2π·27 / 2.8) = round(60.588…) = 61 ≈ 60.
        let n = RingFillGeometry.tickCount(forOuterRadius: 27, spacing: 2.8, minCount: 24, maxCount: 120)
        XCTAssertEqual(n, 61)
    }

    func test_tickCount_keepsSpacingConstantAcrossSizes() {
        // 간격 일정 유지의 핵심: 반지름이 2배면 눈금도 (clamp 밖에서) 약 2배 → 실제 호 간격이 일정.
        let spacing: CGFloat = 2.8
        let small = RingFillGeometry.tickCount(forOuterRadius: 20, spacing: spacing, minCount: 1, maxCount: 100000)
        let big = RingFillGeometry.tickCount(forOuterRadius: 40, spacing: spacing, minCount: 1, maxCount: 100000)
        XCTAssertEqual(small, Int((2 * Double.pi * 20 / 2.8).rounded()))   // 45
        XCTAssertEqual(big, Int((2 * Double.pi * 40 / 2.8).rounded()))     // 90
        XCTAssertEqual(big, 2 * small)                                     // 반지름 2배 → 개수 2배
        // 실제 호 간격(둘레/개수)이 두 크기에서 목표 spacing 근처로 일정.
        XCTAssertEqual(2 * Double.pi * 20 / Double(small), 2.8, accuracy: 0.05)
        XCTAssertEqual(2 * Double.pi * 40 / Double(big), 2.8, accuracy: 0.05)
    }

    func test_tickCount_clampsMinAndMax() {
        // 아주 작은 반지름 → 하한, 아주 큰 반지름 → 상한.
        XCTAssertEqual(RingFillGeometry.tickCount(forOuterRadius: 1, spacing: 2.8, minCount: 24, maxCount: 120), 24)
        XCTAssertEqual(RingFillGeometry.tickCount(forOuterRadius: 10000, spacing: 2.8, minCount: 24, maxCount: 120), 120)
    }

    func test_tickCount_realSizeRangeWithinClamp() {
        // 실제 링 크기(small 36 ~ xlarge 96)는 clamp에 걸리지 않고 둘레 비례로 개수가 는다.
        let sizes: [CGFloat] = [36, 54, 72, 96]
        let counts = sizes.map { RingFillGeometry.tickCount(forOuterRadius: $0 / 2, spacing: 2.8, minCount: 24, maxCount: 120) }
        XCTAssertEqual(counts, [40, 61, 81, 108])            // 과소(<24)·과다(>120) 없음
        for i in 1..<counts.count { XCTAssertGreaterThan(counts[i], counts[i - 1]) }   // 커질수록 증가
    }

    func test_tickCount_defensiveOnNonPositive() {
        XCTAssertEqual(RingFillGeometry.tickCount(forOuterRadius: 0, spacing: 2.8, minCount: 24, maxCount: 120), 24)
        XCTAssertEqual(RingFillGeometry.tickCount(forOuterRadius: 27, spacing: 0, minCount: 24, maxCount: 120), 24)
        XCTAssertEqual(RingFillGeometry.tickCount(forOuterRadius: -27, spacing: 2.8, minCount: 24, maxCount: 120), 24)
    }

    // MARK: - gradientBandDiameters/Opacity — 동심 도넛 밴드(전 모양 페이드, 15회차)

    func test_gradientBandDiameters_outerBandStartsAtOuterSize() {
        // 가장 바깥 밴드(index 0)의 바깥 지름 = outerSize.
        let d = RingFillGeometry.gradientBandDiameters(index: 0, layers: 12, outerSize: 54, innerSize: 54 * 0.76)
        XCTAssertEqual(d.outer, 54, accuracy: accuracy)
    }

    func test_gradientBandDiameters_innerBandEndsAtInnerSize() {
        // 가장 안쪽 밴드(index layers-1)의 안쪽 지름 = innerSize → 중심(innerSize/2 안쪽)은 투명.
        let d = RingFillGeometry.gradientBandDiameters(index: 11, layers: 12, outerSize: 54, innerSize: 54 * 0.76)
        XCTAssertEqual(d.inner, 54 * 0.76, accuracy: accuracy)
    }

    func test_gradientBandDiameters_contiguousNoGapNoOverlap() {
        // 인접 밴드가 정확히 이어진다(밴드 i 안쪽 = 밴드 i+1 바깥) → 겹침·틈 없음 → 알파 누적 없음.
        let layers = 8
        for i in 0..<(layers - 1) {
            let a = RingFillGeometry.gradientBandDiameters(index: i, layers: layers, outerSize: 54, innerSize: 41)
            let b = RingFillGeometry.gradientBandDiameters(index: i + 1, layers: layers, outerSize: 54, innerSize: 41)
            XCTAssertEqual(a.inner, b.outer, accuracy: accuracy, "밴드 \(i)↔\(i+1) 경계 일치")
            XCTAssertGreaterThan(a.outer, a.inner)   // 각 밴드는 바깥>안쪽
        }
    }

    func test_gradientBandDiameters_defensiveOutOfRange() {
        XCTAssertEqual(RingFillGeometry.gradientBandDiameters(index: 0, layers: 0, outerSize: 54, innerSize: 41).outer, 0)
        XCTAssertEqual(RingFillGeometry.gradientBandDiameters(index: 5, layers: 5, outerSize: 54, innerSize: 41).outer, 0)
        XCTAssertEqual(RingFillGeometry.gradientBandDiameters(index: -1, layers: 5, outerSize: 54, innerSize: 41).outer, 0)
    }

    func test_gradientBandOpacity_outerIsCenterInnerIsEdge() {
        // 바깥 밴드(index 0)=진함(center), 안쪽 밴드(index layers-1)=옅음(edge).
        XCTAssertEqual(RingFillGeometry.gradientBandOpacity(index: 0, layers: 12, centerOpacity: 1.0, edgeOpacity: 0.15), 1.0, accuracy: accuracy)
        XCTAssertEqual(RingFillGeometry.gradientBandOpacity(index: 11, layers: 12, centerOpacity: 1.0, edgeOpacity: 0.15), 0.15, accuracy: accuracy)
    }

    func test_gradientBandOpacity_monotonicDecreasingInward() {
        // 바깥→안쪽으로 알파가 단조 감소(진함→옅음).
        let layers = 12
        var prev = Double.infinity
        for i in 0..<layers {
            let o = RingFillGeometry.gradientBandOpacity(index: i, layers: layers, centerOpacity: 1.0, edgeOpacity: 0.15)
            XCTAssertLessThan(o, prev + accuracy)
            prev = o
        }
    }

    func test_gradientBandOpacity_singleLayerIsCenter() {
        // layers ≤ 1이면 보간 불가 → 진함 pole(center) 반환(방어).
        XCTAssertEqual(RingFillGeometry.gradientBandOpacity(index: 0, layers: 1, centerOpacity: 1.0, edgeOpacity: 0.15), 1.0, accuracy: accuracy)
    }

    // MARK: - glowInnerHoleDiameter — 글로우 링 한정 중심 구멍(15회차)

    func test_glowInnerHoleDiameter_noInnerRingUsesInnerSize() {
        // 안쪽 장식 링이 없으면 구멍 = innerSize(도넛 안쪽 끝). 도넛/gradient(innerSize/2 바깥)은 보존.
        XCTAssertEqual(RingFillGeometry.glowInnerHoleDiameter(innerSize: 41, hasInnerRing: false, innerStrokeWidth: 2.2), 41, accuracy: accuracy)
    }

    func test_glowInnerHoleDiameter_innerRingShrinksHoleToKeepIt() {
        // 안쪽 장식 링이 있으면 그 링을 온전히 남기도록 구멍을 안쪽 링 안쪽 끝(innerSize − stroke)까지만.
        XCTAssertEqual(RingFillGeometry.glowInnerHoleDiameter(innerSize: 41, hasInnerRing: true, innerStrokeWidth: 3.0), 38, accuracy: accuracy)
        // 구멍이 innerSize보다 작아야 안쪽 링이 잘리지 않는다.
        XCTAssertLessThan(RingFillGeometry.glowInnerHoleDiameter(innerSize: 41, hasInnerRing: true, innerStrokeWidth: 3.0), 41)
    }

    func test_glowInnerHoleDiameter_defensiveNonNegative() {
        XCTAssertEqual(RingFillGeometry.glowInnerHoleDiameter(innerSize: 2, hasInnerRing: true, innerStrokeWidth: 10), 0, accuracy: accuracy)
        XCTAssertEqual(RingFillGeometry.glowInnerHoleDiameter(innerSize: -5, hasInnerRing: false, innerStrokeWidth: 2), 0, accuracy: accuracy)
    }
}
