import SwiftUI
import AppKit

extension Color {
    /// WCAG 휘도 기준 — 밝은 색이면 검정 텍스트가 더 잘 보임.
    /// L = 0.299R + 0.587G + 0.114B (sRGB linear approx). > 0.6 = 밝은 색.
    /// 뱃지 숫자, toolbar 색 단축키 hint 등 색 위에 텍스트 얹는 모든 곳에서 사용.
    var needsDarkText: Bool {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? NSColor.gray
        let l = 0.299 * ns.redComponent + 0.587 * ns.greenComponent + 0.114 * ns.blueComponent
        return l > 0.6
    }
}

// MARK: - DesignTokens
//
// DESIGN.md의 토큰을 Swift 상수로 노출한다. UI에서 색·opacity·spacing·corner radius·motion·radial 거리를
// 하드코딩하지 말 것 — 시스템 일관성이 깨진다. 새 값이 필요하면 DESIGN.md에 토큰 먼저 추가하고 여기 반영.
//
// ringColor는 사용자가 PreferencesView에서 고르는 값이라 토큰화하지 않는다.
// 효과 view들은 `effectiveColor`를 inject받아 사용. (DESIGN.md "Color Rule — Active vs Passive")
enum Tokens {

    // MARK: Surface — 오버레이/패널 배경 (모두 검정 기반 반투명)

    /// **불투명도는 가독성 장치다.** 이 패널들은 임의의 바탕화면 위에 뜬다 — 뒤에 문서·코드처럼
    /// 글씨가 있으면 그게 회색으로 비쳐 메뉴 라벨과 섞인다. 검정 α로 덮으면 뒷배경의 명도 범위가
    /// `[0, 1-α]`로 **압축**되므로, α를 올리는 것은 대비를 높이는 동시에 뒷글씨를 눌러 없앤다:
    ///
    ///   α=0.55 → 뒷글씨가 [0, 0.45] 범위로 비침 — 중간 회색, 또렷하게 읽힘 (라벨과 경쟁)
    ///   α=0.85 → 뒷글씨가 [0, 0.15] 범위로 압축 — 거의 검정, 사실상 사라짐
    ///
    /// **텍스트를 얹는 surface는 0.78 이상**을 쓴다. 그 아래로 내리려면 blur 백드롭이 필요하다.
    enum Surface {
        /// 스포트라이트 dim 영역
        static let dim = Color.black.opacity(0.78)
        /// 키스트로크 알림·dwell 설명 등 일반 panel — 텍스트가 얹힌다
        static let panel = Color.black.opacity(0.85)
        /// radial menu 중앙 컨텍스트 capsule / wedge 외 약한 veil — 텍스트가 얹힌다
        static let veil = Color.black.opacity(0.78)
        /// 서브 wedge 비활성 배경 — **라벨 텍스트가 얹히는 최악 케이스**라 가장 진하게
        static let subtle = Color.black.opacity(0.85)
        /// 메인 wedge 비활성 배경 (아이콘만 — 텍스트 없음)
        static let mainIdle = Color.black.opacity(0.78)
    }

    // MARK: Stroke — 윤곽선/가이드

    enum Stroke {
        /// 비활성 wedge/arc 가이드선 — 존재만 알린다
        static let guideStrong = Color.white.opacity(0.30)
        static let guideMedium = Color.white.opacity(0.18)
        static let guideWeak   = Color.white.opacity(0.12)
        /// 텍스트 — 활성/비활성
        static let textActive  = Color.white.opacity(0.95)
        static let textMuted   = Color.white.opacity(0.60)
    }

    // MARK: Trail — 커서 트레일 / 코멧 테일 스트로크

    /// 트레일 한 구간의 굵기·글로우. 꼬리(t=0)에서 머리(t=1)로 갈수록 굵고 진해진다.
    /// 코어 스트로크 위에 3겹 글로우를 깔아 발광하는 느낌을 만든다 (바깥→안쪽 순으로 진해짐).
    ///
    ///   width:   core ────── +inner ────── +mid ────── +outer
    ///   opacity: alpha+boost   ×0.38        ×0.13       ×0.05
    struct TrailStroke {
        /// 꼬리 끝(t=0) 코어 굵기.
        let coreBase: CGFloat
        /// 머리(t=1)에서 코어 굵기에 더해지는 양. 실제 굵기 = coreBase + coreRange * t.
        let coreRange: CGFloat
        /// 코어 굵기에 더할 글로우 3겹의 폭 (안쪽 → 바깥).
        let glowWidths: (inner: CGFloat, mid: CGFloat, outer: CGFloat)
        /// 글로우 3겹의 alpha 배율 (안쪽 → 바깥).
        let glowOpacities: (inner: Double, mid: Double, outer: Double)
        /// 코어 스트로크의 alpha 가산 — 꼬리 끝도 완전히 투명하진 않게 한다.
        let coreOpacityBoost: Double

        func coreWidth(at t: Double) -> CGFloat { coreBase + coreRange * CGFloat(t) }

        /// 일반 커서 트레일 — 얇고 은은하다. 26개 샘플 슬라이딩 윈도우.
        static let cursor = TrailStroke(
            coreBase: 1.5, coreRange: 4.5,
            glowWidths: (inner: 4, mid: 11, outer: 22),
            glowOpacities: (inner: 0.38, mid: 0.13, outer: 0.05),
            coreOpacityBoost: 0.12
        )

