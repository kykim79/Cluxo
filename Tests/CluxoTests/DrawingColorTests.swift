import XCTest
import SwiftUI

/// 그리기 펜 색이 커서 링 색과 **독립**임을 못박는다.
///
/// v1.3.0 이전엔 그리기 툴바에서 색을 고르면 `settings.ringColor`를 직접 바꿨다
/// (DESIGN.md "모든 강조 색은 ringColor follow" 정책). 그런데 그리기는 annotation 도구라
/// 발표 중 색을 자주 바꾸고, 그때마다 커서 링까지 따라 바뀌면 링이 **시각 앵커** 역할을 못 한다.
///
/// 이 테스트가 깨지면 그 회귀다 — 발표 중 형광펜을 노랑으로 바꿨더니 커서 링까지 노래지는 상황.
@MainActor
final class DrawingColorTests: XCTestCase {

    private func makeSettings() -> CursorSettings {
        // @Persisted는 UserDefaults를 읽는다. 테스트 간 오염을 막으려고 알려진 상태로 리셋한다.
        let d = UserDefaults.standard
        d.removeObject(forKey: "ringColor")
        d.removeObject(forKey: "drawingColor")
        return CursorSettings()
    }

    // MARK: - 독립성 (이 변경의 핵심 계약)

    func test_changingDrawingColor_doesNotTouchRingColor() {
        let s = makeSettings()
        s.ringColor = .cyan

        s.drawingColor = .red

        XCTAssertEqual(s.ringColor, .cyan, "그리기 색을 바꿔도 커서 링 색은 그대로여야 한다")
        XCTAssertEqual(s.drawingColor, .red)
    }

    func test_changingRingColor_doesNotTouchDrawingColor() {
        let s = makeSettings()
        s.drawingColor = .red

        s.ringColor = .green

        XCTAssertEqual(s.drawingColor, .red, "링 색을 바꿔도 펜 색은 그대로여야 한다")
        XCTAssertEqual(s.ringColor, .green)
    }

    func test_bothCanDifferSimultaneously() {
        // 발표 시나리오 — 링은 시안(고정 앵커), 펜은 빨강(강조 표시).
        let s = makeSettings()
        s.ringColor = .cyan
        s.drawingColor = .red

        XCTAssertNotEqual(s.effectiveRingColor, s.effectiveDrawingColor)
    }

    // MARK: - effectiveDrawingColor 해석

    func test_effectiveDrawingColor_usesPaletteColor() {
        let s = makeSettings()
        s.drawingColor = .purple
        XCTAssertEqual(s.effectiveDrawingColor, CursorSettings.RingColor.purple.color)
    }

    func test_effectiveDrawingColor_customFallsBackToCustomColor() {
        // .custom은 그리기 팔레트에 노출되지 않지만 방어적으로 처리한다.
        let s = makeSettings()
        s.customRingColor = .orange
        s.drawingColor = .custom
        XCTAssertEqual(s.effectiveDrawingColor, s.customRingColor)
    }

    // MARK: - 기본값

    func test_defaults_matchSoFirstRunLooksUnchanged() {
        // 그리기 색 기본값을 링 기본값과 같게 둬서 기존 사용자의 첫 인상이 바뀌지 않는다.
        let s = makeSettings()
        XCTAssertEqual(s.drawingColor, .cyan)
        XCTAssertEqual(s.ringColor, .cyan)
    }

    // MARK: - 팔레트 공유

    func test_drawingPalette_reusesRingColorCases() {
        // RingColor enum을 팔레트로 재사용할 뿐 — 링 색을 바꾸는 게 아니다.
        // 툴바는 .custom을 제외한 전 색을 dot으로 노출한다.
        let palette = CursorSettings.RingColor.allCases.filter { $0 != .custom }
        XCTAssertFalse(palette.isEmpty)
        XCTAssertFalse(palette.contains(.custom))
    }
}
