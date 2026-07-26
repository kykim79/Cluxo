import CoreGraphics
import Foundation   // cos/sin/sqrt (Darwin 수학 함수 re-export)

// MARK: - RingFillGeometry
//
// 커서 링 테두리 스타일(`CursorSettings.RingBorderStyle`)·채움 스타일(`CursorSettings.RingFillStyle`)의
// **순수 기하** — dash 패턴과 방사형 눈금·그라디언트 밴드 배치. GUI 없이 unit test 가능하도록
// View(OverlayContentView)에서 분리한다. 여기는 값 계산만, 렌더는 View가 한다.
// (cluxo-swift-patterns: 분기·계산은 static func으로 빼고 View는 호출만 한다.)
enum RingFillGeometry {

    /// 테두리 스트로크 dash 배열(`StrokeStyle.dash`). lineWidth에 비례해 링 크기와 무관하게 균일한 리듬을 준다.
    /// 15회차 축 분리로 dash는 채움(`RingFillStyle`)이 아니라 **테두리(`RingBorderStyle`)** 가 정한다.
    /// - `.dashed`: `[on, off] = [lw·dashOnFactor, lw·dashOffFactor]` — 균등 대시.
    /// - `.dotted`: `[dotOnLength, lw·dotGapFactor]` — on 길이를 0에 가깝게 두고 round cap과 함께 쓰면 점으로 렌더된다.
    /// - `.solid`: `[]` (실선 — dash 없음).
    static func dashPattern(for style: CursorSettings.RingBorderStyle, lineWidth: CGFloat) -> [CGFloat] {
        let lw = max(0, lineWidth)
        switch style {
        case .dashed:
            return [lw * Tokens.RingFill.dashOnFactor, lw * Tokens.RingFill.dashOffFactor]
        case .dotted:
            return [Tokens.RingFill.dotOnLength, lw * Tokens.RingFill.dotGapFactor]
        case .solid:
            return []
        }
    }

    /// 방사형 눈금 **개수** — 링 둘레에 비례해 **눈금 사이 호 간격(arc spacing)을 일정하게 유지**한다(15회차).
    /// 고정 개수(구 `tickCount` 60)면 링이 커질수록 눈금 간격이 벌어지므로, 개수를 둘레에 비례시킨다:
    /// `count ≈ round(2π·outerRadius / spacing)`. `[minCount, maxCount]`로 clamp해 아주 작은/큰 링에서
    /// 눈금이 과소·과다(성능)해지지 않게 방어한다.
    ///
    /// **밀도 앵커:** 기존 medium 링(size 54 → outerRadius 27)에서 60개와 비슷한 밀도가 나오도록 spacing을
    /// 역산했다 — 둘레 2π·27 ≈ 169.6pt, 목표 간격 `spacing`(2.8pt 제안)이면 round(169.6/2.8) = **61 ≈ 60**.
    /// 즉 기존 느낌을 유지하면서 큰 링에서는 눈금이 늘어 촘촘함이 유지된다.
    ///
    /// 방어: outerRadius·spacing ≤ 0이거나 maxCount<minCount면 `max(0, minCount)`.
    static func tickCount(forOuterRadius outerRadius: CGFloat, spacing: CGFloat,
                          minCount: Int, maxCount: Int) -> Int {
        guard outerRadius > 0, spacing > 0, maxCount >= minCount else { return max(0, minCount) }
        let circumference = 2 * Double.pi * Double(outerRadius)
        let raw = (circumference / Double(spacing)).rounded()
        let clamped = min(Double(maxCount), max(Double(minCount), raw))
        return Int(clamped)
    }

    /// 방사형 눈금 각도(라디안) — 12시(-90° = 위)에서 시작해 시계방향 등간격. `count <= 0`이면 빈 배열.
    /// 각도 간격은 `2π / count`, i번째 = `-π/2 + step·i`.
    static func tickAngles(count: Int) -> [Double] {
        guard count > 0 else { return [] }
        let step = 2 * Double.pi / Double(count)
        return (0..<count).map { -Double.pi / 2 + step * Double($0) }
    }

    /// 눈금 하나의 안쪽·바깥쪽 반지름. 링 반지름(`outerRadius`)에서 **안쪽으로** `length`만큼 그린다.
    /// `inner = outerRadius - length` (음수면 0으로 clamp). `outer`도 음수 방어.
    static func tickRadii(outerRadius: CGFloat, length: CGFloat) -> (inner: CGFloat, outer: CGFloat) {
        let outer = max(0, outerRadius)
        let inner = max(0, outer - max(0, length))
        return (inner, outer)
    }

