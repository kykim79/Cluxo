import XCTest
import SwiftUI

/// 트레일 경로 기하 검증 — Catmull-Rom 스플라인과 좌표 변환.
///
/// 핵심 성질 두 가지를 못박는다:
///   1. **보간(interpolating)** — 곡선이 샘플 점을 지나간다. 커서가 실제로 지나간 자리를
///      왜곡하면 안 된다 (Bezier 같은 근사 스플라인과의 결정적 차이).
///   2. **직선 보존** — 일직선 샘플은 직선으로 남는다. 곡선화가 없는 곳에 곡선을 만들지 않는다.
@MainActor
final class TrailGeometryTests: XCTestCase {

    private let accuracy: CGFloat = 1e-9

    // MARK: - canvasPositions — Cocoa(bottom-left) → Canvas(top-left) 변환

    func test_canvasPositions_flipsYAndOffsetsToScreenOrigin() {
        // 화면 원점 (100, 200), 크기 800×600 → maxY = 800.
        let screen = CGRect(x: 100, y: 200, width: 800, height: 600)
        let result = TrailGeometry.canvasPositions([CGPoint(x: 150, y: 250)], screenFrame: screen)

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].x, 50, accuracy: accuracy)   // 150 - minX(100)
        XCTAssertEqual(result[0].y, 550, accuracy: accuracy)  // maxY(800) - 250
    }

    func test_canvasPositions_dropsPointsOutsideThisScreen() {
        // 멀티 모니터 — 다른 화면의 샘플이 이 오버레이에 중복 렌더링되면 안 된다.
        let screen = CGRect(x: 0, y: 0, width: 800, height: 600)
        let result = TrailGeometry.canvasPositions(
            [CGPoint(x: 400, y: 300), CGPoint(x: 1500, y: 300)], screenFrame: screen
        )
        XCTAssertEqual(result.count, 1, "화면 밖 샘플은 버려야 한다")
    }

    func test_canvasPositions_empty_returnsEmpty() {
        let screen = CGRect(x: 0, y: 0, width: 800, height: 600)
        XCTAssertTrue(TrailGeometry.canvasPositions([], screenFrame: screen).isEmpty)
    }

    // MARK: - controlPoints — 직선 보존

    func test_controlPoints_collinearPoints_stayOnTheLine() {
        // 일직선 등간격 샘플. 곡선이 튀어나오면 있지도 않은 흔들림을 만든 것이다.
        let pts = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0),
                   CGPoint(x: 20, y: 0), CGPoint(x: 30, y: 0)]
        let (cp1, cp2) = TrailGeometry.controlPoints(pts, at: 1)  // 가운데 구간 (이웃 양쪽 존재)

        XCTAssertEqual(cp1.y, 0, accuracy: accuracy, "직선 위 샘플의 제어점이 선을 벗어나면 안 된다")
        XCTAssertEqual(cp2.y, 0, accuracy: accuracy)
        // cp1 = P1 + (P2-P0)/6 = (10,0) + (20-0)/6 = (13.33, 0)
        XCTAssertEqual(cp1.x, 10 + 20.0 / 6, accuracy: accuracy)
        // cp2 = P2 - (P3-P1)/6 = (20,0) - (30-10)/6 = (16.67, 0)
        XCTAssertEqual(cp2.x, 20 - 20.0 / 6, accuracy: accuracy)
    }

    func test_controlPoints_twoPointsOnly_isStraightLine() {
        // 샘플 2개 = 이웃이 없다. 양끝 clamp(P0=P1, P3=P2)라 제어점이 구간 위에 놓인다.
        let pts = [CGPoint(x: 0, y: 0), CGPoint(x: 60, y: 0)]
        let (cp1, cp2) = TrailGeometry.controlPoints(pts, at: 0)

        XCTAssertEqual(cp1.x, 10, accuracy: accuracy)  // 0 + (60-0)/6
        XCTAssertEqual(cp1.y, 0, accuracy: accuracy)
        XCTAssertEqual(cp2.x, 50, accuracy: accuracy)  // 60 - (60-0)/6
        XCTAssertEqual(cp2.y, 0, accuracy: accuracy)
    }

    // MARK: - controlPoints — 곡선 생성 (이웃이 접선을 결정)

    func test_controlPoints_bend_tangentFollowsNeighbours() {
        // ㄱ자로 꺾인 샘플. 가운데 구간의 접선은 이웃 P0/P3가 결정하므로 y가 0을 벗어나야 한다
        // — 이게 곡선이 부드럽게 이어지는 이유다.
        let pts = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0),
                   CGPoint(x: 20, y: 10), CGPoint(x: 30, y: 30)]
        let (cp1, cp2) = TrailGeometry.controlPoints(pts, at: 1)

        // cp1 = P1 + (P2-P0)/6 = (10,0) + ((20-0)/6, (10-0)/6) = (13.33, 1.67)
        XCTAssertEqual(cp1.y, 10.0 / 6, accuracy: accuracy)
        XCTAssertGreaterThan(cp1.y, 0, "다음 점이 위로 꺾이면 접선도 위를 향해야 한다")
        // cp2 = P2 - (P3-P1)/6 = (20,10) - ((30-10)/6, (30-0)/6) = (16.67, 5)
        XCTAssertEqual(cp2.y, 10 - 30.0 / 6, accuracy: accuracy)
    }

    func test_controlPoints_boundaryClamp_firstAndLastSegment() {
        let pts = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 10), CGPoint(x: 20, y: 0)]

        // 첫 구간: P0가 없어 P1으로 clamp → cp1 = P1 + (P2-P1)/6
        let first = TrailGeometry.controlPoints(pts, at: 0)
        XCTAssertEqual(first.cp1.x, 0 + 10.0 / 6, accuracy: accuracy)
        XCTAssertEqual(first.cp1.y, 0 + 10.0 / 6, accuracy: accuracy)

        // 마지막 구간: P3가 없어 P2로 clamp → cp2 = P2 - (P2-P1)/6
        let last = TrailGeometry.controlPoints(pts, at: 1)
        XCTAssertEqual(last.cp2.x, 20 - 10.0 / 6, accuracy: accuracy)
        XCTAssertEqual(last.cp2.y, 0 - (0 - 10.0) / 6, accuracy: accuracy)
    }

    // MARK: - 보간 성질 — 곡선이 샘플 점을 지나간다

    func test_segment_startsAndEndsExactlyOnSamples() {
        // Catmull-Rom은 보간 스플라인이다. 3차 베지에의 양 끝점이 곧 샘플 점이므로
        // 곡선은 커서가 실제로 지나간 자리를 반드시 통과한다.
        let pts = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 40),
                   CGPoint(x: 50, y: 20), CGPoint(x: 90, y: 70)]
        let path = TrailGeometry.segment(pts, at: 1)

        var moved: CGPoint?
        var curveEnd: CGPoint?
        path.forEach { element in
            switch element {
            case .move(let p): moved = p
            case .curve(let to, _, _): curveEnd = to
            default: break
            }
        }
        XCTAssertEqual(moved?.x, 10)
        XCTAssertEqual(moved?.y, 40)
        XCTAssertEqual(curveEnd?.x, 50)
        XCTAssertEqual(curveEnd?.y, 20)
    }

    func test_segment_usesCurveNotLine() {
        // 회귀 방어: addLine으로 되돌리면 15Hz 샘플링 탓에 궤적이 각지게 보인다.
        let pts = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 40), CGPoint(x: 50, y: 20)]
        let path = TrailGeometry.segment(pts, at: 0)

        var hasCurve = false
        var hasLine = false
        path.forEach { element in
            switch element {
            case .curve: hasCurve = true
            case .line: hasLine = true
            default: break
            }
        }
        XCTAssertTrue(hasCurve, "직선(addLine)으로 되돌아가면 궤적이 다시 꺾인다")
        XCTAssertFalse(hasLine)
    }

    // MARK: - TrailStroke 토큰

    func test_trailStroke_coreWidth_growsFromTailToHead() {
        let s = Tokens.TrailStroke.cursor
        XCTAssertEqual(s.coreWidth(at: 0), s.coreBase, "꼬리 끝은 coreBase")
        XCTAssertEqual(s.coreWidth(at: 1), s.coreBase + s.coreRange, "머리는 coreBase + coreRange")
        XCTAssertGreaterThan(s.coreWidth(at: 1), s.coreWidth(at: 0))
    }

    func test_cometIsThickerAndStrongerThanCursorTrail() {
        // #18 코멧은 드래그 중 임팩트용 — 일반 트레일보다 항상 굵고 진해야 한다.
        let cursor = Tokens.TrailStroke.cursor
        let comet = Tokens.TrailStroke.comet
        XCTAssertGreaterThan(comet.coreWidth(at: 1), cursor.coreWidth(at: 1))
        XCTAssertGreaterThan(comet.glowOpacities.inner, cursor.glowOpacities.inner)
        XCTAssertGreaterThan(comet.coreOpacityBoost, cursor.coreOpacityBoost)
    }

    func test_glowWidths_orderedInnerToOuter() {
        for s in [Tokens.TrailStroke.cursor, Tokens.TrailStroke.comet] {
            XCTAssertLessThan(s.glowWidths.inner, s.glowWidths.mid)
            XCTAssertLessThan(s.glowWidths.mid, s.glowWidths.outer)
            // 바깥으로 갈수록 옅어져야 발광처럼 보인다.
            XCTAssertGreaterThan(s.glowOpacities.inner, s.glowOpacities.mid)
            XCTAssertGreaterThan(s.glowOpacities.mid, s.glowOpacities.outer)
        }
    }
}
