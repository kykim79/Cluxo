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