        /// 코멧 테일 (#18) — 드래그 중에만. 더 굵고 진하다. 14개 샘플(더 짧은 streak).
        static let comet = TrailStroke(
            coreBase: 3.0, coreRange: 7.0,
            glowWidths: (inner: 6, mid: 14, outer: 28),
            glowOpacities: (inner: 0.55, mid: 0.20, outer: 0.08),
            coreOpacityBoost: 0.25
        )
    }

    // MARK: Tilt — 커서 링 3D 기울기 (rotation3DEffect)

    /// 링을 기울여 3D로 보이게 하는 rotation3DEffect의 각도·원근 스케일. **두 축**을 다룬다:
    ///
    ///   X축(위아래): totalTilt = warp(설정 ON이면 32°, OFF면 0°). 여기에 "버튼 뗄 때" tilt 스타일이 상하
    ///                방향일 때 press 열림 각도(pressSwing)가 별개 채널(`ringClickTiltX`)로 얹힐 수 있다.
    ///   Y축(좌우)  : pressSwing — "버튼 뗄 때" tilt 스타일의 여닫이 press (0° → 기본 45° 유지 → 0°, 10~90° 조절)
    ///
    /// 두 축은 `RingTilt` 모디파이어를 **각각 하나씩** 걸어 독립 epsilon 게이팅한다(perspective·
    /// activationEpsilon은 두 축이 공유). totalTilt/pressSwing이 (사실상) 0이면 그 축의 rotation3DEffect를
    /// 적용하지 않는다 — 고스트 잔상 완화책. 가설·미해결 사항은 `RingTilt`(OverlayContentView.swift)와
    /// DESIGN.md "Tilt" 참고.
    enum Tilt {
        /// [X축] 원근 왜곡 설정 ON일 때 링에 상시 적용되는 기울기. (구 젤리 클릭 틸트 `click`/`doubleClick`은
        /// 2026-07-26 기본 클릭 틸트 제거로 사라졌다 — 이제 totalTilt은 warp만.)
        static let warp: Double = 32
        /// [Y/X축] 여닫이 press 열림 각도의 **기본값** — "버튼 뗄 때"(clickReleaseStyle == .tilt) press에서
        /// 링이 문처럼 열리는 각도(누를 때 이 각도로 열려 유지, 뗄 때 0°로 닫힘). 사용자가 조절 슬라이더로
        /// `pressSwingMin`~`pressSwingMax` 범위에서 바꿀 수 있고(`clickReleaseTiltAngle`에 저장), 이 값이
        /// 그 슬라이더의 기본 지점이다. 45°는 "확실히 열린 문" — warp(32°, 눕힘)를 넘어 문이 크게 열린 느낌.
        /// 방향(좌우 Y축 / 상하 X축)은 `clickReleaseTiltAxis`가
        /// 고르며, 어느 축이든 별개 press 채널(`ringClickTiltY`/`ringClickTiltX`)이라 warp과 공존한다.
        /// perspective·activationEpsilon은 X축과 공유.
        static let pressSwing: Double = 45
        /// 여닫이 press 각도 조절 슬라이더의 최소(약)·최대(강). 최소는 "확실히 열림"이 인지되는 하한,
        /// 최대(90°)는 링이 완전히 옆으로 서는 "활짝 열린 문". warp(32°)를 넘지만 press는 X/Y 별개 채널이라 무방.
        static let pressSwingMin: Double = 10
        static let pressSwingMax: Double = 90
        /// rotation3DEffect의 원근 강도. 낮을수록 왜곡이 약하다(0 = 직교 투영). 두 축 공유.
        static let perspective: CGFloat = 0.3
        /// 3D 레이어를 켤 최소 각도. 스프링이 정확히 0.0에 안착한다는 보장이 없어서
        /// `!= 0` 정확 비교를 쓰면 1e-9 같은 잔여값에 눌러앉아 3D 레이어가 영구 승격될 수 있다.
        /// 0.01°는 육안으로 식별 불가하므로 모션 손실 없이 잘라낸다.
        static let activationEpsilon: Double = 0.01
    }

    // MARK: Glow — 커서 링 주위 빛 번짐 (3겹 shadow)