    /// 각도 `angle`(라디안)에서 링 중심으로부터 ray를 쏴 **그 모양의 외곽선**과 만나는 반경 r(θ)(pt).
    /// 방사형 눈금(`RadialTicksShape`)의 **바깥 끝**이 모양 외곽선에 닿도록 하기 위한 값 — 눈금은 균일 각도로
    /// 쏘되(개수는 둘레 비례 `tickCount(forOuterRadius:spacing:…)`), 바깥 반경만 모양별로 다르게 잡는다(안쪽 끝 = r(θ) − tickLength).
    /// 14회차: 원 전용이던 눈금을 **전 모양(원/둥근사각형/둥근마름모/둥근육각형)** 으로 확장.
    ///
    /// 모양별 처리(전부 **닫힌 형식·반복 없음** — 60Hz body 렌더에서 tick 60개 × 4모양이라 성능 유지):
    /// - `.circle`: 상수 `size/2`.
    /// - `.squircle`(둥근 사각형): 평면 변 + 원호 모서리의 **정확한 폐형식 교차**(rounded-rect ray 교차, 2차식 1개).
    ///   cornerRadius(호출부가 `size × 0.28` 주입 — 기존 squircle 비율 리터럴)로 실제 둥근 모서리까지 닿는다.
    /// - `.rhombus`(둥근 마름모): 날카로운 마름모 `a/(|cosθ|+|sinθ|)`(L1 공)에 **둥근 꼭지점 보정**(15회차) —
    ///   실제 렌더는 `roundedPolygonPath`(cornerFraction 0.2)의 둥근 꼭지점이라, 날카로운 공식이 꼭지점 밖으로
    ///   나가던 overshoot를 꼭지점 부근에서 안쪽으로 당긴다(`roundedPolygonVertexCorrected`).
    /// - `.hexagon`(둥근 육각형): 날카로운 정육각형 `apothem/cos(sector-wrap)`(변 법선 0°·±60°…, apothem =
    ///   a·cos30°)에 **둥근 꼭지점 보정**(cornerFraction 0.28) — 마름모와 동일 방식.
    ///
    /// **정확도(15회차 갱신):** squircle 정확. rhombus/hexagon은 **변 위에선 정확**하고, 꼭지점 부근은
    /// 둥근 외곽선(quadratic Bézier 중점)에 맞춘 **근사 보정**으로 overshoot를 제거한다 — 코너 존 안에서
    /// 선형 blend라 완벽한 quad-curve 교차는 아니지만 눈금이 외곽선 밖으로 나가지 않는다. 방어: size ≤ 0 → 0.
    static func outlineRadius(shape: CursorSettings.RingShape, angle: Double,
                              size: CGFloat, cornerRadius: CGFloat) -> CGFloat {
        let a = max(0, size) / 2
        guard a > 0 else { return 0 }
        switch shape {
        case .circle:
            return a
        case .rhombus:
            // 날카로운 마름모(|x|+|y| = a): r·(|cosθ|+|sinθ|) = a → r = a/(|cosθ|+|sinθ|).
            let denom = abs(cos(angle)) + abs(sin(angle))
            let sharp = denom > 0 ? a / CGFloat(denom) : a
            // 꼭지점(0°·90°…)까지의 각. 꼭지점 부근을 둥근 외곽선에 맞게 보정(RhombusShape cornerFraction 0.2).
            let sector = Double.pi / 2
            let delta = abs(angle - sector * (angle / sector).rounded())   // [0, 45°]
            return roundedPolygonVertexCorrected(sharp: sharp, sides: 4, cornerFraction: 0.2, deltaToVertex: delta)
        case .hexagon:
            // 정육각형: 변 법선이 0°·±60°… 방향. sector(60°) 안으로 wrap해 apothem/cos.
            let sector = Double.pi / 3
            let wrapped = angle - sector * (angle / sector).rounded()   // [-30°, 30°] (변 법선 기준)
            let apothem = a * CGFloat(cos(Double.pi / 6))
            let sharp = apothem / CGFloat(cos(wrapped))
            // 꼭지점은 변 법선에서 30° 떨어진 wrapped=±30°. 꼭지점까지의 각 = 30° − |wrapped|.
            // (RoundedHexagonShape cornerFraction 0.28)
            let delta = Double.pi / 6 - abs(wrapped)
            return roundedPolygonVertexCorrected(sharp: sharp, sides: 6, cornerFraction: 0.28, deltaToVertex: delta)
        case .squircle:
            return roundedRectOutlineRadius(halfSize: a, cornerRadius: cornerRadius, angle: angle)
        }
    }

