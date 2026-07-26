import XCTest
import SwiftUI

/// 커서 링 3D 틸트 검증 — 두 개의 서로 얽힌 버그를 못박는다.
///
///   버그 A (고스트 잔상): totalTilt==0에도 rotation3DEffect를 적용하면 CALayer가
///     3D(non-affine) 레이어로 승격돼 외곽 고속 이동 시 프레임버퍼에 잔상이 남는다.
///     → 방어: isTiltActive(0) == false. 0도면 3D 효과를 아예 안 건다.
///
///   버그 B (틸트 스냅, 버그 A 수정이 유발한 회귀): 조건부 적용은 뷰 아이덴티티를 바꿔서
///     SwiftUI가 보간을 포기한다. Animatable을 준수해야 애니메이션 중 매 프레임 보간된
///     degrees로 body가 재평가되어 스프링이 살아난다.
///     → 방어: Animatable 준수 + animatableData 왕복.
///
/// 두 방어는 함께여야 의미가 있다. 하나만 지우면 다른 하나가 조용히 되살아난다.
@MainActor
final class RingTiltTests: XCTestCase {

    // MARK: - isTiltActive — 고스트 잔상 방어 (버그 A)

    func test_isTiltActive_zero_doesNotApply3DLayer() {
        // 정지 상태(원근 왜곡 OFF, 클릭 안 함). 3D 레이어로 승격되면 잔상이 남는다.
        XCTAssertFalse(RingTilt.isTiltActive(0))
    }

    func test_isTiltActive_visibleAngle_applies3DLayer() {
        XCTAssertTrue(RingTilt.isTiltActive(Tokens.Tilt.pressSwing))
        XCTAssertTrue(RingTilt.isTiltActive(Tokens.Tilt.warp))
    }

    func test_isTiltActive_negativeVisibleAngle_appliesLayer() {
        // press 여닫이 복귀 스프링(spring.drag, dampingFraction 0.7)은 underdamped라 0 아래로 살짝 overshoot한다.
        // 눈에 보이는 크기의 음수 구간에는 3D 레이어가 유지돼야 튐 없이 이어진다.
        XCTAssertTrue(RingTilt.isTiltActive(-2.4))
    }

    // MARK: - epsilon 경계 — 누적성 잔상의 유력 용의자 차단

    func test_isTiltActive_residual_doesNotApply3DLayer() {
        // 핵심. 스프링이 정확히 0.0에 안착한다는 보장이 없다. 1e-9 같은 잔여값이 남았을 때
        // `!= 0` 정확 비교라면 3D 레이어가 **영구히** 승격된 채 남아 잔상이 되살아난다.
        // "새로 켜면 멀쩡하다가 어느 순간부터 잔상" — 누적성의 정체가 이것일 가능성이 크다.
        XCTAssertFalse(RingTilt.isTiltActive(1e-9))
        XCTAssertFalse(RingTilt.isTiltActive(-1e-9))
        XCTAssertFalse(RingTilt.isTiltActive(0.001), "육안 식별 불가한 각도로 3D 레이어를 켜둘 이유가 없다")
        XCTAssertFalse(RingTilt.isTiltActive(-0.001))
    }

    func test_isTiltActive_epsilonBoundary() {
        // 임계값 자체는 비활성 (> 비교라 경계 미포함).
        XCTAssertFalse(RingTilt.isTiltActive(Tokens.Tilt.activationEpsilon))
        XCTAssertFalse(RingTilt.isTiltActive(-Tokens.Tilt.activationEpsilon))
        // 임계값을 넘으면 활성.
        XCTAssertTrue(RingTilt.isTiltActive(Tokens.Tilt.activationEpsilon * 2))
        XCTAssertTrue(RingTilt.isTiltActive(-Tokens.Tilt.activationEpsilon * 2))
    }

    func test_activationEpsilon_isVisuallyImperceptible() {
        // epsilon이 커지면 실제 모션이 잘려나간다. 가시 틸트(pressSwing)의 1/100 미만으로 유지한다.
        XCTAssertLessThan(Tokens.Tilt.activationEpsilon, Tokens.Tilt.pressSwing / 100)
        XCTAssertGreaterThan(Tokens.Tilt.activationEpsilon, 0)
    }

    // MARK: - Animatable — 스냅 회귀 방어 (버그 B)

    func test_ringTilt_conformsToAnimatable() {
        // 이 줄은 Animatable 준수가 없으면 컴파일되지 않는다.
        // Animatable을 지우면 틸트 스프링이 툭 튀는 컷으로 회귀한다.
        let _: any Animatable = RingTilt(degrees: Tokens.Tilt.pressSwing, axis: (x: 1, y: 0, z: 0))
    }

    func test_animatableData_roundTrips() {
        var tilt = RingTilt(degrees: 0, axis: (x: 1, y: 0, z: 0))
        XCTAssertEqual(tilt.animatableData, 0)

        // SwiftUI가 프레임마다 보간값을 써넣는 경로.
        tilt.animatableData = 9.3
        XCTAssertEqual(tilt.animatableData, 9.3)
        XCTAssertEqual(tilt.degrees, 9.3, "animatableData 쓰기가 degrees에 반영돼야 body가 보간된 각도를 본다")
    }

    // MARK: - totalTilt — X축 원근 왜곡(warp)만 반영 (클릭 틸트는 2026-07-26 제거)

    func test_totalTilt_warpingOff_isZero() {
        // 기본 설정(원근 왜곡 OFF) = 0 → 3D 레이어 없음 → 잔상 없음.
        XCTAssertEqual(CursorRingView.totalTilt(isPerspectiveWarping: false), 0)
    }

    func test_totalTilt_warpingOn_isWarpAngle() {
        XCTAssertEqual(
            CursorRingView.totalTilt(isPerspectiveWarping: true),
            Tokens.Tilt.warp
        )
    }

    func test_totalTilt_warpingOn_isActive() {
        // 원근 왜곡 ON이면 warp(32°)라 항상 3D 레이어가 걸린다.
        XCTAssertTrue(RingTilt.isTiltActive(
            CursorRingView.totalTilt(isPerspectiveWarping: true)
        ))
    }
}