    /// 커서 링 주위에 깔리는 3겹 `.shadow` glow(`isGlowEnabled` ON일 때). 안쪽(불투명·좁음)에서
    /// 바깥(옅음·넓음)으로 갈수록 opacity는 낮아지고 radius는 커진다 — 코어에서 발광이 퍼지는 느낌.
    ///
    ///   layer:   inner ───── mid ───── outer
    ///   opacity: 0.9         0.5        0.2   (×강도×링불투명도×glowMultiplier, 1로 clamp)
    ///   radius:  ×0.9        ×2.2       ×4.0  (×glowBase×glowMultiplier)
    ///
    /// 한 겹의 최종 불투명도·반경에는 **동적 `glowMultiplier`**(idle 시 강해지고 드래그 속도로 boost)가
    /// 곱해진다. 그 위에 사용자 **강도**(`CursorSettings.glowIntensity`)가 baseline으로 곱해져
    /// `최종 = baseline(계수×강도) × glowMultiplier` 구조가 된다. 강도 기본값(`intensityDefault`=1.0)이면
    /// 강도 도입 이전과 **픽셀 동일**하다(계수에 1.0을 곱해 변화 없음). 매핑은 순수함수
    /// `CursorRingView.glowLayerOpacity(...)`로 분리해 unit test.
    ///
    /// (이전엔 이 값들이 `OverlayContentView`의 shadow 모디파이어에 리터럴로 박혀 있었다 — 강도 조절
    /// 도입과 함께 토큰으로 승격.)
    enum Glow {
        /// glowBase = 링 선 두께 × `widthFactor` + `widthBase`. 3겹 반경의 공통 배수.
        static let widthFactor: CGFloat = 0.8
        static let widthBase: CGFloat = 4
        /// 3겹 불투명도 계수 (안 → 밖). 강도·링불투명도·glowMultiplier가 곱해진다.
        static let opacityInner: Double = 0.9
        static let opacityMid: Double = 0.5
        static let opacityOuter: Double = 0.2
        /// 3겹 반경 배율 (안 → 밖). glowBase·glowMultiplier가 곱해진다.
        static let radiusInner: CGFloat = 0.9
        static let radiusMid: CGFloat = 2.2
        static let radiusOuter: CGFloat = 4.0
        /// 강도 슬라이더 — baseline 불투명도 계수에 곱하는 배율. 기본 1.0은 현행 렌더와 픽셀 동일한 앵커.
        /// 범위 하한(0.3)은 "은은하지만 분명히 있는" glow, 상한(2.0)은 mid/outer 겹이 뚜렷이 진해지는 강한 glow
        /// (inner 겹은 강도 ~1.1에서 1.0으로 saturate하지만 넓은 두 겹이 계속 진해져 세기 인지가 이어진다).
        static let intensityDefault: Double = 1.0
        static let intensityMin: Double = 0.3
        static let intensityMax: Double = 2.0
    }

    // MARK: VelocityStretch — 드래그 속도에 비례한 링 젤리 늘림 (#16)

    /// 드래그 중 링이 이동 방향으로 늘어나는 "젤리 stretch"(#16 Velocity Stretch).
    /// 속도에 **완전 비례**한다 — 속도 0(정지·미세 이동·클릭)이면 편차 0으로 **원형을 유지**하고,
    /// 속도가 오를수록 x는 늘고 y는 줄어 타원이 된다.
    ///
    /// **baseline stretch를 두지 않는 이유:** 이전엔 `isDragging`이 켜지기만 하면(트랙패드 클릭의 미세
    /// 이동 포함) 속도 0에도 baseline 타원(x=1.05/y=0.95)이 걸려 "마우스를 고정하고 클릭해도 가끔
    /// 왜곡"이 보였다. 속도 완전 비례화로 이 baseline을 제거해 근본 해결한다.
    enum VelocityStretch {
        /// 최대 편차(강도 1.0 · velocityRatio 1.0에서). x는 +방향으로 늘고 y는 −방향으로 줄어든다.
        /// 이 값에서 x=1.0+0.50=1.5, y=1.0−0.30=0.7 → 속도 비례화 이전의 max stretch와 **픽셀 동일**.
        static let xDeviation: CGFloat = 0.50
        static let yDeviation: CGFloat = 0.30
        /// 강도 슬라이더 — 위 편차에 곱하는 배율. 기본 1.0은 max stretch가 현행과 픽셀 동일한 앵커.
        /// 0이면 편차 0(드래그해도 원), 상한(2.0)이면 편차 2배로 과장된 젤리. (완전 off는 토글이 담당.)
        static let intensityDefault: Double = 1.0
        static let intensityMin: Double = 0.0
        static let intensityMax: Double = 2.0
    }

    // MARK: RingFill — 커서 링 테두리·채움/장식 스타일 (모양과 직교하는 두 축)

