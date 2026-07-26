import XCTest
import SwiftUI

/// 커서 링 glow 강도(baseline) → 겹 불투명도 매핑 검증.
///
/// 핵심 계약 3가지:
///   1. **기본값 픽셀 동일** — 강도 기본값(1.0)이면 강도 도입 이전 식
///      `min(1, 계수 × 링불투명도 × glowMultiplier)`과 정확히 같아야 한다(회귀 방지).
///   2. **baseline × glowMultiplier 구조 유지** — idle 시 강해지는 동적 배율은 강도와 곱해져 살아 있다.
///   3. **강도에 단조 비감소** + clamp — 강해질수록 옅어지지 않고, 1을 넘지 않는다.
///
/// 렌더(shadow 3겹) 자체는 GUI라 standalone 번들에서 띄울 수 없다 — 여기선 매핑 순수함수만 검증한다.
@MainActor
final class GlowIntensityTests: XCTestCase {

    /// 강도 도입 이전에 shadow 모디파이어에 박혀 있던 리터럴 식. 기본값 동일성의 기준선.
    private func legacyOpacity(coefficient: Double, ringOpacity: Double, glowMultiplier: Double) -> Double {
        min(1, coefficient * ringOpacity * glowMultiplier)
    }

    private let coefficients = [Tokens.Glow.opacityInner, Tokens.Glow.opacityMid, Tokens.Glow.opacityOuter]

    // MARK: - 기본값 = 현행과 픽셀 동일

    func test_defaultIntensity_matchesLegacyFormula() {
        // 강도 기본값(1.0)이면 강도가 곱해져도 계수에 1.0을 곱한 것이라 결과가 바뀌면 안 된다.
        // 링불투명도·glowMultiplier(idle 1.0 / idle boost 1.7 / 드래그 speed boost 2.5)의 대표값 전수 비교.
        for coeff in coefficients {
            for ringOpacity in [1.0, 0.8, 0.4, 0.2] {
                for glowM in [1.0, 1.7, 2.5] {
                    let mapped = CursorRingView.glowLayerOpacity(
                        coefficient: coeff, ringOpacity: ringOpacity,
                        glowMultiplier: glowM, intensity: Tokens.Glow.intensityDefault)
                    let legacy = legacyOpacity(coefficient: coeff, ringOpacity: ringOpacity, glowMultiplier: glowM)
                    XCTAssertEqual(mapped, legacy, accuracy: 1e-12,
                                   "강도 기본값(1.0)에서 계수 \(coeff)·불투명도 \(ringOpacity)·배율 \(glowM)이 현행과 달라졌다")
                }
            }
        }
    }

    func test_intensityDefault_isOne() {
        // 기본값이 1.0이 아니면 계수와의 곱이 현행과 어긋난다 — 픽셀 동일성의 전제.
        XCTAssertEqual(Tokens.Glow.intensityDefault, 1.0)
    }

    // MARK: - baseline × glowMultiplier 구조 (idle 배율 유지)

    func test_glowMultiplier_stillScales() {
        // 같은 강도에서 glowMultiplier가 커지면(idle) 불투명도도 (clamp 전까지) 비례해 커져야 한다.
        // outer 겹(계수 0.2)은 강한 배율에서도 clamp에 닿지 않아 배율 반영을 그대로 관찰할 수 있다.
        let weak = CursorRingView.glowLayerOpacity(
            coefficient: Tokens.Glow.opacityOuter, ringOpacity: 1.0, glowMultiplier: 1.0, intensity: 1.0)
        let strong = CursorRingView.glowLayerOpacity(
            coefficient: Tokens.Glow.opacityOuter, ringOpacity: 1.0, glowMultiplier: 1.7, intensity: 1.0)
        XCTAssertEqual(weak, 0.2, accuracy: 1e-12)
        XCTAssertEqual(strong, 0.34, accuracy: 1e-12, "idle 동적 배율(1.7)이 강도와 무관하게 살아 있어야 한다")
    }

    func test_intensity_multipliesBaselineNotMultiplier() {
        // 강도는 baseline(계수)에 곱해진다 — 강도 2배면 배율 고정에서 (clamp 전까지) 불투명도도 2배.
        let base = CursorRingView.glowLayerOpacity(
            coefficient: Tokens.Glow.opacityOuter, ringOpacity: 1.0, glowMultiplier: 1.0, intensity: 1.0)
        let doubled = CursorRingView.glowLayerOpacity(
            coefficient: Tokens.Glow.opacityOuter, ringOpacity: 1.0, glowMultiplier: 1.0, intensity: 2.0)
        XCTAssertEqual(doubled, min(1, base * 2), accuracy: 1e-12)
    }

    // MARK: - 단조성 + clamp

    func test_monotonicNonDecreasing_inIntensity() {
        // 강도를 올릴수록 어떤 겹도 옅어지면 안 된다(clamp가 단조성을 깨지 않는지 포함).
        let samples = stride(from: 0.0, through: 2.0, by: 0.1).map { $0 }
        for coeff in coefficients {
            for glowM in [1.0, 1.7] {
                var prev = -1.0
                for intensity in samples {
                    let v = CursorRingView.glowLayerOpacity(
                        coefficient: coeff, ringOpacity: 1.0, glowMultiplier: glowM, intensity: intensity)
                    XCTAssertGreaterThanOrEqual(v, prev, "계수 \(coeff)·배율 \(glowM)에서 강도 \(intensity)가 단조성을 깼다")
                    prev = v
                }
            }
        }
    }

    func test_clampsAtOne() {
        // inner 겹(계수 0.9)은 강도 상한(2.0)·강한 배율에서 1을 넘어야 정상이며, 1로 잘려야 한다.
        let v = CursorRingView.glowLayerOpacity(
            coefficient: Tokens.Glow.opacityInner, ringOpacity: 1.0,
            glowMultiplier: 1.7, intensity: Tokens.Glow.intensityMax)
        XCTAssertEqual(v, 1.0, "0.9 × 2.0 × 1.0 × 1.7 = 3.06 → 1.0으로 clamp")
    }

    func test_zeroIntensity_producesNoGlow() {
        // 방어적 하한 밖(0). 강도 0이면 어떤 겹도 빛나지 않는다(off는 isGlowEnabled가 담당하지만 수학적 연속성 확인).
        for coeff in coefficients {
            let v = CursorRingView.glowLayerOpacity(
                coefficient: coeff, ringOpacity: 1.0, glowMultiplier: 1.7, intensity: 0)
            XCTAssertEqual(v, 0, accuracy: 1e-12)
        }
    }

    // MARK: - 토큰 범위 sanity

    func test_intensityRange_bracketsDefault() {
        // 슬라이더 기본값이 범위 안에 있고, 하한은 0 초과(완전 소멸은 토글이 담당), 상한은 기본보다 강함.
        XCTAssertGreaterThan(Tokens.Glow.intensityMin, 0)
        XCTAssertLessThan(Tokens.Glow.intensityMin, Tokens.Glow.intensityDefault)
        XCTAssertGreaterThan(Tokens.Glow.intensityMax, Tokens.Glow.intensityDefault)
    }
}
