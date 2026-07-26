import XCTest
import SwiftUI

/// #16 Velocity Stretch — 드래그 속도·강도 → 링 x/y 비대칭 배율 매핑 검증.
///
/// 핵심 계약 4가지:
///   1. **속도 0 = 원** — velocityRatio=0이면 강도·드래그 여부와 무관하게 (1.0, 1.0). 클릭·미세 이동
///      왜곡의 근본 해결(트랙패드 클릭으로 isDragging이 켜져도 속도 0이면 원).
///   2. **기본 강도·최대 속도 = 픽셀 동일** — 속도 비례화 이전 max stretch(x=1.5, y=0.7)와 일치(회귀 방지).
///   3. **토글 OFF = 항상 원** — enabled=false면 아무리 빨라도 (1.0, 1.0).
///   4. **단조성** — 속도가 오르면 x는 비감소, y는 비증가. 강도는 최대 편차를 스케일.
///
/// 렌더(scaleEffect) 자체는 GUI라 standalone 번들에서 띄울 수 없다 — 여기선 매핑 순수함수만 검증한다.
@MainActor
final class VelocityStretchTests: XCTestCase {

    private func stretch(dragging: Bool = true, enabled: Bool = true,
                         velocity: CGFloat, intensity: Double = Tokens.VelocityStretch.intensityDefault)
        -> (x: CGFloat, y: CGFloat) {
        CursorRingView.velocityStretch(isDragging: dragging, enabled: enabled,
                                       velocityRatio: velocity, intensity: intensity)
    }

    // MARK: - 속도 0 = 원 (클릭/미세 이동 왜곡 근본 해결)

    func test_zeroVelocity_isCircle_atDefaultIntensity() {
        let s = stretch(velocity: 0)
        XCTAssertEqual(s.x, 1.0, accuracy: 1e-12, "속도 0이면 x는 늘지 않아야 한다")
        XCTAssertEqual(s.y, 1.0, accuracy: 1e-12, "속도 0이면 y는 줄지 않아야 한다")
    }

    func test_zeroVelocity_isCircle_atMaxIntensity() {
        // 강도를 최대로 올려도 속도가 0이면 편차는 0 — "고정 클릭에도 원 유지"의 핵심 보장.
        let s = stretch(velocity: 0, intensity: Tokens.VelocityStretch.intensityMax)
        XCTAssertEqual(s.x, 1.0, accuracy: 1e-12)
        XCTAssertEqual(s.y, 1.0, accuracy: 1e-12)
    }

    // MARK: - 기본 강도·최대 속도 = 속도 비례화 이전 max와 픽셀 동일

    func test_maxVelocity_defaultIntensity_matchesLegacyMax() {
        let s = stretch(velocity: 1.0)
        XCTAssertEqual(s.x, 1.5, accuracy: 1e-12, "이전 max stretch x=1.5와 픽셀 동일해야 한다")
        XCTAssertEqual(s.y, 0.7, accuracy: 1e-12, "이전 max stretch y=0.7과 픽셀 동일해야 한다")
    }

    func test_intensityDefault_isOne() {
        // 기본값이 1.0이어야 위 픽셀 동일성이 성립한다.
        XCTAssertEqual(Tokens.VelocityStretch.intensityDefault, 1.0)
    }

    // MARK: - 토글/드래그 게이트

    func test_disabled_isAlwaysCircle_evenAtMaxVelocity() {
        let s = stretch(enabled: false, velocity: 1.0, intensity: Tokens.VelocityStretch.intensityMax)
        XCTAssertEqual(s.x, 1.0, accuracy: 1e-12)
        XCTAssertEqual(s.y, 1.0, accuracy: 1e-12)
    }

    func test_notDragging_isAlwaysCircle() {
        let s = stretch(dragging: false, velocity: 1.0)
        XCTAssertEqual(s.x, 1.0, accuracy: 1e-12)
        XCTAssertEqual(s.y, 1.0, accuracy: 1e-12)
    }

    // MARK: - 강도 스케일

    func test_intensityScalesDeviation() {
        // 강도 2배면 편차도 2배(velocityRatio 고정). max 속도·강도 2.0 → x=2.0, y=0.4.
        let s = stretch(velocity: 1.0, intensity: 2.0)
        XCTAssertEqual(Double(s.x), 1.0 + Double(Tokens.VelocityStretch.xDeviation) * 2.0, accuracy: 1e-12)
        XCTAssertEqual(Double(s.y), 1.0 - Double(Tokens.VelocityStretch.yDeviation) * 2.0, accuracy: 1e-12)
    }

    func test_zeroIntensity_isCircle_evenAtMaxVelocity() {
        // 강도 0이면 편차 없음 — 토글 OFF와 수학적으로 같은 결과(연속성).
        let s = stretch(velocity: 1.0, intensity: 0)
        XCTAssertEqual(s.x, 1.0, accuracy: 1e-12)
        XCTAssertEqual(s.y, 1.0, accuracy: 1e-12)
    }

    // MARK: - 단조성

    func test_monotonic_inVelocity() {
        // 속도가 오르면 x는 비감소, y는 비증가(느린 드래그일수록 원에 가깝다).
        var prevX = -1.0 as CGFloat
        var prevY = 2.0 as CGFloat
        for v in stride(from: 0.0, through: 1.0, by: 0.05).map({ CGFloat($0) }) {
            let s = stretch(velocity: v)
            XCTAssertGreaterThanOrEqual(s.x, prevX, "속도 \(v)에서 x 단조성이 깨졌다")
            XCTAssertLessThanOrEqual(s.y, prevY, "속도 \(v)에서 y 단조성이 깨졌다")
            prevX = s.x
            prevY = s.y
        }
    }

    // MARK: - 방어적 clamp

    func test_velocityRatioClampedAboveOne() {
        // 호출부가 이미 clamp하지만 순수함수 단독 계약으로도 1 초과는 1로 잘린다.
        let s = stretch(velocity: 5.0)
        XCTAssertEqual(s.x, 1.5, accuracy: 1e-12)
        XCTAssertEqual(s.y, 0.7, accuracy: 1e-12)
    }

    // MARK: - 토큰 범위 sanity

    func test_intensityRange_bracketsDefault() {
        // 슬라이더 기본값이 범위 안. 하한 0(편차 소멸), 상한은 기본보다 강하게 과장.
        XCTAssertEqual(Tokens.VelocityStretch.intensityMin, 0)
        XCTAssertLessThan(Tokens.VelocityStretch.intensityMin, Tokens.VelocityStretch.intensityDefault)
        XCTAssertGreaterThan(Tokens.VelocityStretch.intensityMax, Tokens.VelocityStretch.intensityDefault)
    }
}