    /// 커서 링의 **테두리 스타일**(`CursorSettings.RingBorderStyle`)·**채움/장식 스타일**(`CursorSettings.RingFillStyle`)
    /// 렌더 상수. 모양(`RingShape`)과 **직교**하는 두 축 — 형태는 그대로 두고, 테두리(실선/점선/도트)와
    /// 채움(없음/그라디언트/방사형 눈금)을 자유 조합한다(15회차 축 분리). 계산은 순수함수 `RingFillGeometry`
    /// (dash 패턴·tick 개수·gradient 밴드)가 하고 여기엔 값만.
    ///
    /// **dash 단일 출처:** `dashOnFactor`/`dashOffFactor`는 **테두리** `.dashed`의 스트로크 대시 리듬이다 —
    /// 15회차 축 분리로 dash는 채움이 아니라 테두리 축(`RingBorderStyle`)이 정한다(값은 12회차 승격 이후 무변경,
    /// `[lw*2.2, lw*1.4]`). 모두 lineWidth 비례라 링 크기와 무관하게 균일한 리듬을 준다.
    ///
    /// **gradient는 동심 도넛 밴드 알파 페이드(단색)** — 15회차에서 `RadialGradient`(원형 동심 램프)를 **동심
    /// 도넛 밴드**로 바꿨다. RadialGradient는 비-원(마름모·육각형·둥근사각형) 도넛에서 램프가 모양 외곽선을
    /// 안 따라가 어긋나 보였다 → 그 **모양의 도넛 밴드를 바깥→안쪽으로 `gradientLayers`겹** 그리며 알파를
    /// 낮춰(외곽선을 정확히 따라가는 페이드) 해결. 중심(innerSize/2 안쪽)은 밴드가 안 채워 투명(중심 안 채움).
    /// `gradientCenterOpacity`(**진함 pole = 바깥 밴드**)/`gradientEdgeOpacity`(**옅음 pole = 안쪽 밴드**)는
    /// **한 색(ringColor)의 투명도만** 낮추는 램프다(다색·rainbow 아님). 이름의 center/edge는 **진함/옅음
    /// 강도 pole**을 뜻하며 기하적 중심/가장자리가 아니다(13회차 재정의). 페이드 범위가 stroke 굵기(4~6px)가
    /// 아니라 도넛 폭이라 얇은 테두리에서도 실선과 구분된다. 2026-07-26 사용자 승인: Aesthetic
    /// anti-pattern을 "다색 그라데이션 금지 / 단색 알파 페이드 허용"으로 정제(DESIGN.md "Ring Fill" + Decisions
    /// Log 참고). 다색을 섞는 그라데이션을 새로 추가하려면 별도 사용자 승인이 필요하다.
    enum RingFill {
        /// [dashed] 대시 on(선분) 길이 = lineWidth × 이 값. fillStyle `.dashed` 스트로크 대시(구 리터럴 lw*2.2).
        static let dashOnFactor: CGFloat = 2.2
        /// [dashed] 대시 off(간격) 길이 = lineWidth × 이 값. on>off라 선분이 우세(구 리터럴 lw*1.4).
        static let dashOffFactor: CGFloat = 1.4
        /// [dotted] 점 on 길이 — round cap과 함께 점을 만드는 near-zero 렌더 상수(디자인 수치 아님, Tilt.activationEpsilon류).
        static let dotOnLength: CGFloat = 0.01
        /// [dotted] 점 간격 = lineWidth × 이 값. 점 지름(=lw)보다 넓혀 점이 분리돼 보이게.
        static let dotGapFactor: CGFloat = 1.8
        /// [radialTicks] 눈금 사이 **목표 호 간격(pt)** — 개수를 이 간격 기준으로 둘레에 비례시켜 링 크기가
        /// 달라도 **눈금 간격이 일정**하게 유지된다(15회차, 구 고정 `tickCount` 60 대체). 개수 계산은 순수함수
        /// `RingFillGeometry.tickCount(forOuterRadius:spacing:…)`. 값 근거: medium 링(size 54, outerRadius 27)
        /// 둘레 2π·27 ≈ 169.6pt를 2.8로 나누면 ≈ 61 ≈ 60개 → **기존 밀도 유지**. 큰 링은 개수가 늘어 촘촘함 유지.
        static let tickSpacing: CGFloat = 2.8
        /// [radialTicks] 눈금 개수 하한 — 아주 작은 링에서 다이얼 느낌이 사라질 만큼 과소해지지 않게 방어(15회차).
        /// 실제 크기 범위(small 36pt → ≈40개)에선 발동하지 않는 안전 하한.
        static let tickCountMin: Int = 24
        /// [radialTicks] 눈금 개수 상한 — 아주 큰 링에서 과다·60Hz 비용 폭주를 막는 방어(15회차).
        /// 실제 크기 범위(xlarge 96pt → ≈108개)에선 발동하지 않는 안전 상한. Path 120선분도 60Hz 비용 무시.
        static let tickCountMax: Int = 120
        /// [radialTicks] 눈금 길이 = ring size × 이 값(안쪽 방향). 촘촘해진 만큼 짧게(12회차 0.14→0.11). 크기 비례.
        static let tickLengthFactor: CGFloat = 0.11
        /// [radialTicks] 눈금 두께 = borderWeight.lineWidth × 이 값. 촘촘해진 만큼 가늘게 붙지 않게(12회차 0.9→0.55).
        static let tickWidthFactor: CGFloat = 0.55
        /// [gradient] 동심 도넛 밴드 겹수(15회차) — 부드러움/성능 트레이드오프. 8~16 수준(12 권장).
        /// 밴드가 많을수록 페이드가 부드럽지만 body 렌더 도형 수가 늘어난다(60Hz — 12겹은 tick 60개 수준으로 무시).
        static let gradientLayers: Int = 12
        /// [gradient] **진함 pole = 바깥 도넛 밴드** 의 불투명도 배율(× ringOpacity) — 바깥 링이 진하게.
        /// 값 1.0 무변경(13회차 방향 반전, 15회차 매체를 RadialGradient→동심 밴드로 바꿔도 강도는 그대로, guardian 비준).
        static let gradientCenterOpacity: Double = 1.0
        /// [gradient] **옅음 pole = 안쪽 도넛 밴드** 의 불투명도 배율(× ringOpacity) — 안쪽으로 옅어짐.
        /// 값 0.15 무변경(옅되 안쪽 링까지 존재, 15회차 동심 밴드로도 강도 그대로, guardian 비준).
        static let gradientEdgeOpacity: Double = 0.15
    }

    // MARK: Spotlight — 커서 주변 조명(밝은 영역이 링 모양을 따라감)

