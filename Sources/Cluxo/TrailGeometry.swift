import SwiftUI

/// 트레일·코멧 테일의 경로 기하 — 순수 함수만. View는 이 함수들을 호출만 한다.
///
/// **왜 곡선인가**: 트레일 샘플은 ~15Hz(66ms throttle)로 찍힌다. 커서가 1000pt/s로 움직이면
/// 샘플 간격이 66pt까지 벌어지므로, 점들을 직선(`addLine`)으로 이으면 부드럽게 그린 손동작이
/// 각진 다각형으로 렌더링된다. 샘플링을 올리는 건 CPU만 쓰고 폴리라인은 그대로다 —
/// 근본 해법은 **점들을 지나가는 곡선**을 그리는 것이다.
///
///   샘플 (15Hz):    •         •         •         •
///
///   addLine:        •─────────•─────────•─────────•     ← 꺾임이 보인다
///
///   Catmull-Rom:    •╌╌╌╌╌╌╌╌╌•╌╌╌╌╌╌╌╌╌•╌╌╌╌╌╌╌╌╌•
///                    ╰──────────────────────────╯       ← 모든 점을 지나는 부드러운 곡선
///
/// Catmull-Rom은 **보간(interpolating)** 스플라인이다 — 제어점을 지나간다. Bezier처럼 점을
/// "끌어당기기만" 하는 근사 스플라인과 달라서, 실제 커서가 지나간 자리를 왜곡하지 않는다.
enum TrailGeometry {

    /// Cocoa 화면 좌표(bottom-left origin, 전역) → Canvas 로컬 좌표(top-left origin).
    /// 이 화면(`screenFrame`) 밖의 샘플은 버린다 — 멀티 모니터에서 효과 중복 렌더링 방지.
    static func canvasPositions(_ points: [CGPoint], screenFrame: CGRect) -> [CGPoint] {
        points.compactMap { p in
            guard screenFrame.contains(p) else { return nil }
            return CGPoint(x: p.x - screenFrame.minX,
                           y: screenFrame.maxY - p.y)
        }
    }

    /// `positions[i] → positions[i+1]` 구간을 3차 베지에로 그릴 때의 제어점 2개.
    ///
    /// Catmull-Rom의 접선을 Bezier 제어점으로 변환한다. 구간 P1→P2의 접선은 **이웃 점**
    /// P0, P3가 결정한다 (그래서 구간끼리 매끄럽게 이어진다):
    ///
    ///        P0          P3
    ///          ╲        ╱
    ///     cp1 → •──────• ← cp2
    ///          ╱        ╲
    ///        P1          P2      cp1 = P1 + (P2 - P0)/6
    ///                            cp2 = P2 - (P3 - P1)/6
    ///
    /// 양 끝 구간은 이웃이 없으므로 끝점을 복제한다 (P0 = P1, P3 = P2) — 표준 clamped 처리.
    static func controlPoints(_ positions: [CGPoint], at i: Int) -> (cp1: CGPoint, cp2: CGPoint) {
        let p1 = positions[i]
        let p2 = positions[i + 1]
        let p0 = i > 0 ? positions[i - 1] : p1
        let p3 = i + 2 < positions.count ? positions[i + 2] : p2

        let cp1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6,
                          y: p1.y + (p2.y - p0.y) / 6)
        let cp2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6,
                          y: p2.y - (p3.y - p1.y) / 6)
        return (cp1, cp2)
    }

    /// `positions[i] → positions[i+1]` 한 구간의 Path.
    /// 구간별로 굵기·투명도가 달라서(꼬리로 갈수록 얇고 옅게) 통짜 Path가 아니라 조각으로 그린다.
    static func segment(_ positions: [CGPoint], at i: Int) -> Path {
        let (cp1, cp2) = controlPoints(positions, at: i)
        var path = Path()
        path.move(to: positions[i])
        path.addCurve(to: positions[i + 1], control1: cp1, control2: cp2)
        return path
    }
}