    /// 날카로운 정다각형 반경 `sharp`를 실제 **둥근 꼭지점**(`roundedPolygonPath`, cornerFraction `cf`) 외곽선에
    /// 맞게 보정한다(15회차 — 꼭지점 눈금 overshoot 제거). 변(edge) 위에선 그대로(정확), 꼭지점 부근에서만
    /// 안쪽으로 당긴다.
    ///
    /// 정다각형(변 수 n, 원둘레반경 a)의 꼭지점 V를 quadratic Bézier로 깎으면 꼭지점 방향 실제 반경은 Bézier
    /// 중점 = `a·(1 − ½·cf·(1−cos(2π/n)))`(= `vertexRatio·a`). 코너 존 반각 `φ = atan2(cf·sin(2π/n),
    /// 1−cf·(1−cos(2π/n)))`(코너 시작점의 각) 안에서 계수를 `vertexRatio`(꼭지점)↔`1`(변)로 선형 blend한다.
    /// - `deltaToVertex`: 최근접 꼭지점까지의 각(rad). 0=꼭지점, ≥φ=변(보정 없음).
    private static func roundedPolygonVertexCorrected(sharp: CGFloat, sides n: Int,
                                                      cornerFraction cf: CGFloat, deltaToVertex delta: Double) -> CGFloat {
        guard n >= 3, cf > 0 else { return sharp }
        let ext = 2 * Double.pi / Double(n)                        // 이웃 꼭지점 사이 중심각(2π/n)
        let vertexRatio = 1 - 0.5 * Double(cf) * (1 - cos(ext))    // r_vertex / a
        let phi = atan2(Double(cf) * sin(ext), 1 - Double(cf) * (1 - cos(ext)))  // 코너 존 반각
        guard phi > 0 else { return sharp }
        let w = max(0, 1 - delta / phi)                           // 꼭지점=1 … 코너 경계 이상=0
        let k = 1 - (1 - vertexRatio) * w                         // 보정 계수 (꼭지점=vertexRatio, 변=1)
        return sharp * CGFloat(k)
    }

    /// 정사각형(반변 `a`) + 원호 모서리(반경 `cornerRadius`)와 ray(각 `angle`)의 **정확한** 교차 반경.
    /// 대칭을 이용해 1사분면 성분(`|cos|`, `|sin|`)에서 푼다 — 평면 변 영역이면 변까지(`a/|cos|` 또는 `a/|sin|`),
    /// 모서리 영역이면 원호까지의 2차식 바깥 근. cornerRadius는 `[0, a]`로 clamp(0=날카로운 사각형, a=원). 반복 없음.
    private static func roundedRectOutlineRadius(halfSize a: CGFloat, cornerRadius: CGFloat, angle: Double) -> CGFloat {
        let cr = max(0, min(cornerRadius, a))
        let cx = CGFloat(abs(cos(angle)))
        let cy = CGFloat(abs(sin(angle)))
        let b = a - cr   // 모서리 원호 중심 좌표 (±b, ±b)
        // 평면 변에 닿는가: 오른쪽 변(x=a)이면 y=a·cy/cx ≤ b, 윗변(y=a)이면 x=a·cx/cy ≤ b.
        if cx > 0, a * cy / cx <= b { return a / cx }   // 오른쪽 평면 변
        if cy > 0, a * cx / cy <= b { return a / cy }   // 윗 평면 변
        // 모서리 원호: |t·(cx,cy) − (b,b)| = cr → t² − 2b(cx+cy)t + (2b²−cr²) = 0. 바깥 근(+).
        let s = cx + cy
        let disc = b * b * s * s - (2 * b * b - cr * cr)
        return b * s + max(0, disc).squareRoot()
    }