    /// 스포트라이트 밝은 영역이 **커서 링 모양**(`CursorSettings.RingShape`)을 따라가게 하는 렌더 상수(16회차).
    /// 색은 `Surface.dim`, 반경·경계 부드러움(`edgeSoftness`)은 사용자 설정이라 토큰이 아니다 — 여기 두 값은
    /// **모양 컷아웃(원 외)** 의 gaussian 페더를 원형 경로(`.radialGradient`)와 같은 밴드로 맞추는 계수다.
    ///
    /// **왜 원과 다른 경로인가:** 원은 `Canvas` + `.radialGradient`(원형 동심 램프)로 정확히 표현되지만,
    /// 마름모·육각형·둥근사각형에서는 램프가 모양 외곽선을 안 따라간다(`RingFill.gradient`가 15회차에
    /// 겪은 것과 같은 원형 전용 한계). 모양은 dim 위에 **그 모양을 `destinationOut`으로 뚫고**, 뚫는
    /// 레이어에 gaussian `blur`를 걸어 페더를 만든다 — 임의 모양에 진짜 소프트 경계가 나오고 GPU(CALayer
    /// 필터) 가속이다. 원은 기존 경로를 그대로 둬 **무회귀**(가장 흔한 기본 모양의 60Hz 비용도 불변).
    ///
    /// **두 값은 함께 움직인다(불변식):** 페더 폭 `f`에 대해 컷아웃 반지름 = `core + f·featherCenterFraction`,
    /// gaussian σ = `f·featherBlurFactor`. 스텝 엣지는 ±2σ에 걸쳐 번지므로 **밝은 영역 끝 = core**,
    /// **완전 dim 시작 = core + f** 가 되어 원형 경로의 밴드 `[core, core+f]`와 정확히 일치한다.
    /// 한쪽만 바꾸면 밴드가 어긋난다 — 순수함수 `SpotlightView.cutoutDiameter`/`cutoutBlurRadius`와
    /// 불변식 테스트(`SpotlightShapeTests`)가 이 관계를 지킨다.
    enum Spotlight {
        /// 모양 컷아웃 외곽선을 페이드 밴드의 **중심**에 둔다 — 반지름 = core + feather × 이 값.
        /// 0.5 = 밴드 정중앙(안쪽 절반은 밝게, 바깥 절반은 dim으로). 기하 상수(디자인 튜닝 수치 아님).
        static let featherCenterFraction: CGFloat = 0.5
        /// gaussian blur σ = feather × 이 값. 스텝 엣지가 ±2σ에 번지므로 0.25면 밴드 폭 = feather.
        /// (`featherCenterFraction`과 짝 — 위 불변식 참고.) 기하 상수(디자인 튜닝 수치 아님).
        static let featherBlurFactor: CGFloat = 0.25
    }

    // MARK: Motion — DESIGN.md 모션 토큰의 Swift Animation 매핑

    enum Motion {
        // Spring (물리 이벤트)
        /// 클릭 펄스 ring 축소
        static let snap     = Animation.spring(response: 0.10, dampingFraction: 0.40)
        /// snap-back (드래그 종료 ring expand 직전)
        static let bounce   = Animation.spring(response: 0.15, dampingFraction: 0.60)
        /// 클릭/snap-back 복귀
        static let returnTo = Animation.spring(response: 0.50, dampingFraction: 0.45)
        /// 드래그 시작 — ring 살짝 적응
        static let drag     = Animation.spring(response: 0.25, dampingFraction: 0.70)
        /// 드래그 종료 ring 복귀
        static let dragEnd  = Animation.spring(response: 0.45, dampingFraction: 0.55)
        /// radial 메뉴 wedge select / ringSize 즉시 반영
        static let select   = Animation.spring(response: 0.18, dampingFraction: 0.75)
        /// 일반 spring (legacy 0.3/0.7 호출부)
        static let shrink   = Animation.spring(response: 0.30, dampingFraction: 0.70)

        // Ease (페이드/상태 전이)
        /// radial menu marking-mode reveal
        static let easeMicro  = Animation.easeOut(duration: 0.12)
        /// arc 활성 강조 전환, 중앙 컨텍스트 변경
        static let easeShort  = Animation.easeOut(duration: 0.15)
        /// anchored line·키스트로크 페이드, dragVelocity 복귀
        static let easeMedium = Animation.easeOut(duration: 0.30)
        /// 스포트라이트·돋보기 ON/OFF 토글 (이 앱의 모션 상한)
        static let easeLong   = Animation.easeInOut(duration: 0.35)

        // Pure values — withAnimation 외 stateful onAppear에서 직접 duration이 필요할 때
        static let easeMicroDuration: Double = 0.12
        static let easeShortDuration: Double = 0.15
        static let easeMediumDuration: Double = 0.30
        static let easeLongDuration: Double = 0.35
    }

    // MARK: ClickPress — 커서 링 눌림 표현 (mouse-up 클릭 효과 모드)

