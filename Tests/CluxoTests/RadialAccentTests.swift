import XCTest
import SwiftUI
import AppKit

/// 라디얼 메뉴 강조색의 **가독성 계약** 검증.
///
/// 이전엔 선택된 wedge 배경이 `ringColor`를 따라가는데 라벨은 항상 흰색이었다. 링을 노랑·흰색·
/// 시안으로 두면 밝은 바탕에 흰 글씨가 되어 읽을 수 없었다. 게다가 wedge는 `.fill()` 하나만
/// 그려서, "현재값"·"branch" 상태는 어두운 바탕 없이 반투명 tint만 바탕화면 위에 얹혔다 —
/// 흰 문서 위에선 옅어져 라벨이 또 묻혔다.
///
/// 두 가지를 함께 고쳤고, 이 테스트가 둘 다 못박는다:
///   1. 강조색을 **흰색 고정**으로 (ringColor를 따르지 않음)
///   2. 밝아지는 tint(current/selected)에는 **라벨을 검정으로 뒤집기**
@MainActor
final class RadialAccentTests: XCTestCase {

    private func alpha(of color: Color) -> CGFloat {
        NSColor(color).usingColorSpace(.deviceRGB)?.alphaComponent ?? -1
    }

    private func luminance(of color: Color) -> CGFloat {
        guard let c = NSColor(color).usingColorSpace(.deviceRGB) else { return -1 }
        return 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent
    }

    // MARK: - 강조색은 고정 (ringColor 무관)

    func test_accent_isFixedWhite_notRingColor() {
        // 크롬은 사용자 색을 따르지 않는다. 따라가면 밝은 링 색에서 라벨이 사라진다.
        XCTAssertEqual(Tokens.Radial.accent, Color.white)
    }

    // MARK: - tint 우선순위

    func test_subTint_priority_selectedBeatsCurrentBeatsBranch() {
        // 선택(hover)이 최우선 — 지금 손이 가 있는 곳이 가장 밝아야 한다.
        XCTAssertEqual(
            RadialMenuView.subTint(isSelected: true, isCurrent: true, isBranch: true),
            Tokens.Radial.Tint.selected
        )
        XCTAssertEqual(
            RadialMenuView.subTint(isSelected: false, isCurrent: true, isBranch: true),
            Tokens.Radial.Tint.current
        )
        XCTAssertEqual(
            RadialMenuView.subTint(isSelected: false, isCurrent: false, isBranch: true),
            Tokens.Radial.Tint.branch
        )
    }

    func test_subTint_leaf_hasNoTint() {
        // 평범한 leaf는 어두운 바탕 그대로 — 흰 라벨.
        XCTAssertEqual(RadialMenuView.subTint(isSelected: false, isCurrent: false, isBranch: false), 0)
    }

    func test_tintOrder_brightensTowardSelection() {
        XCTAssertLessThan(Tokens.Radial.Tint.branch, Tokens.Radial.Tint.current)
        XCTAssertLessThan(Tokens.Radial.Tint.current, Tokens.Radial.Tint.selected)
    }

    // MARK: - 라벨 뒤집기 (이 변경의 핵심)

    func test_labelColor_darkTint_staysWhite() {
        // leaf·branch는 어두운 채로 남으므로 흰 라벨이 맞다.
        XCTAssertEqual(RadialMenuView.labelColor(tint: 0), .white)
        XCTAssertEqual(RadialMenuView.labelColor(tint: Tokens.Radial.Tint.branch), .white)
    }

    func test_labelColor_brightTint_flipsToDark() {
        // 핵심. 밝아진 wedge에 흰 라벨을 두면 안 보인다 — 이게 원래 버그였다.
        XCTAssertEqual(RadialMenuView.labelColor(tint: Tokens.Radial.Tint.current),
                       Tokens.Radial.labelOnLight)
        XCTAssertEqual(RadialMenuView.labelColor(tint: Tokens.Radial.Tint.selected),
                       Tokens.Radial.labelOnLight)
    }

    func test_labelOnLight_isActuallyDark() {
        XCTAssertLessThan(luminance(of: Tokens.Radial.labelOnLight), 0.3,
                          "밝은 wedge 위 라벨은 실제로 어두워야 대비가 산다")
        XCTAssertGreaterThan(alpha(of: Tokens.Radial.labelOnLight), 0.8,
                             "너무 투명하면 밝은 바탕에 묻힌다")
    }

    // MARK: - 모든 상태가 대비를 확보하는가 (전수)

    func test_everyWedgeState_hasReadableLabel() {
        // 어두운 바탕(Surface.subtle) 위에 흰색 tint를 얹은 최종 명도를 근사하고,
        // 그 위에 얹힐 라벨과의 명도 차가 충분한지 본다.
        //
        //   최종 명도 ≈ tint (흰색 α) + (1-tint) * 바탕명도
        //   바탕은 black 0.85라 최악(흰 바탕화면)에도 0.15 근처.
        let backdrop: Double = 0.15
        let states: [(name: String, tint: Double)] = [
            ("leaf",     RadialMenuView.subTint(isSelected: false, isCurrent: false, isBranch: false)),
            ("branch",   RadialMenuView.subTint(isSelected: false, isCurrent: false, isBranch: true)),
            ("current",  RadialMenuView.subTint(isSelected: false, isCurrent: true,  isBranch: false)),
            ("selected", RadialMenuView.subTint(isSelected: true,  isCurrent: false, isBranch: false)),
        ]
        for (name, tint) in states {
            let wedge = tint + (1 - tint) * backdrop
            let label = Double(luminance(of: RadialMenuView.labelColor(tint: tint)))
            XCTAssertGreaterThan(
                abs(wedge - label), 0.4,
                "\(name): wedge 명도 \(wedge) vs 라벨 명도 \(label) — 대비가 부족해 라벨이 묻힌다"
            )
        }
    }
}
