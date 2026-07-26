import XCTest
import CoreGraphics

/// 돋보기 crop geometry 검증 — CIImage/CIContext 의존과 분리한 순수 함수.
///
/// 화면 가장자리 crop 버그의 회귀 방지가 목적이다:
///   1. cropRect는 커서 지점을 **정중앙**에 두고 항상 정사각형이어야 한다 (렌즈 중앙 = 커서).
///   2. 커서가 화면 가장자리에 있어도 cropRect의 **크기는 변하지 않는다** — 실제 crop이
///      캡처 이미지 밖으로 걸치는 것은 processFrame이 배경 합성으로 채운다(여기선 계산만 검증).
///   3. crop 폭이 유지되면 upscale은 항상 zoom과 같다 — 잘린 폭 기준 과대 배율 방지.
@MainActor
final class MagnifierCropTests: XCTestCase {

    private let accuracy: CGFloat = 1e-9

    // MARK: - cropRect

    func test_cropRect_centersOnCursorLocalPosition() {
        // 화면 원점 (0,0), scale 1, magnifierSize 200, zoom 2 → captureSizePx = 100.
        // 커서가 화면 중앙(400,300)이면 crop 중심이 (400,300)이어야 한다.
        let rect = MagnifierCrop.cropRect(
            globalPos: CGPoint(x: 400, y: 300),
            screenFrame: CGRect(x: 0, y: 0, width: 800, height: 600),
            scale: 1, magnifierSize: 200, zoom: 2
        )
        XCTAssertEqual(rect.width, 100, accuracy: accuracy)
        XCTAssertEqual(rect.height, 100, accuracy: accuracy)
        XCTAssertEqual(rect.midX, 400, accuracy: accuracy)
        XCTAssertEqual(rect.midY, 300, accuracy: accuracy)
    }

    func test_cropRect_subtractsScreenOrigin() {
        // 두 번째 모니터(원점 800,0)의 커서 (900,100) → local (100,100).
        let rect = MagnifierCrop.cropRect(
            globalPos: CGPoint(x: 900, y: 100),
            screenFrame: CGRect(x: 800, y: 0, width: 800, height: 600),
            scale: 1, magnifierSize: 200, zoom: 2
        )
        XCTAssertEqual(rect.midX, 100, accuracy: accuracy)  // 900 - 800
        XCTAssertEqual(rect.midY, 100, accuracy: accuracy)
    }

    func test_cropRect_appliesBackingScaleToBothPositionAndSize() {
        // Retina(scale 2): local 좌표·crop 크기 모두 픽셀 단위로 ×2.
        // magnifierSize 200 / zoom 2 × scale 2 = captureSizePx 200.
        let rect = MagnifierCrop.cropRect(
            globalPos: CGPoint(x: 50, y: 60),
            screenFrame: CGRect(x: 0, y: 0, width: 400, height: 300),
            scale: 2, magnifierSize: 200, zoom: 2
        )
        XCTAssertEqual(rect.width, 200, accuracy: accuracy)
        XCTAssertEqual(rect.midX, 100, accuracy: accuracy)  // 50 × 2
        XCTAssertEqual(rect.midY, 120, accuracy: accuracy)  // 60 × 2
    }

    func test_cropRect_atScreenEdgeKeepsFullSize() {
        // 버그의 핵심: 커서가 좌상단 모서리(0,0)여도 crop 크기는 그대로 유지돼야 한다.
        // 실제 crop이 이미지 밖(음수 좌표)으로 걸치는 것은 배경 합성이 채운다.
        let rect = MagnifierCrop.cropRect(
            globalPos: .zero,
            screenFrame: CGRect(x: 0, y: 0, width: 800, height: 600),
            scale: 1, magnifierSize: 200, zoom: 2
        )
        XCTAssertEqual(rect.width, 100, accuracy: accuracy)
        XCTAssertEqual(rect.height, 100, accuracy: accuracy)
        // 중심은 (0,0), 따라서 origin은 음수 — 이미지 밖으로 걸친다.
        XCTAssertEqual(rect.origin.x, -50, accuracy: accuracy)
        XCTAssertEqual(rect.origin.y, -50, accuracy: accuracy)
    }

    // MARK: - upscale

    func test_upscale_equalsZoomWhenCropFullSize() {
        // 여백 채움 후 croppedWidth == captureSizePx == (size/zoom)×scale.
        // targetPx == size×scale. → upscale == zoom.
        let scale: CGFloat = 2, size: CGFloat = 200, zoom: CGFloat = 3
        let captureSizePx = (size / zoom) * scale
        let targetPx = size * scale
        let up = MagnifierCrop.upscale(targetPx: targetPx, croppedWidth: captureSizePx)
        XCTAssertEqual(up, zoom, accuracy: accuracy)
    }

    func test_upscale_croppedEdgeWouldOverInflate() {
        // 회귀 문서화: crop이 절반으로 잘리면(croppedWidth 절반) 배율이 2배로 튄다.
        // 배경 합성으로 croppedWidth를 full size로 유지해야 이 과대 배율이 사라진다.
        let full = MagnifierCrop.upscale(targetPx: 400, croppedWidth: 100)
        let halved = MagnifierCrop.upscale(targetPx: 400, croppedWidth: 50)
        XCTAssertEqual(full, 4, accuracy: accuracy)
        XCTAssertEqual(halved, 8, accuracy: accuracy)  // 잘리면 과도하게 확대
    }

    func test_upscale_zeroWidthReturnsOne() {
        // 0 나눗셈 방어 — 빈 extent가 흘러들어도 크래시/inf 없이 1배.
        XCTAssertEqual(MagnifierCrop.upscale(targetPx: 400, croppedWidth: 0), 1, accuracy: accuracy)
    }
}
