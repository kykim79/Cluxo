import XCTest

/// 라디얼 메뉴 중 링이 **설정 그대로** 유지되는지 검증.
///
/// 라디얼은 링 설정(크기·색·투명도·모양)을 바꾸는 UI다. 그런데 항목을 읽거나 고르려면 커서를
/// 멈추게 되고, 그러면 idle이 발동해:
///   - `isCursorVisible = false`  → 링이 페이드 아웃
///   - `glowMultiplier = 1.7`     → 글로우가 세짐
///   - idle pulse                 → 물결 펄스까지 튐
///
/// **설정 변경 결과를 보려는 바로 그 순간에 링이 변한다.** 두 겹으로 막는다:
///   1. 메뉴가 떠 있는 동안 idle 스케줄 자체를 억제 (`AppDelegate.scheduleIdleAndGlow`)
///   2. 메뉴가 열리는 순간의 잔여 idle 상태를 청소 (여기서 검증하는 `restoreRingForRadialMenu`)
///
/// 2번이 없으면, 링이 이미 페이드된 상태에서 마우스를 안 움직이고 ⌃⌥,로 메뉴를 열었을 때
/// 링이 흐린 채로 남는다 — 1번은 "다시 발동하지 않게" 막을 뿐 이미 꺼진 걸 켜주진 않는다.
@MainActor
final class RadialRingStabilityTests: XCTestCase {

    func test_restore_wakesFadedRing() {
        // idle로 링이 이미 페이드 아웃된 상태에서 메뉴를 연 경우.
        let runtime = CursorRuntimeState()
        runtime.isCursorVisible = false

        runtime.restoreRingForRadialMenu()

        XCTAssertTrue(runtime.isCursorVisible, "설정을 바꿔도 링이 안 보이면 변경 효과를 확인할 수 없다")
    }

    func test_restore_resetsEnhancedGlow() {
        // idle 1.5초 후 glowMultiplier가 1.7로 올라간 상태.
        let runtime = CursorRuntimeState()
        runtime.glowMultiplier = 1.7

        runtime.restoreRingForRadialMenu()

        XCTAssertEqual(runtime.glowMultiplier, 1.0,
                       "과장된 글로우가 남으면 설정 그대로의 모습이 아니다")
    }

    func test_restore_isNoOp_whenRingAlreadyNormal() {
        // 이미 정상이면 아무것도 건드리지 않는다 (불필요한 objectWillChange 방지).
        let runtime = CursorRuntimeState()
        runtime.isCursorVisible = true
        runtime.glowMultiplier = 1.0

        runtime.restoreRingForRadialMenu()

        XCTAssertTrue(runtime.isCursorVisible)
        XCTAssertEqual(runtime.glowMultiplier, 1.0)
    }

    func test_restore_doesNotTouchOtherRingState() {
        // 링의 "설정 그대로"를 복원하는 것이지, 진행 중인 인터랙션을 리셋하는 게 아니다.
        let runtime = CursorRuntimeState()
        runtime.isCursorVisible = false
        runtime.glowMultiplier = 1.7
        runtime.ringClickScale = 0.75
        runtime.ringClickTiltX = 18
        runtime.isDragging = true

        runtime.restoreRingForRadialMenu()

        XCTAssertEqual(runtime.ringClickScale, 0.75, "클릭 펄스 진행 상태를 건드리면 안 된다")
        XCTAssertEqual(runtime.ringClickTiltX, 18, "진행 중 press 틸트를 건드리면 안 된다")
        XCTAssertTrue(runtime.isDragging)
    }

    func test_restore_isIdempotent() {
        let runtime = CursorRuntimeState()
        runtime.isCursorVisible = false
        runtime.glowMultiplier = 1.7

        runtime.restoreRingForRadialMenu()
        runtime.restoreRingForRadialMenu()

        XCTAssertTrue(runtime.isCursorVisible)
        XCTAssertEqual(runtime.glowMultiplier, 1.0)
    }
}