    /// "버튼 뗄 때 표시"(`clickEffectOnRelease`)일 때, press를 **커서 링 자체**로 표현한다.
    /// 별도 후광 뷰가 아니라 커서 링을 변형시킨다 (2026-07-26 매체 전환 — 이전 후광 토큰
    /// `startScale`/`pressHoldScale`/`holdScale`/`opacity`는 매체가 사라져 제거).
    ///
    /// 표현 방식은 `CursorSettings.ClickReleaseStyle`로 **배타 택일**한다:
    ///
    ///   [scale] press: 링을 수축 배율(<1)로 **수축**시켜 유지 → release: 확장 배율(>1)로 확장 pulse 후 1.0 복귀.
    ///   [tilt]  press: 링을 좌우/상하 `Tokens.Tilt.pressSwing`로 **기울여 열고** 유지 → release: 0°로 **닫으며** 복귀.
    ///   drag/취소(공통): 확장·스윙 없이 조용히 rest(scale 1.0 / tilt 0°)로 복귀.
    ///
    /// scale 배율은 `ringClickScale`, tilt 각도는 `ringClickTiltX`(상하)/`ringClickTiltY`(좌우) 채널에 실린다 —
    /// scale과 tilt는 배타라 한 press에 하나만 rest에서 벗어난다. **여닫이 각도는 tilt vocabulary라
    /// `Tokens.Tilt.pressSwing`에 산다**(warp과 같은 rotation3DEffect 각도 — perspective·activationEpsilon
    /// 공유). ClickPress에는 scale 채널 값만 둔다.
    /// 모션은 재사용: 열림·수축·닫힘 `Motion.drag`(물리, 변형이 보이는 속도 — tilt는 열림/닫힘 대칭),
    /// scale 확장 pulse `Motion.bounce`+`Motion.returnTo`(드래그 snap-back과 동일 패턴),
    /// 취소 `Motion.easeMedium`(상태 전이). 새 모션 토큰 없음.
    ///
    /// **강도 조절(0.5 앵커 piecewise):** scale 스타일의 수축 깊이·확대 정점은 고정값이 아니라 사용자 강도
    /// (0~1, `clickReleaseScaleIntensity`)로 조절된다. 하나의 강도가 두 배율을 함께 비례 조정한다. 매핑은
    /// **선형이 아니라 강도 0.5를 고정 앵커로 하는 piecewise 선형**이다 — 범위를 넓혀도 0.5가 항상 legacy
    /// (수축 0.85 / 확대 1.12)에 고정되도록. 아래 3점(Min/Anchor/Max)이 강도 [0, 0.5, 1]에 대응하고,
    /// 순수함수 `CursorRuntimeState.scaleTargets(intensity:)`가 [0,0.5]·[0.5,1] 두 구간을 각각 보간한다.
    /// 기본 강도(`scaleIntensityDefault` 0.5)는 앵커라 기본 동작이 이전과 정확히 동일하다.
    ///
    /// **naming = 값 순서(intensity 순서 아님):** press는 강도↑이면 배율↓(더 수축)이라 `pressScaleMin`(0.60)이
    /// 강한 끝(강도 1), `pressScaleMax`(0.95)가 약한 끝(강도 0)이다. release는 반대로 `releaseScaleMax`(1.30)가
    /// 강한 끝(강도 1). Anchor(0.85 / 1.12)는 두 구간 모두의 강도 0.5 지점. 항상 press<1, release>1.
    enum ClickPress {
        /// [scale] 수축 배율 3점 — 강도 1(강, 가장 깊게 수축)의 `Min`, 강도 0.5(앵커=legacy)의 `Anchor`,
        /// 강도 0(약, 가장 얕게)의 `Max`. 셋 다 <1이라 어느 강도든 "눌린" 상태가 유지된다. Min이 넓혀진
        /// 강한 끝(0.60, 더 깊은 수축)이고 Anchor(0.85)는 5회차 legacy를 앵커로 고정한다.
        static let pressScaleMin: CGFloat = 0.60
        static let pressScaleAnchor: CGFloat = 0.85
        static let pressScaleMax: CGFloat = 0.95
        /// [scale] 뗄 때 확장 pulse 정점 배율 3점 — 강도 0(약)의 `Min`, 강도 0.5(앵커=legacy)의 `Anchor`,
        /// 강도 1(강, 가장 크게 확장)의 `Max`. 셋 다 >1. Max가 넓혀진 강한 끝(1.30, 더 큰 확대)이고
        /// Anchor(1.12)는 legacy releaseScale = 드래그 snap-back(endDrag) 확장 정점 리터럴 1.12와 값이 일치한다
        /// (같은 "손 놓으면 링이 잠깐 확장" 물리 — ClickPress Rule 참조).
        static let releaseScaleMin: CGFloat = 1.06
        static let releaseScaleAnchor: CGFloat = 1.12
        static let releaseScaleMax: CGFloat = 1.30
        /// [scale] 강도 슬라이더 기본 지점(0~1). 0.5는 piecewise 앵커라 정확히 (0.85/1.12)=legacy가 산출된다.
        static let scaleIntensityDefault: Double = 0.5
    }

    // MARK: Radial — radial menu 거리 스케일

