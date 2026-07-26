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

    // MARK: - isCropVisible (멀티모니터 전환 검은 돋보기 회귀)
    //
    // 모니터 간 이동 순간 cropRect(새 디스플레이 기준)가 캡처 중인 소스 이미지(이전 디스플레이)와
    // 어긋나면 검정 배경만 남은 프레임이 publish돼 깜빡인다. 소스와 전혀 안 겹치면 false로 걸러
    // 이전 프레임을 유지해야 한다. 정상 화면 가장자리(일부라도 겹침)는 true로 통과시켜 이번에 추가한
    // 검정 여백 채움을 유지 — 이 둘을 구분하는 게 핵심.

    // 대부분의 테스트에서 소스 이미지로 쓰는 캡처 프레임 (2048×1152 디스플레이의 픽셀 extent).
    private let source = CGRect(x: 0, y: 0, width: 2048, height: 1152)

    func test_isCropVisible_fullyInsideIsVisible() {
        // 화면 중앙의 정상 crop — 완전히 소스 안. true.
        let crop = CGRect(x: 900, y: 500, width: 200, height: 200)
        XCTAssertTrue(MagnifierCrop.isCropVisible(cropRect: crop, sourceExtent: source))
    }

    func test_isCropVisible_partialEdgeOverlapIsVisible() {
        // 정상 화면 가장자리(좌상단 모서리) — crop origin이 음수라 소스 밖으로 걸치지만
        // 일부(50×50)가 겹친다. 여백 채움 대상이므로 통과(true).
        let crop = CGRect(x: -50, y: -50, width: 100, height: 100)
        let visible = crop.intersection(source)
        XCTAssertEqual(visible, CGRect(x: 0, y: 0, width: 50, height: 50))
        XCTAssertTrue(MagnifierCrop.isCropVisible(cropRect: crop, sourceExtent: source))
    }

    func test_isCropVisible_completelyOutsideIsHidden() {
        // 전환 glitch — cropRect가 소스 우측 완전 바깥. 교집합이 비어 false → publish 스킵.
        let crop = CGRect(x: 3000, y: 500, width: 200, height: 200)
        XCTAssertFalse(MagnifierCrop.isCropVisible(cropRect: crop, sourceExtent: source))
    }

    func test_isCropVisible_negativeSideCompletelyOutsideIsHidden() {
        // 반대 방향 전환 glitch — 소스 좌측 완전 바깥(음수 영역). false.
        let crop = CGRect(x: -400, y: 500, width: 200, height: 200)
        XCTAssertFalse(MagnifierCrop.isCropVisible(cropRect: crop, sourceExtent: source))
    }

    func test_isCropVisible_realWorldTransitionScenario() {
        // 실제 회귀 시나리오: 2048×1152 캡처 중 커서가 1920×1080 디스플레이(글로벌 원점 2048,0)로
        // 이동. cropRect는 새 디스플레이 local(캡처 프레임 기준 x≈2048~)이 되어 소스와 안 겹침 → false.
        let crop = MagnifierCrop.cropRect(
            globalPos: CGPoint(x: 2048 + 400, y: 300),   // 새 디스플레이의 커서
            screenFrame: CGRect(x: 0, y: 0, width: 2048, height: 1152),  // 아직 이전 디스플레이 프레임
            scale: 1, magnifierSize: 200, zoom: 2
        )
        // crop 중심이 x≈2448 → 소스(0~2048) 완전 바깥.
        XCTAssertFalse(MagnifierCrop.isCropVisible(cropRect: crop, sourceExtent: source))
    }

    func test_isCropVisible_touchingEdgeIsHidden() {
        // 경계 접점만(폭 0의 교집합) — 1px 미만이라 볼 것이 없으므로 false.
        let crop = CGRect(x: -200, y: 500, width: 200, height: 200)  // 우변이 x=0에 딱 닿음
        XCTAssertFalse(MagnifierCrop.isCropVisible(cropRect: crop, sourceExtent: source))
    }

    func test_isCropVisible_subPixelOverlapIsHidden() {
        // 0.5px만 겹침 — 1px 미만은 사실상 볼 것이 없어 false(검정 여백 방어 임계).
        let crop = CGRect(x: -199.5, y: 500, width: 200, height: 200)  // 우변 x=0.5
        XCTAssertFalse(MagnifierCrop.isCropVisible(cropRect: crop, sourceExtent: source))
    }

    func test_isCropVisible_exactlyOnePixelOverlapIsVisible() {
        // 정확히 1px 겹침 — 경계 포함(>=1)이라 통과(true).
        let crop = CGRect(x: -199, y: 500, width: 200, height: 200)  // 우변 x=1
        XCTAssertTrue(MagnifierCrop.isCropVisible(cropRect: crop, sourceExtent: source))
    }
}
