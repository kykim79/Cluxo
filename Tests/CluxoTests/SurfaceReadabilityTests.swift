import XCTest
import SwiftUI
import AppKit

/// Surface 토큰의 **가독성 계약** 검증.
///
/// 오버레이 패널은 임의의 바탕화면 위에 뜬다. 뒤에 문서·코드처럼 글씨가 있으면 반투명 배경을
/// 통과해 회색으로 비치고, 메뉴 라벨과 섞여 읽기 힘들어진다.
///
/// 검정 α로 덮으면 뒷배경의 명도 범위가 `[0, 1-α]`로 **압축**된다:
///
///   α=0.55 → 뒷글씨 [0, 0.45] — 중간 회색, 또렷이 읽힘 (라벨과 경쟁)  ❌
///   α=0.85 → 뒷글씨 [0, 0.15] — 거의 검정, 사실상 사라짐              ✓
///
/// 즉 불투명도는 스타일이 아니라 가독성 장치다. 누가 "좀 더 투명하게" 되돌리면 여기서 잡힌다.
@MainActor
final class SurfaceReadabilityTests: XCTestCase {

    /// 텍스트를 얹는 surface의 최소 불투명도. 이 아래로 내리려면 blur 백드롭이 필요하다.
    private let minOpacityForText: CGFloat = 0.78

    /// SwiftUI Color의 알파를 뽑는다. 토큰은 전부 `Color.black.opacity(_)`라 alpha만 보면 된다.
    private func alpha(of color: Color) -> CGFloat {
        NSColor(color).usingColorSpace(.deviceRGB)?.alphaComponent ?? -1
    }

    // MARK: - 텍스트가 얹히는 surface

    func test_subtle_isOpaqueEnoughForWedgeLabels() {
        // radial sub wedge — 라벨 텍스트가 얹히는 **최악 케이스**.
        XCTAssertGreaterThanOrEqual(
            alpha(of: Tokens.Surface.subtle), minOpacityForText,
            "sub wedge 라벨 뒤로 바탕화면 글씨가 비치면 읽을 수 없다"
        )
    }

    func test_veil_isOpaqueEnoughForCenterContext() {
        // 중앙 컨텍스트 capsule · dead zone ✕ — 텍스트가 얹힌다.
        XCTAssertGreaterThanOrEqual(alpha(of: Tokens.Surface.veil), minOpacityForText)
    }

    func test_panel_isOpaqueEnoughForNotifications() {
        // 키스트로크 알림 · dwell 설명 캡슐 — 텍스트가 얹힌다.
        XCTAssertGreaterThanOrEqual(alpha(of: Tokens.Surface.panel), minOpacityForText)
    }

    // MARK: - 명도 압축 (계약의 근거)

    func test_backdropTextIsCrushed_atCurrentOpacities() {
        // 흰 종이(1.0) 위 검은 글씨(0.0)가 배경을 통과해 남기는 명도 범위 = [0, 1-α].
        // 0.25를 넘으면 회색 글씨가 또렷하게 비쳐 라벨과 경쟁한다.
        let maxBleedThrough: CGFloat = 0.25
        for (name, color) in [("subtle", Tokens.Surface.subtle),
                              ("veil", Tokens.Surface.veil),
                              ("panel", Tokens.Surface.panel)] {
            let bleed = 1 - alpha(of: color)
            XCTAssertLessThanOrEqual(
                bleed, maxBleedThrough,
                "\(name): 뒷배경 글씨가 [0, \(bleed)] 범위로 비친다 — 라벨 가독성을 해친다"
            )
        }
    }

    // MARK: - 레이어 위계 (기존 설계 유지)

    func test_subWedge_isDarkerThanMainWedge() {
        // sub는 메인 위에 겹쳐 뜨므로 한 단계 더 진해야 레이어 위계가 읽힌다.
        XCTAssertGreaterThan(alpha(of: Tokens.Surface.subtle), alpha(of: Tokens.Surface.mainIdle))
    }

    func test_allSurfaces_areTranslucent_notOpaque() {
        // 완전 불투명하면 오버레이가 아니라 창이 된다 — 바탕이 전혀 안 보이면 맥락을 잃는다.
        for color in [Tokens.Surface.dim, Tokens.Surface.panel, Tokens.Surface.veil,
                      Tokens.Surface.subtle, Tokens.Surface.mainIdle] {
            XCTAssertLessThan(alpha(of: color), 1.0, "오버레이 배경은 반투명을 유지해야 한다")
        }
    }
}