    enum Radial {
        /// dead zone — 안쪽이면 nil (cancel). 중심 컨텍스트 라벨 공간.
        static let deadRadius: CGFloat = 50
        /// 메인 영역 바깥 경계 — 여기까지 sector 자유 회전. 메인은 아이콘만이라 폭을 좁게(반경 압축).
        static let mainOuter: CGFloat = 102
        /// 서브 영역 바깥 경계 — sector lock 활성 (2번째 ring, sub 값). 메인이 좁아진 만큼 폭을 넉넉히.
        static let subOuter: CGFloat = 174
        /// 서브-서브 영역 바깥 경계 — branch sub 선택 후 더 drag하면 자식 값이 펼쳐지는 3번째 ring
        static let subSubOuter: CGFloat = 236
        /// 떼었을 때 이 이상 끌어야 액션 발화 (오발 방지)
        static let releaseSafety: CGFloat = 80
        /// 화면 가장자리에서 중심까지 최소 거리 (메뉴 잘림 방지)
        static let edgeClamp: CGFloat = 256
        /// 캔버스 전체 크기 (subSubOuter*2 + padding)
        static var canvasSize: CGFloat { subSubOuter * 2 + 40 }
        /// 좌클릭 hold로 라디얼 메뉴 열리는 시간 임계 — 일반 클릭과 구분되는 최소 시간
        static let longPressDuration: TimeInterval = 0.5
        /// hold 중 허용되는 cursor 이동 거리 — 초과 시 드래그로 간주, long-press cancel.
        /// 값은 `Interaction.dragDeadband`와 단일 출처를 공유한다(같은 물리 임계값 — 아래 참고).
        static let longPressDeadband: CGFloat = Interaction.dragDeadband
        /// 항목 위에 머무른(dwell) 지 이 시간이 지나면 하단에 설명 표시. 선택이 바뀌면 리셋.
        static let dwellDelay: TimeInterval = 0.6

        // 라벨 폭 — 영어 등 한글보다 긴 번역이 wedge를 벗어나지 않도록 wrap/축소시키는 최대 폭.
        // 초과하면 2줄 wrap + minimumScaleFactor로 축소 (labelScale).
        /// 메인 sector 라벨 최대 폭 (r=100, 45° wedge 안)
        static let mainLabelWidth: CGFloat = 88
        /// 서브 항목 라벨 최대 폭 (r=190 부채꼴, 인접 항목 겹침 방지)
        static let subLabelWidth: CGFloat = 84
        /// 서브-서브 항목 라벨 최대 폭 (3번째 ring 부채꼴)
        static let subSubLabelWidth: CGFloat = 76
        /// 중심 컨텍스트 라벨 최대 폭 (dead zone 지름 100pt 안)
        static let centerLabelWidth: CGFloat = 92
        /// dwell 설명 캡슐 최대 폭 — 한 줄 설명이 2~3줄로 wrap되되 메뉴 밖 화면을 넘지 않게.
        static let descWidth: CGFloat = 260
        /// 라벨이 폭을 넘을 때 허용하는 최소 축소 배율
        static let labelScale: CGFloat = 0.65

        // MARK: 강조색 — ringColor를 따르지 않는다 (고정 모노크롬)

        /// 라디얼 wedge 강조색. **ringColor와 무관하게 흰색 고정.**
        ///
        /// "모든 강조 색은 ringColor follow" 정책은 클릭 ripple·드래그·트레일 같은 **커서 효과**를
        /// 위한 것이다. 라디얼 메뉴는 UI 크롬이고, 크롬까지 사용자 색으로 물들이면 노랑·흰색·시안을
        /// 고른 순간 밝은 wedge 위에 흰 라벨이 얹혀 읽을 수 없게 된다. macOS 메뉴도 사용자
        /// 강조색을 따라 온통 물들지 않는다.
        static let accent = Color.white

        /// wedge 상태별 강조 tint. **어두운 바탕(`Surface.subtle`/`mainIdle`) 위에 얹는다** —
        /// 바탕 없이 반투명 tint만 그리면 흰 문서 위에서 옅어져 라벨이 묻힌다.
        ///
        ///   idle    : 바탕만 (어두움)            → 흰 라벨
        ///   branch  : + white 0.18 (어두움 유지) → 흰 라벨
        ///   current : + white 0.55 (밝아짐)      → **검정 라벨**
        ///   selected: + white 0.92 (거의 흼)     → **검정 라벨**
        ///
        /// 밝아지는 두 상태(current/selected)는 라벨을 뒤집어 대비를 확보한다. 강조색이 고정이라
        /// 뒤집는 조건도 고정 — `needsDarkText` 같은 런타임 판정이 필요 없다.
        enum Tint {
            /// hover/선택 중인 wedge — 가장 밝다.
            static let selected: Double = 0.92
            /// 현재 설정값인 wedge (선택 안 했어도 "지금 이거"를 알림).
            static let current: Double = 0.55
            /// branch sub — 펼칠 수 있음을 암시. 어두움을 유지해 흰 라벨을 쓴다.
            static let branch: Double = 0.18
        }

        /// tint가 밝은 wedge(current/selected)에 얹는 라벨 색. 흰 라벨은 여기서 보이지 않는다.
        static let labelOnLight = Color.black.opacity(0.88)
    }

    // MARK: Interaction — 클릭/드래그 등 포인터 제스처 판정 임계값 (시각값이 아닌 입력 임계)

    enum Interaction {
        /// press↔release 이동이 이 값 이하면 "제자리 클릭", 초과면 "드래그"로 본다.
        /// 라디얼 long-press cancel(`Radial.longPressDeadband`)과 mouse-up 클릭 효과의
        /// 클릭/드래그 구분이 같은 물리 임계값이라 단일 출처로 공유한다. 두 용도의 민감도를
        /// 나중에 분리해야 하면 그때 별도 토큰으로 쪼갠다(현재는 의도된 결합).
        static let dragDeadband: CGFloat = 5
    }

    // MARK: Radius — corner radius 스케일