    /// [gradient] **동심 도넛 밴드** 방식의 밴드 지름(15회차 — RadialGradient 대체).
    /// `RadialGradient`(원형 동심 램프)는 마름모·육각형·둥근사각형 도넛에서 램프가 **모양 외곽선을 안 따라가**
    /// 꼭지점 방향만 진하게 차 어긋나 보였다(원형 전용 한계). 대신 그 **모양(RingShape)의 도넛 밴드를
    /// 바깥→안쪽으로 여러 겹**(`layers`개) 그리며 알파를 낮춘다 — 각 밴드는 같은 모양이라 **외곽선을 정확히
    /// 따라가는** 페이드가 만들어진다(모양 무관 균일). 밴드는 서로 **겹치지 않아**(인접 도넛) 알파 누적이 없다.
    ///
    /// 밴드 `index`(0=바깥 … layers−1=안쪽)의 [바깥 지름, 안쪽 지름]. 경계는 `outerSize`(k=0)에서
    /// `innerSize`(k=layers)까지 layers등분: `dia(k) = outerSize + (innerSize−outerSize)·(k/layers)`.
    /// index 밴드는 바깥=dia(index), 안쪽=dia(index+1). 안쪽 밴드의 안쪽 지름 = innerSize이므로 중심
    /// (innerSize/2 안쪽)은 채워지지 않아 **투명 유지**("링이 그라디언트 · 중심 안 채움" 원칙).
    /// 방어: layers ≤ 0이면 밴드 없음(outer=inner=0), 음수 size 0 clamp.
    /// - Returns: (outer: 바깥 지름, inner: 안쪽 지름). outer ≥ inner.
    static func gradientBandDiameters(index: Int, layers: Int,
                                      outerSize: CGFloat, innerSize: CGFloat) -> (outer: CGFloat, inner: CGFloat) {
        guard layers > 0, index >= 0, index < layers else { return (0, 0) }
        let outer = max(0, outerSize)
        let inner = max(0, min(innerSize, outerSize))   // innerSize > outerSize여도 inner ≤ outer 보장
        func dia(_ k: Int) -> CGFloat { outer + (inner - outer) * CGFloat(k) / CGFloat(layers) }
        return (dia(index), dia(index + 1))
    }

    /// [gradient] 동심 도넛 밴드 `index`의 알파 배율 — 바깥(index 0)=`centerOpacity`(진함),
    /// 안쪽(index layers−1)=`edgeOpacity`(옅음)로 **선형 보간**(단색 링 색의 투명도만, 다색 아님).
    /// 호출부가 `ringColor.opacity(ringOpacity × 이 값)`으로 각 밴드를 칠하면 바깥 진함 → 안쪽 옅음이 된다.
    /// 방어: layers ≤ 1이면 보간 불가라 `centerOpacity`(단일 밴드 = 진함 pole).
    static func gradientBandOpacity(index: Int, layers: Int,
                                    centerOpacity: Double, edgeOpacity: Double) -> Double {
        guard layers > 1 else { return centerOpacity }
        let i = min(max(0, index), layers - 1)
        let t = Double(i) / Double(layers - 1)          // 0(바깥)…1(안쪽)
        return centerOpacity + (edgeOpacity - centerOpacity) * t
    }

    /// [glow] 글로우(3겹 shadow)가 링 **안쪽 빈 공간**을 채우지 않도록, glow 레이어에서 잘라낼(destinationOut)
    /// **중심 구멍 지름**(15회차). shadow는 스트로크에서 안쪽으로도 번져 링 내부를 글로우로 채운다 — 이 지름
    /// 안쪽만 비우고 바깥쪽(링 밖) 번짐은 유지한다.
    ///
    /// 구멍은 링의 **안쪽 경계**에 맞춘다: 안쪽 장식 링(`hasInnerRing`)이 있으면 그 링을 온전히 남기도록
    /// 안쪽 링 **안쪽 끝**(`innerSize − innerStrokeWidth`)까지, 없으면 도넛 안쪽 끝(`innerSize`)까지 뚫는다.
    /// 도넛 채움/gradient(innerSize/2 바깥)은 이 지름 밖이라 보존된다. 방어: 음수 → 0.
    static func glowInnerHoleDiameter(innerSize: CGFloat, hasInnerRing: Bool, innerStrokeWidth: CGFloat) -> CGFloat {
        let d = hasInnerRing ? innerSize - max(0, innerStrokeWidth) : innerSize
        return max(0, d)
    }
}