    enum Radius {
        /// inline pill (드래그 각도/거리)
        static let sm: CGFloat = 4
        /// 작은 panel (인스펙터)
        static let md: CGFloat = 8
        /// 키스트로크 / 카드 (Capsule 대체)
        static let lg: CGFloat = 12
        /// 키스트로크 큰 카드 (현 기본값)
        static let xl: CGFloat = 16
    }

    // MARK: Spacing — base unit 4pt

    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    // MARK: Drawing — ⌃⌥D 그리기 도형 (펜·직선·화살표)

    enum Drawing {
        /// 기본 stroke 두께 — 발표 시 시청자 가시성 + 너무 굵지 않은 균형. [/] 키 조절 baseline.
        static let lineWidth: CGFloat = 4
        /// 두께 조절 단계 — [ ] 키로 순환. 5단계로 충분.
        static let lineWidthSteps: [CGFloat] = [2, 4, 6, 10, 14]
        /// 화살표 머리(arrowhead) 양 변 길이
        static let arrowHeadLength: CGFloat = 16
        /// 화살표 머리 양 변이 shaft에서 벌어지는 각도 (라디안). 30° = 일반적인 가독성 균형
        static let arrowHeadAngle: CGFloat = .pi / 6
        /// 형광펜 stroke 두께 — 영역 강조용. 일반 stroke의 6~7배.
        static let highlighterWidth: CGFloat = 25
        /// 형광펜 alpha — 본문이 비치는 투명도. accent color * 0.35.
        static let highlighterOpacity: Double = 0.35
        /// 번호 뱃지 원 반지름 (직경 32pt).
        static let badgeRadius: CGFloat = 16
        /// 번호 뱃지 외곽선 두께
        static let badgeBorderWidth: CGFloat = 2
        /// 번호 뱃지 텍스트 크기
        static let badgeFontSize: CGFloat = 14

        // MARK: Toolbar — 그리기 모드 좌측 하단 도구바 (v0.7.0)
        enum Toolbar {
            /// 외곽 padding (좌우/상하)
            static let padding: CGFloat = 16
            /// 모서리 radius
            static let cornerRadius: CGFloat = 14
            /// Divider 두께 / opacity
            static let dividerHeight: CGFloat = 48
            static let dividerOpacity: Double = 0.2
            /// 외곽 border opacity
            static let borderOpacity: Double = 0.18
            /// 도구 icon 원 지름 + glyph 크기 (primary visual weight)
            static let toolCircle: CGFloat = 36
            static let toolGlyph: CGFloat = 17
            /// 도구 라벨 / modifier hint 크기
            static let toolLabelSize: CGFloat = 12
            static let toolModifierSize: CGFloat = 10
            /// 두께/색 섹션 라벨 크기 (secondary)
            static let sectionLabelSize: CGFloat = 11
            static let sectionHintSize: CGFloat = 9
            /// Cheat sheet 크기 (tertiary)
            static let cheatSize: CGFloat = 9
            /// 색 dot 지름 + 클릭 영역 (둘 다 짝수 → selection ring 중심선 픽셀 정렬)
            static let colorDot: CGFloat = 16
            static let colorHitArea: CGFloat = 24
            /// 두께 dot 클릭 영역 (실제 dot 크기는 width 비례 4~12pt)
            static let thicknessHitArea: CGFloat = 24
            /// Drag handle dot 크기 / 간격
            static let dragHandleDot: CGFloat = 3
            static let dragHandleDotSpacing: CGFloat = 4
            /// 반응형 임계 — screen 너비 미만이면 cheat sheet 숨김
            static let cheatSheetHideBelow: CGFloat = 1200
            /// 첫 N회 drawing mode 켤 때 onboarding capsule 표시 (B redesign 후 정보량 늘어 5회)
            static let onboardingShowCount: Int = 5
            /// Onboarding capsule 표시 지속 시간 (초). 정보량 늘어 6초.
            static let onboardingDuration: TimeInterval = 6.0
            /// 선택 표시 ring 두께 — 도구/색/두께 모두 통일 (modern consistency).
            static let selectionRingWidth: CGFloat = 2.0
            /// 도구 그룹과 두께/색 그룹 사이 간격 — divider 대신 spacing으로 group 분리 (Sketch/Figma 패턴).
            static let groupSpacing: CGFloat = 18
        }
    }

    // MARK: Text — 시스템 폰트 역할별 토큰

    enum Text {
        /// radial menu 메인 sector 라벨용 큰 icon glyph
        static let icon       = Font.system(size: 28)
        /// 중앙 컨텍스트 icon (sector 활성 시)
        static let iconCenter = Font.system(size: 22)
        /// radial menu 메인 라벨, 키스트로크 메인
        static let label      = Font.system(size: 13, weight: .semibold)
        /// 중앙 컨텍스트 sector 라벨
        static let labelTiny  = Font.system(size: 9, weight: .semibold)
        /// radial menu sub item, 중앙 컨텍스트 현재값
        static let caption    = Font.system(size: 11, weight: .medium)
        /// radial menu 메인 wedge 안 라벨 (icon 아래)
        static let captionSmall = Font.system(size: 10, weight: .semibold)
        /// 헬프 텍스트
        static let hint       = Font.system(size: 10, weight: .medium)
        /// 인스펙터 좌표
        static let mono       = Font.system(size: 11, weight: .semibold, design: .monospaced)
    }
}
