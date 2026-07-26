# Design System — Cluxo

화면 위에서 커서를 강조하는 macOS 오버레이의 시각·모션 토큰. 모든 UI 효과(링·클릭·드래그·스포트라이트·돋보기·radial menu·키스트로크·드래그 각도/거리·인스펙터)는 이 문서의 토큰을 따른다. 토큰 외 값을 하드코딩하지 말 것 — 시각 일관성을 깨뜨린다.

## Product Context
- **What this is:** 화면 위 커서 위치를 시각적으로 강조하는 macOS 메뉴바 전용 오버레이 앱(LSUIElement).
- **Who it's for:** 화면 녹화·발표·페어 프로그래밍·스크린캐스트 제작자. 시청자가 "지금 어디 보고 있어야 하는지" 한 번에 알게 해주는 게 본질.
- **Space:** Cursorcerer, Mousecape, Highlightr 류의 cursor highlight 카테고리. 대부분 단순 노란 원으로 끝남.
- **Project type:** macOS 시스템 유틸리티 / 오버레이.

## 기억해야 할 한 가지 (Memorable Thing)

> **"잃어버릴 수 없는 커서, 흩어지지 않는 강조."**

모든 효과는 이 한 줄을 위해 존재한다 — 발표자가 "여기" 가리키면 시청자가 "거기"를 본다. 효과는 **이벤트를 구두점처럼 찍어주는 역할**이며, 산만하면 본질이 깨진다. 화려한 것보다 **확신 있는 한 박자**가 핵심.

## Aesthetic Direction
- **Direction:** Confident Highlighter — 무대 조명처럼 단호하게 비춘다. 장식 X, 트랜지션 짧고 명료.
- **Decoration level:** minimal — **다색·rainbow 그라데이션과 블러 장식 금지.** 강조는 색의 채도와 명료한 모션으로만. 단, **단색(링 색) 알파 페이드 채움은 허용**한다 — 색을 섞지 않고 한 색의 투명도만 낮추는 것은 장식이 아니라 이미 승인된 Glow와 같은 vocabulary다(2026-07-26 gradient 채움 스타일 승인, 아래 "Ring Fill" 참조).
- **Mood:** 도구처럼 단정 · 인터랙션 순간엔 확실한 피드백 · 그 외엔 시각적으로 거의 없는 듯.
- **Anti-pattern:**
  - **다색** 그라데이션(보라색 그라데이션 등)·rainbow shimmer·sparkle particle 금지 — **여러 색을 섞는** 장식이 대상이다(단색 알파 페이드는 해당 없음)
  - 효과가 1초 넘게 머무르면 안 됨 (radial menu·anchored line·spotlight·magnifier 제외 — 사용자 호출형)
  - 동시 표시 효과 3개 초과 금지 (시각 혼잡)

## Color

### Ring Palette (사용자 선택)
링 색상은 7종 + custom. 모두 채도 높고 어두운 배경(스포트라이트 0.78 알파)에서도 살아남는다.

| Token | Hex / RGB | Swift |
|---|---|---|
| `ring.yellow` | `Color.yellow` | `.yellow` |
| `ring.red` | `(1.0, 0.3, 0.3)` | `Color(red: 1, green: 0.3, blue: 0.3)` |
| `ring.blue` | `(0.3, 0.6, 1.0)` | `Color(red: 0.3, green: 0.6, blue: 1)` |
| `ring.green` | `(0.3, 1.0, 0.5)` | `Color(red: 0.3, green: 1, blue: 0.5)` |
| `ring.white` | `Color.white` | `.white` |
| `ring.cyan` | `(0.0, 0.9, 1.0)` | `Color(red: 0, green: 0.9, blue: 1)` |
| `ring.purple` | `(0.8, 0.3, 1.0)` | `Color(red: 0.8, green: 0.3, blue: 1)` |
| `ring.custom` | 사용자 정의 | `settings.customRingColor` |

**Color Rule — Active vs Passive:**
- **Active/Intentional 효과** (드래그 glow, 더블 클릭, idle pulse, magnifier border, trail, anchored line) → **ringColor follow**. 사용자가 색을 정하면 의도적 효과는 모두 그 색.
- **Passive/Frequent 효과** (좌클릭 single ripple) → 흰색(neutral). 가장 빈번한 액션이므로 ringColor와 시각적으로 경쟁하면 안 된다.
- **Semantic 효과** (우클릭 ripple) → 오렌지 기본. 사용자가 `rightClickUsesRingColor` ON 시 ringColor로 전환.

효과 추가 시 이 분류부터 결정. "이 효과는 사용자 의도의 강조인가, 백그라운드 피드백인가?"

**Rule — 이 정책은 커서 *효과*에만 적용된다. UI *크롬*은 따르지 않는다.**
크롬까지 사용자 색으로 물들이면 밝은 색(노랑·흰색·시안)을 고른 순간 라벨이 안 보인다. 예외 2곳:
- **radial menu** → `Tokens.Radial.accent` 흰색 고정 (아래 "Radial Accent")
- **그리기 모드** → `settings.drawingColor` 독립 (아래 "Drawing → 색"). 링은 발표 내내 시각 앵커로 고정돼야 한다.

### Surface (오버레이 배경)
| Token | Value | 용도 | 텍스트 얹힘 |
|---|---|---|---|
| `surface.dim` | `black.opacity(0.78)` | 스포트라이트 dim 영역 | — |
| `surface.panel` | `black.opacity(0.85)` | 키스트로크 알림 · dwell 설명 캡슐 · 드래그 방향 화살표 · 드래그 각도/거리 인스펙터 | ✓ |
| `surface.subtle` | `black.opacity(0.85)` | radial sub wedge 비활성 배경 | ✓ |
| `surface.veil` | `black.opacity(0.78)` | radial 중앙 컨텍스트 capsule · dead zone | ✓ |
| `surface.mainIdle` | `black.opacity(0.78)` | radial 메인 wedge 비활성 배경 (아이콘만) | — |

**Rule — 텍스트를 얹는 surface는 `0.78` 이상.** 불투명도는 스타일이 아니라 **가독성 장치**다.
이 패널들은 임의의 바탕화면 위에 뜬다 — 뒤에 문서·코드처럼 글씨가 있으면 회색으로 비쳐 메뉴
라벨과 섞인다. 검정 α로 덮으면 뒷배경의 명도 범위가 `[0, 1-α]`로 **압축**되므로, α를 올리는 건
대비를 높이는 동시에 뒷글씨를 눌러 없앤다:

```
α=0.55 → 뒷글씨가 [0, 0.45] 범위로 비침 — 중간 회색, 또렷이 읽힘 (라벨과 경쟁)  ❌
α=0.85 → 뒷글씨가 [0, 0.15] 범위로 압축 — 거의 검정, 사실상 사라짐              ✓
```

그 아래로 내리려면 blur 백드롭이 필요하다 (미검증 — 투명 오버레이 윈도우에서 SwiftUI Material이
behind-window blur로 뜨는지 확인해야 한다).

### Radial Accent (라디얼 메뉴 강조색)

**Rule — 라디얼 메뉴는 `ringColor`를 따르지 않는다.** 강조색은 `Tokens.Radial.accent` = **흰색 고정**.

"모든 강조 색은 ringColor follow"(2026-05-30)는 클릭 ripple·드래그·트레일 같은 **커서 효과**를 위한 정책이다. 라디얼 메뉴는 UI **크롬**이고, 크롬까지 사용자 색으로 물들이면 노랑·흰색·시안을 고른 순간 밝은 wedge 위에 흰 라벨이 얹혀 읽을 수 없게 된다. macOS 메뉴도 사용자 강조색을 따라 온통 물들지 않는다.

wedge는 **어두운 바탕을 먼저 깔고 그 위에 상태 tint를 얹는다.** 바탕 없이 반투명 tint만 그리면 흰 문서 위에서 옅어져 라벨이 묻힌다 — 바탕화면과 무관한 대비를 보장하기 위함이다.

| 상태 | tint (흰색 α) | 최종 명도 | 라벨 |
|---|---|---|---|
| leaf | `0` | 어두움 | 흰색 |
| branch | `0.18` | 어두움 유지 | 흰색 |
| current (현재 설정값) | `0.55` | 밝아짐 | **검정** |
| selected (hover) | `0.92` | 거의 흼 | **검정** |

```
       바탕 (Surface.subtle, black 0.85)     ← 바탕화면 차단
     + 상태 tint (Tokens.Radial.accent × α)  ← 흰색, 고정
     ─────────────────────────────────────
       밝아지면 라벨을 검정으로 뒤집는다
```

강조색이 고정이라 뒤집는 조건도 고정이다 — `needsDarkText` 같은 런타임 판정이 필요 없다. 판정은 순수 함수 `RadialMenuView.subTint` / `labelColor`로 분리해 unit test.

### Radial 라이브 프리뷰 (메뉴 중에도 효과가 보여야 한다)

라디얼은 **커서 효과의 설정을 바꾸는 UI**다. 값을 고르는 즉시 결과가 보여야 고를 수 있다. 그런데 두 가지가 그걸 막고 있었다.

**1. z-order — 메뉴가 효과를 덮는다.**

`ZStack`에서 라디얼이 효과들보다 **뒤에** 그려져 위를 덮는다. wedge 배경이 검정 0.85라 밑에 깔린 효과는 15%만 통과해 사실상 안 보인다.

**Rule — 라디얼이 바꾸는 효과 중, 메뉴를 가리지 않는 것만 위로 올린다** (`OverlayContentView.radialPreviewZ`).

| 레이어 | 올림? | 이유 |
|---|---|---|
| 커서 링 | ✓ | 외곽선이라 메뉴 라벨을 가리지 않는다 |
| 좌표 라벨 (인스펙터) | ✓ | 작은 텍스트 |
| 트레일 · 코멧 | ✓ | 가는 선 |
| 돋보기 | ✗ | 200~320pt **불투명 패널** — 올리면 조작 중인 메뉴를 통째로 가린다 |
| 스포트라이트 | ✗ | 전체 화면 dim — 메뉴 바깥에서 이미 보인다 |
| 각도 라벨 | ✗ | 드래그 중에만 뜨는데 라디얼 중엔 드래그가 안 된다 |

커서 링이 메뉴 위로 올라오면서, 메뉴 중 커서 위치를 알리던 **14pt 흰 ring은 제거**했다(`stroke.cursor` 토큰 폐기). 그건 메인 링이 메뉴에 가려 안 보이던 시절의 대체 단서였다 — 이제 링이 그 역할을 하고, 둘을 함께 두면 링 안에 작은 원이 겹쳐 산만하다.

**2. idle — 시간이 지나면 링이 변한다.**

항목을 읽거나 고르려면 커서를 멈추게 되는데, 그때 idle이 발동하면 링이 페이드 아웃되고(`isCursorVisible=false`) 글로우가 세지고(1.7) 펄스까지 튄다. **변경 결과를 보려는 바로 그 순간에 링이 변한다.** 두 겹으로 막는다:

1. 메뉴가 떠 있는 동안 idle 스케줄 자체를 억제 (`AppDelegate.scheduleIdleAndGlow`가 `isRadialMenuActive`면 조기 반환)
2. 메뉴가 **열리는 순간**의 잔여 idle 상태를 청소 (`CursorRuntimeState.restoreRingForRadialMenu` — 이미 페이드/글로우 과장된 채로 열릴 수 있다. 억제만으론 부족하다 — 이미 꺼진 링을 켜주진 않는다)

닫히면 `AppDelegate`가 `$isRadialMenuActive` 구독으로 idle 타이머를 재개한다 — ESC로 닫고 손을 떼면 마우스 이동이 없어 스케줄을 다시 걸 계기가 없기 때문이다.

### Sub Wedge State (radial menu)
사용자 의도(hover)와 현재 상태(active)를 같은 채널(바탕색 fill)로 표현 — 텍스트 weight/opacity는 위계가 약하고 hover와 분리됨.

모든 wedge는 `Tokens.Surface.subtle` 바탕 위에 흰색 tint(`radial.tint.*`)를 얹는다. 위 "Radial Accent" 참고.

| State | Tint (흰색 α) | 라벨 | 의미 |
|---|---|---|---|
| `sub.hover` | `0.92` (`tint.selected`) | **검정** | 지금 떼면 실행 — 사용자 의도 |
| `sub.current` | `0.55` (`tint.current`) | **검정** | 현재 설정값 / 활성 토글 |
| `sub.branch` | `0.18` (`tint.branch`) | 흰색 | branch(자식 펼침 가능) — leaf와 구분, 바깥 방향 chevron 동반 |
| `sub.inactive` | `0` | 흰색 | leaf 기본(바탕만) |

**우선순위:** hover(0.92) > current(0.55) > branch(0.18) > leaf(0). 순수 함수 `RadialMenuView.subTint`가 단일 source.

**계층 시각 구분(sector / branch / leaf):**
- **sector**(1단계): SF Symbol 아이콘 (라벨은 중심)
- **branch**(펼쳐짐): 옅은 tint 배경 + 바깥(subSub 방향) chevron
- **leaf**(값): 바탕만, 텍스트만

**Rule:** 텍스트는 일관 `.semibold`. 색은 **tint 밝기에 따라 흰색/검정으로 뒤집는다**(`RadialMenuView.labelColor`) — 밝아진 wedge에 흰 글씨를 두면 안 보인다. 상태 구분은 바탕 tint로.

### Outline / Stroke
| Token | Value | 용도 |
|---|---|---|
| `stroke.guide` | `Color.white.opacity(0.30)` | 비활성 wedge/arc 윤곽선 — 존재만 알린다 |
| `radial.accent` | `Color.white` | 활성 sector arc·wedge tint — **ringColor를 따르지 않는다**(위 "Radial Accent") |
| `radial.labelOnLight` | `Color.black.opacity(0.88)` | 밝은 tint(current/selected) 위 라벨 — 흰 글씨는 여기서 안 보인다 |
| `stroke.highlight` | `Color.white.opacity(0.85)` | 활성 sub item 텍스트 |
| `stroke.muted` | `Color.white.opacity(0.55)` | 비활성 sub item 텍스트 |

## Typography

macOS 시스템 폰트(SF Pro Text/Display)만 사용 — 외부 폰트 금지. 모든 텍스트는 오버레이 위에서 1초 미만으로 표시되므로 가독성이 절대적.

| Token | Swift | 용도 |
|---|---|---|
| `text.label` | `.system(size: 13, weight: .semibold)` | radial menu 중심 컨텍스트 sector 라벨, 키스트로크 (메인 wedge는 아이콘만) |
| `text.body` | `.system(size: 12, weight: .medium)` | 중앙 컨텍스트, 인스펙터 좌표 |
| `text.caption` | `.system(size: 11, weight: .medium)` | radial sub item 라벨 |
| `text.hint` | `.system(size: 10, weight: .medium)` | radial menu help line |
| `text.mono` | `.system(size: 12, weight: .medium, design: .monospaced)` | 드래그 각도/거리/속도 — 숫자가 떨림 없이 갱신돼야 함 |

**Rule:** 숫자 표시는 무조건 `.monospacedDigit()` 또는 `design: .monospaced`. 60Hz로 갱신되는 좌표·각도·거리에서 글자가 흔들리면 산만함.

## Spacing

base unit 4pt — macOS HIG와 정렬.

| Token | Value |
|---|---|
| `space.xs` | 4 |
| `space.sm` | 8 |
| `space.md` | 12 |
| `space.lg` | 16 |
| `space.xl` | 24 |
| `space.2xl` | 32 |

### Radial Menu 전용 거리
radial menu는 거리(distance)로 의도를 표현하는 컴포넌트라 별도 스케일 사용.

메인 wedge는 SF Symbol 아이콘만 표시(라벨은 중심 컨텍스트로) → 메인 영역을 좁혀 2단계(subSub) ring을 추가해도 전체 반경을 작게 유지.

| Token | Value | 의미 |
|---|---|---|
| `radial.deadRadius` | 50 | dead zone — 중심. 안쪽이면 선택 없음(✕ 닫기). 중심 컨텍스트 라벨 공간 |
| `radial.mainOuter` | 102 | 메인 영역 바깥 — 아이콘만이라 좁게. 여기까지 sector 자유 회전 |
| `radial.subOuter` | 174 | 서브 영역 바깥 — sector lock, sub 값 (2번째 ring) |
| `radial.subSubOuter` | 236 | 서브-서브 바깥 — branch sub를 더 drag하면 자식 값이 펼쳐지는 3번째 ring |
| `radial.edgeClamp` | 256 | 메뉴 열 때 화면 가장자리에서 중심까지 최소 거리 (잘림 방지). 잡아끌기 이동은 clamp 없이 모니터 union 안에서 자유 |
| `radial.releaseSafety` | 80 | (현재 미사용 — 인터랙션이 클릭 기반으로 바뀌며 보류) |
| `radial.dwellDelay` | 0.6s | 항목 위에 머무른 지 이 시간이 지나면 하단에 설명 캡슐 표시. 선택(sector/sub/subSub)이 바뀌면 즉시 숨기고 타이머 리셋 |
| `radial.descWidth` | 260 | dwell 설명 캡슐 최대 폭 (2~3줄 wrap) |

**Fan span (sub/subSub 부채꼴 각도):** 항목 수가 아니라 **라벨 내용 폭**에 맞춰 계산(`RadialMenuItem.contentSpan`, 50°~150°). 긴 라벨("매우 크게"/"Extra Large")이면 적은 개수라도 넓혀 라벨 겹침 방지. 렌더(`subSpan`)와 hit-test(`RadialHitTest.fanSpan` 주입)가 같은 함수를 써 항상 일치.

## Layout

- **Cursor ring (Active):** `frame(width: ringSize, height: ringSize)`, `stroke.accent` lineWidth는 ringSize에 비례 (보통 ringSize × 0.06)
- **Cursor ring (radial menu hover):** `14pt`, `stroke.cursor`, lineWidth 1.5
- **Radial wedge (sector):** PieWedge donut, inner=`deadRadius`, outer=`mainOuter`. SF Symbol 아이콘만 — 라벨은 중심 컨텍스트에 표시.
- **Radial sub wedge:** inner=`mainOuter`, outer=`subOuter`. 값/카테고리 텍스트. branch는 accent tint(`sub.branch`) + 바깥 chevron.
- **Radial subSub wedge:** inner=`subOuter`, outer=`subSubOuter`. branch sub를 더 바깥으로 drag하면 자식 값이 펼쳐지는 2단계.
- **Radial arc (가이드):** 활성 sector outer edge에 3.0pt accent stroke. 비활성 sub 영역·외곽 가이드 원은 미리 그리지 않음(메뉴 열 때 sub는 sector 선택 시에만 등장).
- **중심 컨텍스트:** dead zone에 `surface.veil` 원 배경(흰 배경에서도 흰 라벨이 보이게) + sector 라벨(13pt) + 선택된 sub/subSub 값.
- **Dwell 설명(도움말):** 한 항목 위에 `radial.dwellDelay`만큼 머무르면 메뉴 외곽 아래(`subOuter + 18`)에 `surface.veil` 캡슐(radius.lg, `text.hint`)로 설명 한 줄. 폴백 순서 leaf→branch→sector(자식 desc 없으면 상위) — 색/숫자 leaf처럼 자명한 항목은 상위 sector 설명을 보여준다. 선택이 바뀌면 사라지고, 첫 5회 help line과 자리 공유라 설명 표시 중엔 help를 양보.
- **등장/퇴장:** 메인 wedge가 12시→시계방향으로 순차(scale 0.85→1 + fade), 닫을 땐 역순. 외곽 가이드 원은 wedge가 다 등장한 뒤 마지막에. sub/subSub fan도 선택 시 같은 방식으로 순차.
- **잡아끌기 이동:** 메뉴 활성 중 좌클릭 drag로 중심 이동(deadband 초과 시 drag, 이하 제자리는 실행/닫기). clamp 없이 모니터 union 안에서 자유 — 인접 모니터로 넘어가되 모니터 없는 방향은 거부.
- **선택 영역 이탈:** leaf sub를 sub 영역 너머로, 또는 branch의 subSub를 마지막 ring 너머로 끌면 닫기(✕)로 — 마지막 확장 영역을 벗어나면 닫힘(일관).
- **접근성 fallback:** 라디얼은 포인팅 제스처(커서 위치/drag 기반)라 키보드·VoiceOver를 직접 지원하지 않는다. 하지만 라디얼이 노출하는 모든 설정은 **환경설정 창(키보드 완전 접근)** 과 **전역 단축키**(⌃⌥1~7 색, ⌃⌥H 모양, 스포트라이트/돋보기/키스트로크 토글 등)로도 바꿀 수 있다 — 라디얼은 빠른 보조 경로이지 유일 경로가 아니다. 라디얼 자체의 키보드 nav는 TODOS.md에 deferred(라디얼 포인팅 철학과 fallback 존재 때문에 우선순위 낮음).
- **Keystroke overlay:** 화면 하단 중앙, `.regularMaterial` 배경, cornerRadius 12, padding 16
- **Inspector label:** 커서 우측 12pt offset, `.regularMaterial`, cornerRadius 6, padding 6×8

### Corner Radius
| Token | Value | 용도 |
|---|---|---|
| `radius.sm` | 4 | inline pill (드래그 각도/거리 capsule) |
| `radius.md` | 8 | 작은 panel (인스펙터) |
| `radius.lg` | 12 | 키스트로크·중앙 컨텍스트 (Capsule 사용 시 fully rounded) |

## Drawing (⌃⌥D, v0.6.0)

발표·스크린캐스트용 화면 annotation. ⌃⌥D 토글로 모드 ON, 마우스 드래그로 stroke. 모디파이어로 도구 결정 (drag start 시점, Sketch/Figma 컨벤션 차용).

### 도구 (7종, v0.7.0 확장)

| 도구 | 활성화 | shape data |
|---|---|---|
| 펜 | 드래그 (모디파이어 없음) | 모든 샘플 점 line join |
| 직선 | Shift+드래그 | [start, end] 두 점 |
| 화살표 | Opt+드래그 | [start, end] + ±30° head |
| 사각형 | **Cmd+드래그** | [start, end] outline rect |
| 타원 | **Cmd+Shift+드래그** | [start, end] outline ellipse |
| 형광펜 | **Cmd+Opt+드래그** | pen path × 25pt × opacity 0.35 |
| 번호 뱃지 | **Shift+Opt+클릭** | [point] + 자동 번호 (1,2,3...) |

**모디파이어 우선순위:** Shift+Opt = badge > Cmd+Opt = highlighter > Cmd+Shift = ellipse > Cmd = rectangle > Opt = arrow > Shift = line > 그 외 = pen.

### 토큰 (`Tokens.Drawing`)

| Token | Value | 의미 |
|---|---|---|
| `lineWidth` | 4pt | 기본 stroke 두께 — `[` `]` 키 조절 baseline |
| `lineWidthSteps` | [2, 4, 6, 10, 14] | `[` / `]` 두께 단계 (모드 활성 중) |
| `arrowHeadLength` | 16pt | 화살촉 양 변 길이 |
| `arrowHeadAngle` | π/6 (30°) | 화살촉 양 변 벌어짐 |
| `highlighterWidth` | 25pt | 형광펜 굵기 (일반 stroke의 6~7배) |
| `highlighterOpacity` | 0.35 | 형광펜 alpha — 본문 비치는 정도 |
| `badgeRadius` | 16pt | 번호 뱃지 원 반지름 (직경 32pt) |
| `badgeBorderWidth` | 2pt | 뱃지 외곽선 두께 (흰색 0.85) |
| `badgeFontSize` | 14pt | 뱃지 숫자 (`.bold`, 흰색) |

### 색

stroke 색은 `CursorSettings.effectiveDrawingColor` (**`drawingColor` — 링 색과 독립**) — startShape 시점에 캡처. 사용자가 stroke 도중 색 바꿔도 진행 중 도형은 원래 색 유지.

**Rule — 그리기 색은 커서 링 색을 건드리지 않는다.** 발표 중 annotation 색을 여러 번 바꿔도 커서 링은 한 색으로 고정돼 시각 앵커 역할을 유지한다. 그리기 모드 중의 모든 색 조작(툴바 dot, `⌃⌥1~7`, `⌃⌥C`)은 `drawingColor`로 간다. 라디얼 메뉴의 "링 색" sector는 라벨이 명시적이라 언제나 `ringColor`를 바꾼다.

툴바 강조색(선택된 도구·두께·색 dot)도 `drawingColor`를 따라 "지금 이 색으로 그린다"를 한눈에 보여준다.

### Cursor 인디케이터

그리기 모드 활성 시 cursor 옆에 `Image(systemName: "plus")` (size 14pt, weight .semibold, opacity 0.85, drop shadow). 사용자가 "지금 그리기 모드"임을 인지.

### Toolbar (좌측 하단 floating pill, v0.7.0)

그리기 모드 활성 중 cursor가 있는 screen의 좌측 하단에 vibrancy material (`.regularMaterial` + force dark) pill로 표시. 도구 7종 + 두께 + 색 + cheat sheet 통합 컨트롤.

**구조 (좌→우):**
1. Drag handle (2x2 dot grip) — 클릭+드래그로 toolbar 위치 이동 (persist)
2. 도구 7종 — modifier-driven preview + sticky 선택 (Sketch 패턴)
3. 두께 5단계 — 클릭 / 키보드 `[ / ]`
4. 색 7가지 — 클릭 / 키보드 ⌃⌥1~7 + ⌃⌥C 순환
5. Cheat sheet — `[ / ] 두께 · ⌃⌥1~7 색 · ⌃⌥C 순환 · ⌘Z 되돌리기 · ESC 닫기` (좁은 화면에선 숨김)

**Tokens (`Tokens.Drawing.Toolbar`):**

| Token | Value | 의미 |
|---|---|---|
| `padding` | 16pt | 외곽 padding |
| `cornerRadius` | 14pt | 모서리 |
| `dividerHeight` | 48pt · opacity 0.2 | 섹션 구분선 |
| `toolCircle` | 36pt · glyph 17pt | 도구 icon 원/SF Symbol (primary visual weight) |
| `colorDot` / `colorHitArea` | 16pt / 24pt | 색 dot / 클릭 영역 (짝수 → 중심선 픽셀 정렬) |
| `thicknessHitArea` | 24pt | 두께 dot 클릭 영역 (실제 dot은 두께 비례 4~12pt) |
| `dragHandleDot` / `Spacing` | 3pt / 4pt | 2x2 grip dot |
| `selectionRingWidth` | 2pt | active 도구·두께·색 외곽 ring 두께 |
| `cheatSheetHideBelow` | 1200pt | 반응형 임계 — screen 너비 미만이면 cheat sheet 숨김 |
| `onboardingShowCount` / `Duration` | 5회 / 6초 | First-time hint capsule |

**상태 표시 (도구) — Selection vs 색 채널 분리 (v0.7.0):**

| State | Visual | 의미 |
|---|---|---|
| Preview (active) | `white.opacity(0.18)` fill + `ringColor` 2pt 외곽 ring | 지금 드래그 시작하면 그려질 도구 (modifier 기반) |
| Sticky-only (selected ≠ active) | `white.opacity(0.08)` fill + `ringColor.opacity(0.45)` 1pt 옅은 ring | 모디파이어 떼면 복귀할 sticky 도구 |
| 비선택 | `white.opacity(0.08)` fill, ring 없음 | 클릭 가능 area 인지 위한 약한 fill만 |
| Glyph | 항상 `white` (ringColor 무관 고정) | luminance contrast 계산 불필요 |

**원칙:** 색은 외곽 ring(작은 면적)에만 적용. 배경·glyph는 ringColor 무관 고정 → 어떤 색을 골라도 도구 식별성·selection 명확성 동일 유지. ringColor가 흰색일 때 vibrancy material 위 흰 2pt ring + 0.18 fill 충분히 contrast.

**상태 표시 (두께):**
- dot fill: 비선택 `white.opacity(0.30)`, 선택 `white.opacity(0.85)` (grayscale 고정 — 두께 시각화 전용)
- 선택 시 외곽 `ringColor` 2pt ring (selection 표시 = 색 채널)

**상태 표시 (색·a11y):**

색 dot 7개에 단축키 번호 (1~7) overlay — 색맹 사용자가 색만으로 구분 못 해도 숫자로 식별 가능. 텍스트 색은 `Color.needsDarkText` (WCAG luminance `L = 0.299R + 0.587G + 0.114B > 0.6`) 기준: 밝은 dot(yellow/cyan/white)은 검정, 어두운 dot은 흰색.

**상태 표시 (선택 — 색 dot):**
- 선택된 색 dot: 외곽 2pt ring. `needsDarkText` 분기 — 밝은 dot에선 검정 ring, 어두운 dot에선 흰색 ring (vibrancy material 위 union 회피)

**Position:**
- 기본: 좌측 하단 (`drawingToolbarLeading: 28pt`, `Bottom: 110pt`)
- Persist via `@Persisted` settings — 사용자가 drag handle로 이동 시 저장
- Clamp: 측정한 `toolbarSize` 기준 `screen.width - tbWidth - 8pt margin` (화면 밖 방지)

**Multi-monitor:**
- Cursor가 있는 screen에만 표시 (`screenFrame.contains(runtime.cursorPosition)`)
- 좌표 hit-test도 그 screen 기준 → 단일 source

**Onboarding:**
- 첫 5회 그리기 모드 ON 시 toolbar 위 capsule "드래그=펜 · 모디파이어로 도구 변경 · 도구바 클릭으로 직접 선택" 6초 fade
- UserDefaults `drawingHelpShownCount` counter
- 6초 후 자동 fade out

### 키보드 단축키 (모드 활성 중)

| 키 | 동작 |
|---|---|
| `Cmd+Z` | 마지막 도형 1개 제거 (badge면 counter도 감소) |
| `[` | 두께 한 단계 ↓ (clamp at 2) |
| `]` | 두께 한 단계 ↑ (clamp at 14) |
| `ESC` | 전체 clear + 모드 OFF + counter/두께 reset |

### 라이프사이클

- ⌃⌥D 토글 OFF: 도형 유지 (발표 중 그리고 → 끄고 마우스 작업 → 다시 켜서 추가 패턴)
- ESC: 모든 도형 clear + 모드 OFF + `badgeCounter` 1 / `lineWidth` 4 reset (clean slate)
- 진행 중 stroke (drag 중 토글 OFF) → 폐기

### Rule

- 새 도형 종류 추가 시 색은 `effectiveRingColor` 통과 필수
- 두께/화살촉 변경 시 `Tokens.Drawing.*`만 수정 (call site 분산 금지)
- 그리기는 **Active 효과** — Passive(좌클릭 ripple .white) 규칙 적용 안 됨

## Interaction

시각값이 아니라 **포인터 제스처 판정 임계값**. 클릭이냐 드래그냐, hold냐 이동이냐를 가르는 이동 거리.

| Token | Value | 용도 |
|---|---|---|
| `interaction.dragDeadband` | 5pt | press↔release 이동이 이 값 이하면 "제자리 클릭", 초과면 "드래그". 라디얼 long-press cancel(`radial.longPressDeadband`)과 mouse-up 클릭 효과의 클릭/드래그 구분이 **같은 물리 임계값을 단일 출처로 공유**한다 |

**Rule — 같은 물리 의미의 이동 임계값은 단일 출처.** "제자리냐 이동이냐"를 가르는 deadband는 라디얼이든 클릭 효과든 같은 손동작을 판정한다. 값이 같다고 각자 리터럴로 두면 한쪽만 튜닝될 때 조용히 갈라진다. 용도별 민감도를 실제로 분리해야 하는 순간에만 별도 토큰으로 쪼갠다(그때 Decisions Log에 근거를 남긴다).

## ClickPress (커서 링 눌림 — mouse-up 클릭 효과)

"버튼 뗄 때 표시"(`clickEffectOnRelease`) 모드에서 press를 **커서 링 자체**로 표현한다. 별도 후광 뷰가 아니라 커서 링을 변형시켜 "눌렀다 뗐다"를 몸으로 느끼게 한다 (2026-07-26 **매체 전환** — 이전 후광 인디케이터 `ClickPressView` + 후광 토큰 `startScale`/`pressHoldScale`/`holdScale`/`opacity`는 매체가 사라져 제거). 표현 방식은 `CursorSettings.ClickReleaseStyle`로 **배타 택일**한다 (2026-07-26 여닫이 틸트 추가):

- **`scale` (기본):** 누를 때 링이 **수축**해 유지 → 뗄 때 **확장 pulse**로 튕겨 나온 뒤 복귀. 배율은 `CursorRuntimeState.ringClickScale`에 실린다 — 기존 클릭 pulse·드래그 snap-back과 **같은 채널**이라 별도 링이 생기지 않는다. 수축 깊이·확대 정점은 **강도(`clickReleaseScaleIntensity`, 0~1)로 조절**(아래 강도 절).
- **`tilt` (기울임):** 누를 때 링이 **기울어 열려** 유지 → 뗄 때 0°로 **닫히며** 복귀 (여닫이 문). **방향은 `clickReleaseTiltAxis`로 택일**: 좌우(Y축, `ringClickTiltY` 채널) / 상하(X축, `ringClickTiltX` 채널). 열림 **각도는 `clickReleaseTiltAngle`로 조절**하며 `RingTilt`로 렌더된다. **각도 토큰은 `tilt.pressSwing`(기본) + `pressSwingMin/Max`(범위)(아래 Tilt 절)** — 여닫이 각도는 warp과 같은 rotation3DEffect 각도 vocabulary라 `Tokens.Tilt`에 산다(perspective·activationEpsilon 공유). ClickPress에는 scale 채널 값만 둔다.

**배타는 값으로 보장** — 순수함수 `CursorRuntimeState.pressHoldTargets(style:scaleIntensity:tiltAngle:tiltAxis:mirrored:)`가 유지 목표 `(scale, tiltX, tiltY)`를 반환하되 **정확히 한 채널만 rest에서 벗어난다**(`.scale` → `(press, 0, 0)`, `.tilt`+좌우 → `(1.0, 0, angle)`, `.tilt`+상하 → `(1.0, angle, 0)`). `beginRingPress`가 매 press에 세 채널을 모두 세팅하므로 이전 스타일·방향의 잔여 변형도 자동 정리된다.

**좌우 버튼 = 미러 (좌=정방향, 우=반사).** press-release는 좌클릭뿐 아니라 **우클릭에도 적용**된다 (2026-07-26). 설정(스타일·강도·각도·방향)은 좌우 **공유**하고 **미러 변환만** 다르다 — 좌·우는 같은 표현을 쓰되 방향만 반대다. 미러는 각 채널을 **rest 기준으로 반사**한다:
- **scale** — rest `1.0` 기준 `2 − s` : 좌=수축(0.85)→확장 pulse(1.12) ↔ 우=**확대**(1.15)→**수축 pulse**(0.88). 우클릭은 누를 때 링이 부풀어 오르고 뗄 때 쏙 들어갔다 복귀한다.
- **tilt** — rest `0°` 기준 `−a` : 좌=한쪽으로 열림 ↔ 우=**반대쪽**으로 열림. 축(좌우 Y / 상하 X)은 동일하고 **부호만 반전**한다. 닫힘 목표는 좌우 공통 `0°`라 미러가 무의미.

순수함수 `mirrorScale(s)=2−s` / `mirrorAngle(a)=−a` / `mirrorTargets`가 반사를 담당하고, `pressHoldTargets(…, mirrored:)`·`releaseRingPress(…, mirrored:)`가 우클릭이면 `true`로 라우팅한다(좌클릭 `false`). **반사 기준점 `1.0`(scale)·`0°`(tilt)은 rest = 항등(identity) 값이라 디자인 수치가 아니라 수학 상수다** — 미러가 만드는 실제 값(1.15·0.88·−45° 등)은 전부 기존 토큰(`pressScale*`/`releaseScale*`/`pressSwing*`)의 반사이므로 **새 토큰이 없다**. 이 값들을 별도 토큰으로 승격하면 "같은 값의 두 출처"가 되어 오히려 정합이 깨진다. 반사는 rest를 고정점으로 하는 **involution**이라(`2−s=1 ⟺ s=1`, `−a=0 ⟺ a=0`) 어느 채널이 활성인지는 바꾸지 않고 값 방향만 뒤집는다 → **배타 XOR 불변이 좌·우 모두 성립한다**. 기본 즉시 모드의 우클릭 파동(색 구분 `isRight` → 오렌지/ringColor)은 press-release와 무관하게 **무변경**이다.

| Token | Value | 용도 |
|---|---|---|
| `clickPress.pressScaleMin` | `0.60` | [scale] 수축 배율 **강한 끝**(강도 1) — 가장 깊게 눌림. value-ordering이라 가장 작은 값. `triggerClickPulse` 수축(0.6) vocabulary 대역 |
| `clickPress.pressScaleAnchor` | `0.85` | [scale] 수축 배율 **앵커**(강도 0.5) = legacy pressScale. piecewise seam 고정점 |
| `clickPress.pressScaleMax` | `0.95` | [scale] 수축 배율 **약한 끝**(강도 0) — 최얕 수축. 1.0에 근접하나 여전히 <1이라 "눌린" 상태 유지 |
| `clickPress.releaseScaleMin` | `1.06` | [scale] 확대 pulse 정점 **약한 끝**(강도 0) — 최소 확대 |
| `clickPress.releaseScaleAnchor` | `1.12` | [scale] 확대 pulse 정점 **앵커**(강도 0.5) = legacy releaseScale = `endDrag` snap-back 정점(아래 Rule) |
| `clickPress.releaseScaleMax` | `1.30` | [scale] 확대 pulse 정점 **강한 끝**(강도 1) — 최대 확대(+30%). 넓힌 상한 |
| `clickPress.scaleIntensityDefault` | `0.5` | [scale] 강도 슬라이더 기본 지점(`clickReleaseScaleIntensity` 기본값). **앵커라 정확히 (수축 0.85 / 확대 1.12) 산출** = legacy 고정값 → 슬라이더 안 건드리면 기본 동작 불변 |

*(tilt 스타일의 열림 각도 `tilt.pressSwing` = 45°(기본)·`pressSwingMin/Max`(범위 10~90°)는 Tilt 절 표에 있다. 수축·확대 배율은 고정 스칼라가 아니라 강도로 보간한 값이다 — 아래 강도 절.)*

**강도 — 하나의 슬라이더가 수축·확대를 함께 비례 조정 (0.5 앵커 piecewise).** scale 스타일의 수축 깊이·확대 정점은 사용자 강도 `t`(0~1)로 조절된다. 매핑은 **선형이 아니라 강도 0.5를 고정 앵커로 하는 piecewise 선형**이다 — 범위(Min/Anchor/Max 3점)를 넓혀도 강도 0.5가 항상 legacy(0.85 / 1.12)에 고정되도록 `[0, 0.5]`·`[0.5, 1]` 두 구간을 각각 보간한다. 순수함수 `scaleTargets(intensity:)`가 두 채널을 동시에 구동한다(`piecewise(low, anchor, high)`, `t≤0.5 → low+(anchor−low)·(t/0.5)`, `t>0.5 → anchor+(high−anchor)·((t−0.5)/0.5)`):
- `press = piecewise(low=pressScaleMax, anchor=pressScaleAnchor, high=pressScaleMin)` — 강도↑ 이면 배율↓(더 깊게 수축). 강도 0→0.95, 0.5→0.85, 1→0.60.
- `release = piecewise(low=releaseScaleMin, anchor=releaseScaleAnchor, high=releaseScaleMax)` — 강도↑ 이면 배율↑(더 크게 확장). 강도 0→1.06, 0.5→1.12, 1→1.30.

**naming = 값 순서(intensity 순서 아님).** press는 강도↑이면 배율↓이라 `pressScaleMin`(0.60)이 강한 끝, `pressScaleMax`(0.95)가 약한 끝이다. release는 반대로 `releaseScaleMax`(1.30)가 강한 끝. `Min`/`Max`를 **값 크기**로 붙여 press/release 모두 `Min < Anchor < Max`가 성립하게 했다(형제 `pressSwingMin/Max`와 같은 관례). 강도 순서로 명명하면 press에서 `Min`(0.95)>`Max`(0.60) 숫자 역전이 생겨 버그처럼 읽힌다. press/release의 intensity↔endpoint 방향이 반대인 건 수축/확대의 본질이며 piecewise가 처리한다. 앵커라 어떤 endpoint든 강도 0.5는 legacy에 고정 → 두 구간 slope가 다르되(강한 쪽이 더 가파름) 전 구간 단조·연속. 강도는 clamp(0~1). `ClickReleaseScaleIntensityTests.test_defaultIntensityMatchesLegacyValues`가 0.85/1.12를, seam 연속·강한 끝 확대를 각 테스트가 코드로 고정한다. 강도 슬라이더 도메인 `in: 0...1`은 정규화 %라 시각 치수가 아니어서 리터럴이다(실제 시각 범위는 위 6개 endpoint가 담당).

```
[scale] press : 1.0 ──수축(spring.drag)──▶ press(강도 t: 0.95…0.85…0.60) 로 유지 (뗄 때까지)
        release: press ──확장(spring.bounce)──▶ release(강도 t: 1.06…1.12…1.30) ──복귀(spring.return)──▶ 1.0
        drag/취소: press ──조용히(ease.medium)──▶ 1.0   (확장 pulse 없음)
                    (기본 강도 0.5 = 앵커 → 수축 0.85 / 확대 1.12 = legacy)

[tilt]  press : 0° ──열림(spring.drag)──▶ pressSwing(기본 45°, 조절 10~90°) 로 유지 (뗄 때까지)
        release: pressSwing ──닫힘(spring.drag)──▶ 0°   (열림/닫힘 대칭 — 확장 pulse 없음)
        drag/취소: pressSwing ──조용히(ease.medium)──▶ 0°
                    (방향: 좌우=Y축 채널 / 상하=X축 채널, clickReleaseTiltAxis)
```

누를 때 링이 변형돼 그대로 **유지**되므로(일시 pulse가 아니라 hold) 누르는 동안 "눌려 있음"이 지속 신호로 읽힌다. scale은 뗄 때 확장 pulse가 튀어 "탁 놓았다"를 주고, tilt은 열림/닫힘을 **대칭**(둘 다 `spring.drag`)으로 처리해 문이 역방향으로 튕기는 overshoot 없이 깔끔히 닫는다. deadband(`interaction.dragDeadband`)를 넘겨 드래그로 전환되면 pulse·스윙 없이 조용히 rest(scale 1.0 / tilt 0°)로 복귀한다 — 드래그는 별도 snap-back(`endDrag`)이 담당하므로 press 효과가 겹치지 않게 한다. 기본 모드(`clickEffectOnRelease == false`, down 즉시 파동)는 **완전히 무변경** — 파동 + `triggerClickPulse`(X축 click 틸트) 그대로다.

**색은 커서 링 색.** press 매체가 커서 링 자체이므로 색은 당연히 사용자 ringColor를 따른다 — 별도 흰색 후광이 없어졌다. (1·2회차의 "press 인디케이터 = Passive 흰색 고정" 논쟁은 별도 후광 뷰가 존재할 때의 문제였고, 매체가 링으로 흡수되며 무의미해졌다 → Decisions Log 2026-07-26 "매체 전환", 이전 색 결정은 superseded.) Color Rule 위반이 아니다: 링은 언제나 링 색이다.

**모션은 재사용** — 수축 `spring.drag`(물리 이벤트, 0.25s: `spring.snap` 0.1s은 너무 빨라 수축이 안 보인다), 확장 `spring.bounce`→복귀 `spring.return`(드래그 snap-back과 동일한 pop 패턴), 취소 `ease.medium`(상태 전이의 조용한 복귀). "Spring=물리 / ease=페이드" 분리를 지키므로 새 모션 토큰이 없다.

**Rule — 기본 강도(0.5)의 확대 정점과 `endDrag` snap-back은 값이 같다(1.12).** 이 앵커는 이제 명시 토큰 `clickPress.releaseScaleAnchor`(1.12)로 승격됐다(piecewise seam). 확대 정점 자체는 **강도 t의 함수**(`scaleTargets(t).release`, 범위 1.06~1.30)지만, 앵커는 **기본 강도에서 성립한다**: `scaleTargets(0.5).release == releaseScaleAnchor == 1.12`가 `endDrag`의 링 확장 정점 리터럴(1.12)과 일치한다 — 둘 다 "손을 놓으면 링이 잠깐 확장한다"는 같은 물리 피드백이라 이상적으로는 단일 출처다(`test_defaultIntensityMatchesLegacyValues`가 이 1.12를 코드로 고정). 진짜 단일 출처화를 지금 안 하는 이유는 강도 도입 전과 같다: (a) 확대 정점의 집은 click-press 전용 `ClickPress` 네임스페이스라 드래그 코드가 이를 참조하면 `dragDeadband`(2026-07-26)가 없앤 것과 **반대 방향의 네임스페이스 leak**이 생기고, 게다가 이제 그 값은 상수가 아니라 강도로 움직이는 함수라 드래그가 참조하기엔 더 부적절하다, (b) `endDrag`는 자기 스프링도 아직 리터럴(`spring(0.15,0.6)`=`spring.bounce`, `spring(0.5,0.4)`≈`spring.return`)이라 스칼라 하나만 토큰화하면 함수가 반쪽만 토큰화된다. 그래서 지금은 값 일치를 토큰 주석·이 Rule에 명시만 하고, 진짜 단일 출처화는 endDrag 전체를 토큰화하는 별도 부채 정리(중립 "링 release-expand" vocabulary)로 미룬다. 기본 강도의 확대 정점 또는 endDrag 한쪽을 튜닝하면 다른 쪽도 함께 봐야 한다.

## Glow (커서 링 빛 번짐)

`isGlowEnabled` ON일 때 커서 링 주위에 깔리는 **3겹 `.shadow` glow**. 안쪽(불투명·좁음)에서 바깥(옅음·넓음)으로 갈수록 opacity는 낮아지고 radius는 커진다 — 코어에서 발광이 퍼지는 느낌. (2026-07-26까지 이 값들은 `OverlayContentView`의 shadow 모디파이어에 리터럴로 박혀 있었다 — 강도 조절 도입과 함께 `Tokens.Glow`로 승격.)

```
layer:   inner ───── mid ───── outer
opacity: 0.9         0.5        0.2   (× 강도 × 링불투명도 × glowMultiplier, 1로 clamp)
radius:  ×0.9        ×2.2       ×4.0  (× glowBase × glowMultiplier — 강도 무관)
```

- **glowBase** = `링 선두께 × widthFactor + widthBase` — 3겹 반경 공통 배수.
- **glowMultiplier** = 동적 배율(idle 시 강해짐 1.7 · 드래그 speed boost 최대 +1.5, #14). 불투명도·반경 둘 다에 곱해진다.
- **사용자 강도**(`glowIntensity`) = baseline **불투명도에만** 곱한다. 반경은 강도 무관(퍼짐은 glowMultiplier 몫).

| Token | 값 | 용도 |
|---|---|---|
| `glow.widthFactor` | 0.8 | glowBase = 링 선두께 × 0.8 + widthBase 의 계수 |
| `glow.widthBase` | 4 | glowBase 상수항 |
| `glow.opacityInner` | 0.9 | inner 겹 불투명도 계수 — **강도가 곱해지는 baseline** |
| `glow.opacityMid` | 0.5 | mid 겹 |
| `glow.opacityOuter` | 0.2 | outer 겹 |
| `glow.radiusInner` | 0.9 | inner 겹 반경 배율(glowBase 배수, 강도 무관) |
| `glow.radiusMid` | 2.2 | mid 겹 |
| `glow.radiusOuter` | 4.0 | outer 겹 |
| `glow.intensityDefault` | 1.0 | 강도 슬라이더 기본 — 계수에 1.0 곱해 **강도 도입 이전과 픽셀 동일** |
| `glow.intensityMin` | 0.3 | 하한 — "은은하지만 분명히 있는" glow |
| `glow.intensityMax` | 2.0 | 상한 — mid/outer 겹이 뚜렷이 진해지는 강한 glow (inner는 강도 ~1.1에서 1.0으로 saturate하나 넓은 두 겹이 세기 인지를 이어감) |

**Rule — 강도는 baseline 불투명도에만, glowMultiplier는 그 위에.** `최종 = baseline(계수×강도) × glowMultiplier` 구조로 사용자 강도와 idle/속도 동적 배율을 곱셈 분리해, 강도를 바꿔도 idle 펄스·speed glow의 상대적 강화가 그대로 살아 있게 한다. 강도를 반경까지 확장하면 idle 배율이 담당하는 *퍼짐(reach)*과 뒤섞이므로 강도는 *세기(밝기)*에 한정한다. 매핑은 순수함수 `CursorRingView.glowLayerOpacity(...)`로 분리해 unit test(기본값 1.0에서 legacy 식과 전수 비교).

## Velocity Stretch (드래그 젤리 늘림, #16)

드래그 중 커서 링이 이동 방향으로 늘어나는 "젤리 stretch"(`isVelocityStretchEnabled` ON일 때). **속도에 완전 비례**한다 — 속도 0(정지·미세 이동·클릭)이면 편차 0으로 **원을 유지**하고, 빠를수록 x는 늘고 y는 줄어 이동 방향 타원이 된다.

**baseline을 두지 않는 이유:** 이전엔 `isDragging`이 켜지기만 하면(트랙패드 클릭의 미세 이동 포함) 속도 0에도 baseline 타원(x=1.05 / y=0.95)이 걸려 "마우스를 고정하고 클릭해도 가끔 왜곡"이 보였다(2026-07-26 클릭 왜곡 버그). 속도 완전 비례화로 baseline을 제거해 근본 해결했다 — **최대 stretch(정점)는 그대로 보존**한다.

```
velocityRatio = min(1, dragVelocity / 1000)      ← #14 Speed Glow와 단일 변수 공유
x = 1.0 + xDeviation × velocityRatio × 강도       (속도0/강도0 = 1.0=원, 강도1·속도1 = 1.5)
y = 1.0 − yDeviation × velocityRatio × 강도       (속도0/강도0 = 1.0=원, 강도1·속도1 = 0.7)
```

| Token | 값 | 용도 |
|---|---|---|
| `velocityStretch.xDeviation` | 0.50 | 강도1·속도1에서 x=1.5 — 속도 비례화 이전 max(1.05+0.45)와 **픽셀 동일** |
| `velocityStretch.yDeviation` | 0.30 | 강도1·속도1에서 y=0.7 — 이전 max(0.95−0.25)와 **픽셀 동일** |
| `velocityStretch.intensityDefault` | 1.0 | 강도 슬라이더 기본 — max stretch가 현행과 픽셀 동일한 앵커(회귀 없음) |
| `velocityStretch.intensityMin` | 0.0 | 하한 — 편차 소멸(드래그해도 원). glow(0.3)와 달리 0 허용 — "편차 0=원"이 연속적으로 의미 있다(완전 off는 토글이 담당하나 강도 0도 원까지 연속) |
| `velocityStretch.intensityMax` | 2.0 | 상한 — 편차 2배 과장(강도1·속도1에서 x=2.0 / y=0.4, y는 양수 유지). glow `intensityMax`와 상한 스케일 정렬 |

**Rule — 정규화 분모(1000)는 #14 Speed Glow와 단일 변수를 공유한다.** `velocityRatio = dragVelocity / 1000`은 `CursorRingView.body`에서 **한 번** 계산돼 speed glow(`speedBoost`)와 velocity stretch **둘 다에** 전달된다. 코드상 리터럴이 한 곳(`body`)이라 두 효과의 "빠름" 기준이 갈라질 수 없다 — 이것이 아직 별도 토큰으로 승격하지 않은 근거다(단일 출처가 이미 물리적으로 보장). Speed Glow 전체(부스트 `1.5` 등도 미토큰화)를 정리하는 별도 부채 작업에서 이 분모를 중립 vocabulary로 함께 승격한다.

**강도·토글:** 사용자 강도(`velocityStretchIntensity`)는 최대 편차에 곱해진다(강도 0=원, 기본 1.0=현행 픽셀 동일, 2.0=2배 과장). 토글 OFF면 속도 무관 항상 원. 매핑은 순수함수 `CursorRingView.velocityStretch(...)`로 분리해 unit test(속도0=원 · 기본강도·max속도=legacy max 픽셀 동일을 코드로 고정).

## Ring Fill (커서 링 채움/장식 스타일)

커서 링의 **채움·장식 스타일**(`CursorSettings.RingFillStyle`, 기본 `solid`)을 선택 가능하게 한다. 모양(`RingShape`)과 **직교**하는 차원 — 형태는 그대로 두고 "그리는 방식"만 바꾼다. 계산은 순수함수 `RingFillGeometry`(dash 패턴·tick 배치), 렌더는 `CursorRingView`가 한다.

| 스타일 | 렌더 | 모양 조합 |
|---|---|---|
| `solid` (기본·현행) | 베이스 스트로크 그대로 (실선) | 전 모양 |
| `dashed` | `StrokeStyle(dash: [lw·dashOnFactor, lw·dashOffFactor])`, `.butt` cap | 전 모양 |
| `dotted` | `StrokeStyle(dash: [dotOnLength, lw·dotGapFactor])` + `.round` cap → 점 | 전 모양 |
| `radialTicks` | `RadialTicksShape`(균일 각도 눈금, 바깥 끝이 모양 외곽선에 닿음) + 베이스 링 — 다이얼/게이지 | **전 모양**(각 각도 ray가 외곽선과 만나는 반경 `RingFillGeometry.outlineRadius`; squircle 정확·rhombus/hexagon 날카로운 다각형 근사) |
| `gradient` | **도넛 영역**(innerSize~size)을 바깥 링(진함) → 안쪽(옅음)으로 그리는 `RadialGradient`(**단색 링 색** 알파 페이드). 중심(innerSize/2 안쪽) 투명 · 베이스 스트로크 없음 | 전 모양 (원 외에는 RadialGradient가 원형 램프라 근사) |

| Token | 값 | 용도 |
|---|---|---|
| `ringFill.dashOnFactor` | 2.2 | [dashed] 대시 선분 = lineWidth × 이 값. fillStyle `.dashed` 대시의 **단일 출처**(구 리터럴 lw*2.2 승격) |
| `ringFill.dashOffFactor` | 1.4 | [dashed] 대시 간격 = lineWidth × 이 값. on>off라 선분 우세(구 lw*1.4) |
| `ringFill.dotOnLength` | 0.01 | [dotted] 점 on 길이 — round cap과 함께 점을 만드는 near-zero **렌더 상수**(디자인 수치 아님, `tilt.activationEpsilon`류) |
| `ringFill.dotGapFactor` | 1.8 | [dotted] 점 간격 = lineWidth × 이 값. 점 지름(=lw)보다 넓혀 점이 분리돼 보이게 |
| `ringFill.tickCount` | 60 | [radialTicks] 눈금 개수 — 6°마다(clock-minute 밀도). "듬성듬성" 피드백으로 24→60(12회차). Path 60선분이라 60Hz 비용 무시 |
| `ringFill.tickLengthFactor` | 0.11 | [radialTicks] 눈금 길이 = ring size × 이 값(안쪽). 촘촘해진 만큼 짧게(0.14→0.11, 12회차). 크기 비례로 전 링 일관 |
| `ringFill.tickWidthFactor` | 0.55 | [radialTicks] 눈금 두께 = lineWidth × 이 값. 촘촘해진 만큼 가늘게 붙지 않게(0.9→0.55, 12회차) |
| `ringFill.gradientCenterOpacity` | 1.0 | [gradient] **진함 pole = 바깥 반경(size/2)** 의 불투명도 배율(× ringOpacity) — 바깥 링이 실하게. 이름의 center는 기하 중심이 아니라 **진함 강도 pole**을 뜻함(13회차 방향 반전, 값 무변경) |
| `ringFill.gradientEdgeOpacity` | 0.15 | [gradient] **옅음 pole = 안쪽 반경(innerSize/2)** 의 불투명도 배율 — 안쪽으로 옅어짐. 0이면 안쪽이 완전 투명("안쪽 링까지 옅게 존재"에 안 맞음)이라 0.15 유지(13회차 방향 반전, 값 무변경) |

**Rule — 스트로크 대시는 `ringFillStyle` 하나가 정한다(구 `BorderStyle` 흡수 통합, 12회차).** 과거엔 `CursorSettings.BorderStyle`(실선/대시)와 `RingFillStyle.dashed`가 둘 다 대시를 정해 의미가 겹쳤다(11회차는 "fillStyle 우선 공존"으로 미뤘음 — **superseded**). 12회차에서 `BorderStyle` enum·`@Persisted borderStyle`을 **제거**하고 대시를 `RingFillStyle.dashed` 하나로 일원화했다. 이제 대시 look의 단일 출처는 fillStyle `.dashed`(→ `ringFill.dashOnFactor`/`dashOffFactor`)뿐이라 두 곳이 갈라질 여지가 없다.
- **마이그레이션(무회귀):** `CursorSettings.migrateLegacyBorderStyle`이 `CursorSettings` 생성 전(`main.swift`)에 실행 — 레거시 `borderStyle="dashed"`를 `ringFillStyle=.dashed`로 이관하고 죽은 키를 정리한다. 순수함수 `legacyFillStyle(borderStyle:)`로 분리(unit test). `ringFillStyle` 키가 이미 있으면 덮어쓰지 않는 **무클로버 guard**(멱등).
- 라디얼 "링 외형 > 채움 스타일" subSub 3개소(isActive/children/실행, 모두 index 3)도 `ringFillStyle`로 일관 정렬.

**Rule — `radialTicks`는 전 모양에 눈금을 그린다(14회차, 구 "원 전용" Rule 폐기).** 눈금은 중심에서 **균일 각도**(tickCount 60 = 6°마다)로 쏘되, **바깥 끝이 그 모양의 외곽선에 닿도록** 반경을 조정한다 — 각도는 균일하고, 바깥 반경 r(θ)만 모양별 외곽선까지의 거리(ray-shape 교차, 순수함수 `RingFillGeometry.outlineRadius(shape:angle:size:cornerRadius:)`)로 구한다(안쪽 끝 = r(θ) − tickLength). **정확도:** circle=상수 size/2(정확), squircle=정사각 변 + 원호 모서리의 폐형식 교차(정확, cornerRadius=`size×0.28`), rhombus=L1 공 `a/(|cosθ|+|sinθ|)`·hexagon=`apothem/cos` 날카로운 **다각형 근사**(변 위 정확 / 둥근 꼭지점 부근만 외곽선 밖으로 미세 overshoot — 성능·복잡도 대비 완벽 교차는 미채택). 구 `drawsTicks(for:)` 원-전용 게이트·solid 폴백은 제거됐다. cornerRadius 인자는 squircle에서만 유효하고 다른 모양에선 무시된다.

**밀도 caveat(12회차) — 눈금 두께는 lineWidth 비례라 굵은 테두리에서 붙을 수 있다.** `tickCount`(60)와 눈금 간격은 링 크기가 정하지만(medium 54pt 링에서 외곽 간격 ≈ 2.8pt), 눈금 두께는 `lineWidth × tickWidthFactor(0.55)`라 **굵은 테두리(bold 5.5·heavy 9.0)** 에선 눈금 폭이 간격을 넘어 **눈금이 붙어 solid처럼** 보일 수 있다. 얇은/보통 테두리(가장 흔한 경우)에선 정상적으로 분리된다. 이는 그레이스풀 degradation(굵은 링이 눈금을 흡수)이며, 두께 model을 절대값 상한으로 clamp하거나 count-비례로 바꾸는 것은 **별도 구현 작업**으로 이월한다(토큰 값만으로는 해소 불가).

**Rule — `gradient`는 단색(링 색) 알파 페이드만 허용한다(다색·rainbow 금지).** gradient는 `RadialGradient` mechanism을 쓰지만 **한 색(ringColor)의 투명도만** 낮추는 알파 페이드다 — Aesthetic anti-pattern이 금지하는 **다색을 섞는** 장식(보라색 그라데이션·rainbow shimmer)과 성격이 다르다. **매체(13회차 재전환 — 도넛 폭 채움):** 11회차는 링 **안쪽 채움** RadialGradient(중심 0.28→가장자리 0.0), 12회차는 **스트로크 굵기 밴드** `[R−lw/2, R+lw/2]` 페이드(안쪽 진함→바깥 옅음)였다 — 그런데 스트로크 폭(얇음 1.5·보통 2.5px)이 좁아 그 안의 페이드가 실선과 구분되지 않았다(**11·12회차 매체 모두 superseded**). 13회차에서 **도넛 폭 채움**으로 바꿨다: 도넛 영역(innerSize~size)을 **바깥 반경(size/2) 진함 1.0 → 안쪽 반경(innerSize/2) 옅음 0.15** 로 그리는 `RadialGradient` 채움이다(범위는 순수함수 `RingFillGeometry.donutGradientRadii(outerSize:innerSize:)`, 방향 불변식 start(안쪽 옅음)<end(바깥 진함)). 도넛 폭(medium 링 ≈6.5pt = size×0.12)은 lineWidth와 무관해 얇은 테두리에서도 페이드가 보인다. 방향이 12회차와 **반전**됐고(바깥이 진함), gradient일 때는 베이스 실선 스트로크를 그리지 않는다 — 도넛 하나로 링을 표현하고 바깥 경계가 1.0으로 서서 실선만큼 진하다. 중심(innerSize/2 안쪽)은 eoFill 도넛이 비워 투명("중심 안 채움" 원칙). 여전히 **한 색의 알파 램프**라 다색 금지 Rule은 그대로 지켜진다.
- **`isRingFillEnabled`(균일 반투명 도넛)와 배타:** gradient도 도넛(innerSize~size)을 그리므로 균일 0.18 채우기와 같은 영역에서 겹치면 옅음 pole(0.15)이 floor로 뭉개진다. gradient일 때 균일 도넛 채우기를 건너뛴다(`if isRingFillEnabled && fillStyle != .gradient`) — gradient가 균일 채우기를 **대체**한다(둘 다 "도넛을 채운다"는 같은 역할, 방식만 다름). `hasInnerRing`(안쪽 장식 stroke)은 직교라 그대로 그린다. 사용자가 명시 선택하는 채움 스타일(기본 off)이고, 이미 승인된 Glow(단색 알파 falloff)와 같은 vocabulary다. **2026-07-26 사용자 승인 완료** (Aesthetic anti-pattern Rule을 "다색 금지 / 단색 알파 페이드 허용"으로 정제, Decisions Log 참조). **경계:** 링 색 한 색의 알파 램프 O / 두 색 이상을 섞는 그라데이션 X — 후자를 새로 추가하려면 별도 사용자 승인이 필요하다.

## Spotlight (커서 주변 조명)

⌃⌥S로 켜는 무대 조명. 커서 주변만 밝히고 나머지 화면을 `surface.dim`(black 0.78)으로 덮는다. 반경(`spotlightRadius`)·경계 부드러움(`spotlightEdgeSoftness` 0~1)은 사용자 설정이라 토큰이 아니다. 등장/퇴장은 `ease.long`(0.35s) — `phase`(0…1)가 dim 밝기와 반경을 **함께** 스케일한다(켤 때 어두워지며 확장, 끌 때 밝아지며 수축).

**Rule — 밝은 영역은 커서 링 모양(`RingShape`)을 따라간다(16회차).** 별도 설정 없이 `settings.ringShape`를 그대로 쓴다 — 링이 마름모면 스포트라이트도 마름모다. 모양 정의는 링·클릭 효과와 **같은 `RingShape.anyShape`** 를 재사용한다(중복 구현 금지).

**렌더 경로는 모양별로 갈린다 — 원은 무회귀 유지.**

| 모양 | 렌더 | 근거 |
|---|---|---|
| `circle` | `Canvas` + `.radialGradient`(중심 투명 → 바깥 dim), 밴드 `[core, core+feather]` | 원형 동심 램프가 원을 **정확히** 표현한다. 기존 코드 그대로라 픽셀 무회귀이고, 기본값·최다 사용 모양에서 offscreen blur 비용을 지지 않는다 |
| `squircle`/`rhombus`/`hexagon` | 전체 dim `Rectangle` 위에 `shape.anyShape`를 `.blendMode(.destinationOut)`으로 뚫고, 뚫는 레이어에 gaussian `.blur` → `.compositingGroup()` | radialGradient는 원형 램프라 마름모·육각형 외곽선을 **못 따라간다**(`ringFill.gradient`가 15회차에 겪은 것과 같은 원형 전용 한계). Canvas에서 모양 path를 N겹 스케일해 알파를 근사하는 대안은 밴딩이 남고 도형 수만 늘린다. 뷰 합성 + blur는 임의 모양에 **진짜 소프트 페더**를 주고 CALayer 필터라 GPU 가속 — `CursorRingView` 글로우 중심 구멍이 이미 쓰는 검증된 destinationOut 패턴이다. (주석의 "`.clear` blendMode는 중간 알파가 안 나온다"는 경위는 **Canvas 한정** 이슈라 여기 해당 없음) |

**두 경로의 페이드 밴드는 일치한다.** 코어 반지름 `core = radius × phase`, 페더 폭 `feather = core × edgeSoftness`(구 인라인 식과 동일). 원은 `[core, core+feather]`를 gradient stop으로, 모양은 컷아웃 외곽선을 밴드 **중심**에 두고 blur가 양쪽으로 번지게 해 같은 밴드를 만든다. 계산은 순수함수 `SpotlightView.coreRadius`/`featherWidth`/`gradientOuterRadius`/`gradientCoreLocation`/`cutoutDiameter`/`cutoutBlurRadius`(unit test `SpotlightShapeTests` — 밴드 일치 불변식 포함).

| Token | 값 | 용도 |
|---|---|---|
| `spotlight.featherCenterFraction` | 0.5 | [모양 컷아웃] 컷아웃 반지름 = `core + feather ×` 이 값. 모양 외곽선을 페이드 밴드 **정중앙**에 둔다. 기하 상수(디자인 튜닝 수치 아님) |
| `spotlight.featherBlurFactor` | 0.25 | [모양 컷아웃] gaussian σ = `feather ×` 이 값. 스텝 엣지가 ±2σ에 번지므로 밴드 폭이 정확히 `feather`가 된다. 기하 상수 |

**두 토큰은 짝으로만 움직인다(불변식).** `halfSize − 2σ = core`(밝은 끝) · `halfSize + 2σ = core + feather`(dim 시작). 한쪽만 바꾸면 밝은 영역이 설정 반경과 어긋나거나 원↔모양의 경계 부드러움이 달라 보인다 — 튜닝하려면 두 값을 함께 재유도하고 `test_shapedBand_matchesCircleBand`를 갱신할 것.

**60Hz caveat.** blur는 **컷아웃 모양 프레임**(2r 남짓)에만 걸고 그 뒤에 `.position`한다 — 순서를 뒤집으면 전체화면 레이어를 매 프레임 블러하게 된다. 커서 이동 시 바뀌는 건 위치뿐이라 blur 결과는 CALayer가 재사용한다. 꺼진 상태(`phase ≈ 0`)에선 모양 경로를 **언마운트**해 전체화면 compositingGroup 비용을 아예 지지 않는다(원 경로는 기존대로 항상 마운트 — Canvas가 조기 반환).

## Motion

이 앱의 모션은 **이벤트 구두점**. spring은 클릭/드래그 같은 "물리적 사건"에, easeOut은 페이드/등장/소멸에 쓴다.

### Spring (물리적 피드백)
| Token | Swift | 용도 |
|---|---|---|
| `spring.snap` | `.spring(response: 0.1, dampingFraction: 0.4)` | 클릭 펄스 ring 축소 |
| `spring.bounce` | `.spring(response: 0.15, dampingFraction: 0.6)` | snap-back (드래그 종료 ring expand) |
| `spring.return` | `.spring(response: 0.5, dampingFraction: 0.45)` | 클릭/snap-back 복귀 |
| `spring.drag` | `.spring(response: 0.25, dampingFraction: 0.7)` | 드래그 시작 ring 적응 |
| `spring.dragEnd` | `.spring(response: 0.45, dampingFraction: 0.55)` | 드래그 종료 ring 복귀 |
| `spring.shrink` | `.spring(response: 0.3, dampingFraction: 0.7)` | radial 메뉴 ringSize 즉시 반영 |

### Ease (페이드/등장/숨김)
| Token | Swift | 용도 |
|---|---|---|
| `ease.micro` | `.easeOut(duration: 0.12)` | radial menu 등장 (marking mode 후) |
| `ease.short` | `.easeOut(duration: 0.15)` | arc 활성 강조 전환 |
| `ease.medium` | `.easeOut(duration: 0.3)` | anchored line·키스트로크 페이드, dragVelocity 복귀 |
| `ease.long` | `.easeInOut(duration: 0.35)` | 스포트라이트·돋보기 ON/OFF 토글, 커서 링 idle 페이드 아웃(페이드 인은 `ease.micro`) |

### Tilt (커서 링 3D 기울기)
링을 기울여 3D로 보이게 한다. **두 축**을 다루며, 축마다 별개 `RingTilt` 모디파이어를 하나씩 건다.

- **X축(위아래)** — "바닥에 누운 원". `totalTilt = warp`(원근 왜곡 설정 ON일 때만). 여기에 "버튼 뗄 때" tilt 스타일이 **상하 방향**일 때 press 열림 각도가 별개 채널(`ringClickTiltX`, withAnimation 전용)로 얹힌다. (구 젤리 클릭 틸트 `click`/`doubleClick`은 2026-07-26 기본 클릭 틸트 제거로 사라져 totalTilt 합산항에서 빠졌다.) 2026-07-26 추가.
- **Y축(좌우)** — "여닫이 문". `tilt.pressSwing`. "버튼 뗄 때" tilt 스타일이 **좌우 방향**일 때 press가 구동(`ringClickTiltY` 채널). 2026-07-26 추가.

**tilt 스타일 press 방향은 `clickReleaseTiltAxis`로 택일** — 좌우(horizontal)면 Y축, 상하(vertical)면 X축 채널에 `clickReleaseTiltAngle`(각도)이 실린다. 방향이 무엇이든 **한 축만** 활성(다른 축 press 채널은 0) — 배타는 `pressHoldTargets`가 값으로 보장.

| Token | 값 | 축 | 용도 |
|---|---|---|---|
| `tilt.warp` | `32°` | X | 원근 왜곡 설정 ON일 때 상시 적용 (기본값 OFF) |
| `tilt.pressSwing` | `45°` | X/Y | "버튼 뗄 때" 여닫이 press 열림 각도의 **기본값**(누를 때 열려 유지, 뗄 때 0° 닫힘). `clickReleaseTiltAngle` 슬라이더의 기본 지점. warp(32°, 눕힘)를 넘어 문이 크게 열린 "확실히 열린 문". 방향(X/Y)은 `clickReleaseTiltAxis` — ClickPress 절 참조 |
| `tilt.pressSwingMin` | `10°` | X/Y | 여닫이 각도 슬라이더 하한 — "확실히 열림"이 인지되는 최소 |
| `tilt.pressSwingMax` | `90°` | X/Y | 여닫이 각도 슬라이더 상한 — 링이 완전히 옆으로 서는 "활짝 열린 문". warp(32°)를 넘지만 press는 별개 채널이라 무방 |
| `tilt.perspective` | `0.3` | 공유 | `rotation3DEffect`의 원근 강도 (0 = 직교 투영). 두 축 공유 |

```
X축: totalTilt = warp ( + press 상하)   Y축: pressSwing (press 좌우)
                 ↑          ↑                    ↑
             설정 ON:32  press: 0→각도 유지→0   press: 0 → 각도 유지 → 0
             설정 OFF: 0                    (release 모드 tilt 스타일, 각도 10~90°/기본 45°)
```

**Rule — 각 축의 각도가 (사실상) 0이면 그 축의 `rotation3DEffect`를 적용하지 않는다.** 커서 링 고스트
잔상 버그(외곽 고속 이동 시 프레임버퍼에 남는 흐릿한 잔상)의 완화책이다. 두 축이 **각각 독립 epsilon
게이팅**되므로(`abs(degrees) > tilt.activationEpsilon`), 둘 다 rest면 `rotation3DEffect`가 하나도 안 걸려
완화가 유지되고, 한 축만 활성이면 그 축만 3D 승격된다. 원근 왜곡 ON(X 32°) + 좌우 여닫이 press(Y)가 겹치면
두 축이 한 링에 **합성**된다(충돌이 아니라 두 방향 기울기). 여닫이 press가 **상하 방향**이면 press 각도가 X축에
얹혀 warp/click과 같은 축에서 합산되지만, press 채널과 젤리 채널은 별개 모디파이어라 lifecycle이 얽히지 않는다.

> **가설이지 확정된 원인이 아니다.** 0도에도 perspective를 주면 CALayer가 3D(non-affine)
> 레이어로 승격돼 컴포지터의 dirty-rect 처리가 stale 픽셀을 남긴다 — 는 추론이다. 정지
> `screencapture`(프레임버퍼 직접 읽기)엔 찍히고 ScreenCaptureKit(윈도우 재합성)엔 안 찍힌다는
> 관찰과, 잔상 거리가 화면 외곽일수록 벌어진다(projective 변환의 특성)는 점이 근거. 대안 용의자:
> transform 앞의 애니메이션 shadow 3중, `breathingScale` repeatForever, compositing 경계 부재.
> **미해결**: 원근 왜곡 ON이면 32°가 상시 걸려 3D 레이어가 영구 승격이므로, 가설이 맞다면
> 그 사용자는 여전히 노출된다.

두 가지 구현 제약이 따라온다:
- **`Animatable` 준수 필수** — 조건부 적용은 뷰 아이덴티티를 바꿔 SwiftUI가 보간을 포기한다.
  `Animatable`이라야 애니메이션 중 매 프레임 보간된 각도로 body가 재평가돼 스프링이 유지된다.
- **`!= 0` 정확 비교 금지** — 스프링이 정확히 0.0에 안착한다는 보장이 없다. 1e-9 잔여값에
  눌러앉으면 3D 레이어가 영구 승격된다. `abs(degrees) > tilt.activationEpsilon`을 쓴다.

### Rule
- **모션은 한 번에 하나만 강조**: 동시에 spring 두 개 이상 동작하면 정리 필요
- **0.5초 초과 금지 — 단, 반응 모션에 한한다.** `ease.long`이 상한선. 더 길면 사용자 의도와 어긋난다.
  이 상한은 **사용자 조작에 반응하는 모션**(드래그·선택·전환·hover)에 적용한다. 조작에 대한 응답이
  늦으면 앱이 굼떠 보이기 때문이다.
  **예외 — 소멸 애니메이션과 idle pulse.** 클릭 리플·스크롤·핀치처럼 *퍼지며 사라지는* 효과는
  반응이 아니라 잔상이다. 0.5초로 자르면 뚝 끊겨 보인다(현재 0.55~0.8s, `* speed`로 스케일).
  커서 호흡(idle pulse, 1.9s)도 같은 이유로 예외다 — 아래 "반복 모션" 항목이 이미 승인한 효과이므로
  그 주기까지 상한에 묶으면 발작하듯 보인다.
- **반복 모션 금지** — idle pulse 제외. 깜박이는 효과는 추가하지 말 것

## Iconography

**Rule (v0.6.0 갱신):** UI 영구 표시 영역(Radial menu, PreferencesView)은 **SF Symbols 전용**. emoji는 transient 텍스트(키스트로크 알림)에만. SF Symbols는 일관 선화 두께·macOS HIG 정렬·다크모드 자동 대응.

### Radial Menu 메인 sector (8종 — SF Symbol)

| Sector | SF Symbol | 의미 |
|---|---|---|
| 0 (12시) | `flashlight.on.fill` | Spotlight |
| 1 (1:30) | `plus.magnifyingglass` | Magnifier |
| 2 (3시) | `sparkles` | Effects (효과 묶음) |
| 3 (4:30) | `circle.dashed` | Ring size |
| 4 (6시) | `paintpalette.fill` | Color |
| 5 (7:30) | `square.on.circle` | Ring shape |
| 6 (9시) | `ruler.fill` | 좌표/각도 묶음 |
| 7 (10:30) | `keyboard.fill` | Keystroke |

### Radial Menu sub items (카테고리형만 — 값 선택형은 텍스트)

| Sector | Sub | SF Symbol |
|---|---|---|
| 효과 | 글로우 | `lightbulb.fill` |
| 효과 | 트레일 (branch) | `wind` |
| 효과 | 정지펄스 | `target` |
| 좌표/각도 | 좌표 | `viewfinder` |
| 좌표/각도 | 드래그각도 | `arrow.up.right` |

값 선택형 sub(반경/줌/색/시간/링크기/모양)는 icon=nil 텍스트 단독.

**트레일은 branch** — 자식 3개(없음 / 커서 트레일 / 코멧 테일)에서 하나를 고른다.
트레일과 코멧은 **배타**다: 둘 다 같은 색 streak라 함께 켜면 드래그 중 겹쳐 서로 뭉갠다.
`CursorSettings.TrailMode`가 배타를 타입으로 강제한다 (Bool 2개였던 v1.3.0 이전 설정은
`migrateLegacyTrailFlags`가 접어 넣는다 — 둘 다 켰다면 코멧 우선).

### 알림(Keystroke Overlay) — emoji 유지

알림은 1초 미만 transient text 오버레이. SF Symbol 인라인 합성보다 emoji가 한 단계 가벼움. 단, **알림 emoji와 radial menu icon은 같은 의미를 가리킴** (✏️ 그리기·🔦 스포트라이트 등).

## Notification Format

radial menu 등 사용자 액션의 알림은 단일 포맷:

```
[icon] [label] · [value-or-state]
```

예: `🔦 스포트라이트 · 켜짐`, `🔍 돋보기 · 2×`, `🎨 색상 · 파란색`

**Rule:** "·" (중점) 구분자 사용. 콜론·하이픈 X. value 없는 액션(인스펙터)은 `[icon] [label]`만.

## Decisions Log
| Date | Decision | Rationale |
|------|----------|-----------|
| 2026-05-30 | DESIGN.md 최초 작성 | radial menu 디자인 리뷰 deferred 작업. 클릭 ripple·드래그·radial accent가 ringColor 따라가게 통합 |
| 2026-05-30 | Spring vs ease 명확 분리 | Spring=물리 이벤트(클릭/드래그), ease=상태전이(페이드/토글). 혼용하면 모션이 일관되지 않음 |
| 2026-05-30 | 모든 강조 색은 ringColor follow | 사용자가 색을 정하면 시스템 전체가 그 색이어야 한다 — 효과별 색 분기 금지 |
| 2026-05-30 | 모션 상한 0.5초 | 발표 시 화면 위 효과가 1초 가까이 머물면 시청자 attention drift |
| 2026-05-31 | UI 영구 표시 영역 SF Symbols 전용 (v0.6.0) | radial menu emoji는 폰트별 렌더 차이·다크모드 부적합. SF Symbols는 macOS HIG 일관. 알림은 transient라 emoji 유지 |
| 2026-05-31 | 그리기 도구 모디파이어 매핑 (Shift=직선, Opt=화살표) | Sketch/Figma 컨벤션. 별도 도구 선택 UI 없이 즉시 전환 — 발표 중 thought interruption 최소화 |
| 2026-05-31 | 그리기 stroke 색 startShape 캡처 후 고정 | 진행 중 색 변경 따라가면 그라데이션 발생 — 의도 없는 시각 결과. 한 stroke = 한 색이 직관적 |
| 2026-05-31 | `effectiveRingColor` 단일 source (DRY) | 색 따르는 효과 3+곳(클릭·radial·그리기) 추가하며 logic 중복 위험. `CursorSettings.effectiveRingColor` 통과 의무화 |
| 2026-05-31 | 그리기 토큰화 (`Tokens.Drawing`) | DESIGN.md "토큰 외 하드코딩 금지" 정책 일관 적용. lineWidth/arrowHead 등 향후 조정 단일 지점 |
| 2026-05-31 | v0.7.0 그리기 도구 7종 확장 | 발표 시연 패턴 보강 — 사각형/타원(코드/UI 박스), 형광펜(영역 강조), 번호 뱃지(step 설명). 모디파이어 우선순위는 specific(combo) > general(single) |
| 2026-05-31 | 두께를 shape per-capture (lineWidth) | 두께 조절 후에도 이전 도형 영향 없음. 색 캡처 정책(2026-05-31)과 동일 패턴 |
| 2026-05-31 | Undo는 1 step만 (stack 없음) | 발표 중 직전 실수 정정이 주 용도. redo/multi-step undo는 과한 복잡도, 잘못되면 ESC clear |
| 2026-05-31 | 그리기 도구박스 영구 표시 (v0.7.0) | 모디파이어를 외워야만 도구 전환 가능했던 v0.6.0 문제 해소. 클릭 선택 + drag 위치 이동 + 단축키 hint = 입문자·고급자 양립. UI 한 곳에서 도구·두께·색 통합 |
| 2026-05-31 | 단축키 숫자 1~7 = 색 전용 예약 (⌃⌥C / ⌃⌥H로 cycle 이동) | 색이 늘어날 때마다 cycle 키를 옮기는 brittleness 제거. 숫자=색, 알파벳=cycle convention 확립. ⌃⌥0=색순환·⌃⌥7=모양순환 → ⌃⌥C(Color)·⌃⌥H(sHape)으로 마이그레이션, ⌃⌥7은 흰색에 할당 |
| 2026-05-31 | 도구박스 selection vs 색 채널 분리 (Option B) | 기존 `accent.opacity(0.9)` fill 배경 → 색이 큰 면적 차지하므로 ringColor 변경 시마다 glyph/ring luminance 매칭 필요. 색은 외곽 ring(작은 면적)에만 두고 selection은 고정 `white.opacity(0.18)` surface tint로 표시 → ringColor 무관하게 가독성 안정. `needsDarkText` 분기 toolButton/thicknessButton에서 제거 (colorButton은 본질이 색 표시라 유지) |
| 2026-05-31 | `Color.needsDarkText` 헬퍼 (WCAG luminance) | yellow/cyan/white 위 흰 텍스트 invisible 패치를 위해 `L = 0.299R + 0.587G + 0.114B > 0.6` 단일 source. 도구박스 colorButton hint·DrawnShapeView badge 텍스트가 공유. 새 밝은 색 추가 시 분기 자동 적용 |
| 2026-06-01 | radial menu 2단계 계층 + 메인 아이콘화 (v1.2.x) | 환경설정 수준 설정을 라디얼에서 빠르게 — sub를 leaf/branch 트리로, branch는 더 drag해 자식(subSub) 펼침. 메인 wedge는 아이콘만(라벨 중심 컨텍스트로) + 거리 토큰 축소(mainOuter 150→102, subOuter→174, subSubOuter 236)로 2단계인데도 반경은 기존보다 작게. fan span은 항목 수 대신 라벨 내용 폭 기반(긴 라벨 겹침 방지). 거리→sector/sub/subSub 분류는 순수함수 `RadialHitTest`로 분리(unit test). |
| 2026-06-01 | branch/leaf 시각 구분 (`sub.branch` tint) | 둘 다 sub 텍스트라 한눈에 안 구분됨. branch에 옅은 accent(0.22) 배경 + 바깥 chevron으로 "펼칠 수 있음"을 명시. leaf는 어두운 단색. sector(아이콘)/branch(tint+chevron)/leaf(단색) 3계층 시각 위계 |
| 2026-06-01 | 등장/퇴장 순차 애니 + 잡아끌기 이동 | 한 번에 나타나면 평면적 — 12시→시계방향 순차(scale+fade), 닫을 땐 역순으로 "고급" 인상. 외곽 가이드 원은 미리 안 그리고 마지막에. 잡아끌기는 clamp 없이 모니터 union(인접 모니터 넘김, 빈 방향 거부) — 발표 중 메뉴 위치 재배치 |
| 2026-06-01 | 마지막 확장 영역 이탈 = 닫기 (일관) | leaf는 sub 영역 너머, branch는 subSub 영역 너머로 끌면 닫기(✕). "더 갈 데 없는데 바깥으로 = 닫힘"이 leaf/branch 공통. 중심 dead zone엔 `surface.veil` 배경 추가 — 흰 배경에서도 흰 ✕/라벨 가독 |
| 2026-06-02 | 항목 dwell 설명(도움말 툴팁) | 아이콘만 있는 메인 wedge·축약 라벨로는 각 항목이 뭘 하는지 입문자가 알기 어려움. 항목 위에 `dwellDelay`(0.6s) 머무르면 하단 캡슐로 설명 한 줄 — 빠른 조작은 방해 없이(머물러야만 등장), 학습은 보조. 설명은 sector/branch/토글 leaf에만 두고 색·숫자 leaf는 상위 sector 설명으로 폴백(자명한 항목까지 문구 늘리지 않음). first-5 help line과 자리 공유 → 설명 표시 중 help 양보 |
| 2026-07-12 | 링 틸트 0에서 3D 레이어 해제 (`RingTilt`) | 커서 링 고스트 잔상 완화. `rotation3DEffect`를 항상 걸면 CALayer가 3D(non-affine) 레이어로 승격돼 컴포지터가 stale 픽셀을 남긴다는 **가설**(확정 아님 — DESIGN.md "Tilt" 참고). 조건부 적용엔 함정 2개: 뷰 아이덴티티가 바뀌어 스프링 보간이 죽으므로 `Animatable` 필수(슬로모션 빌드로 실측), 스프링이 정확히 0.0에 안착한다는 보장이 없으므로 `!= 0` 대신 epsilon. 틸트 상수 4종 `Tokens.Tilt` 이관 |
| 2026-07-12 | 트레일 경로를 Catmull-Rom 곡선으로 + `lineCap: .butt` | ~15Hz 샘플링(66ms)에 직선(`addLine`) 연결이라 빠른 손동작이 각진 폴리라인으로 보였다. 샘플링을 올리는 건 CPU만 쓰고 폴리라인은 그대로 — 근본 해법은 점을 **지나는** 곡선(보간 스플라인). 부수 효과로 `.round` 캡을 버릴 수 있게 됐다: Catmull-Rom은 접선 연속(C1)이라 이음새 butt 캡이 정확히 맞닿아 겹치지 않는다 → 캡 겹침으로 알파가 이중 합성돼 샘플마다 찍히던 **밝은 점**이 사라짐. `TrailView`/`CometTailView` 중복은 `TrailCanvas` + `Tokens.TrailStroke`로 통합 |
| 2026-07-12 | 트레일·코멧 배타 (`TrailMode`) | 둘 다 같은 색 streak라 함께 켜면 드래그 중 겹쳐 서로 뭉갠다. Bool 2개 → `enum TrailMode { none, cursor, comet }`로 **배타를 타입으로 강제**(규칙으로 두면 새 진입로에서 샌다). 라디얼 "트레일"은 3선택 branch로. 레거시 Bool은 `migrateLegacyTrailFlags`가 접어 넣는다(둘 다 켰다면 코멧 우선) — `@Persisted`가 wrapper init에서 즉시 읽으므로 `CursorSettings` 생성 **전**(`main.swift`)에 실행 |
| 2026-07-14 | 드래그 화살표·인스펙터 캡슐을 `surface.panel`로 (0.6/0.72 → 0.85) | 둘 다 흰 텍스트를 얹는데 "텍스트 얹는 surface ≥ 0.78" Rule을 어기고 있었다(하드코딩 리터럴). 밝은 바탕화면 위에서 뒷글씨가 비쳐 라벨과 섞인다 — 불투명도는 스타일이 아니라 가독성 장치다. 신규 토큰 없이 기존 `surface.panel`(알림 캡슐과 같은 성격: 임의 배경 위 텍스트 캡슐) 재사용 |
| 2026-07-14 | 모션 0.5초 상한을 **반응 모션**으로 한정 (소멸 애니메이션·idle pulse 예외) | 상한의 근거(2026-05-30)는 "효과가 오래 머물면 시청자 attention drift"이고, 실질은 **조작 응답 지연**을 막는 것이다. 그런데 클릭 리플·스크롤·핀치처럼 퍼지며 사라지는 잔상(0.55~0.8s, `* speed`)과 커서 호흡(1.9s)까지 묶으면 효과가 뚝 끊기거나 발작하듯 보인다. 코드 13곳이 상한을 넘고 있었고 **그중 10곳이 이 예외군** — 규칙이 현실을 못 담아 사문화된 상태였다. 코드를 규칙에 맞추는 대신 규칙의 적용 범위를 명시. 남은 2곳(speed glow 0.7s·perspective warp 0.6s)은 진짜 반응 모션이라 별도 판단 대기 |
| 2026-07-12 | 그리기 색을 링 색과 분리 (`drawingColor`) | **2026-05-30 "모든 강조 색은 ringColor follow" 정책의 예외.** 그리기는 annotation 도구라 발표 중 색을 자주 바꾸는데, 그때마다 커서 링까지 바뀌면 링이 시각 앵커 역할을 못 한다. 그리기 모드 중의 모든 색 조작(툴바 dot·`⌃⌥1~7`·`⌃⌥C`)이 `drawingColor`로 간다 — 툴바만 바꾸면 그리는 중 `⌃⌥2`가 펜은 두고 링만 바꿔 앞뒤가 안 맞는다. 라디얼의 "링 색" sector는 라벨이 명시적이라 계속 `ringColor` |
| 2026-07-13 | 라디얼 메뉴 강조색을 흰색 고정 (ringColor 미추종) | **2026-05-30 "모든 강조 색은 ringColor follow" 정책의 두 번째 예외.** 그 정책은 클릭 ripple·드래그·트레일 같은 **커서 효과**를 위한 것이고, 라디얼 메뉴는 UI **크롬**이다. 크롬까지 물들이면 노랑·흰색·시안을 고른 순간 선택된 wedge(accent 0.9) 위에 흰 라벨(white 0.95)이 얹혀 안 보였다. 함께 고친 구조 결함: wedge가 `.fill()` 하나만 그려서 "현재값"·"branch" 상태는 어두운 바탕 없이 반투명 tint만 바탕화면 위에 얹혔다 — 흰 문서 위에선 옅어져 라벨이 또 묻혔다. 이제 어두운 바탕을 먼저 깔고 tint를 얹으며, 밝아지는 tint(current 0.55 / selected 0.92)엔 라벨을 검정으로 뒤집는다. 강조색이 고정이라 뒤집는 조건도 고정 — `needsDarkText` 런타임 판정 불필요 |
| 2026-07-13 | 라디얼 중 idle 억제 (링을 설정 그대로 유지) | 라디얼은 링 설정을 바꾸는 UI인데, 항목을 읽거나 고르려고 커서를 멈추면 idle이 발동해 링이 페이드 아웃(`isCursorVisible=false`)되고 글로우가 세지고(1.7) 펄스까지 튀었다 — 변경 결과를 확인하려는 순간에 링이 변해 확인이 불가능했다. 메뉴 중엔 idle 스케줄을 억제하고(`scheduleIdleAndGlow` 조기 반환), 열리는 순간의 잔여 idle 상태를 청소한다(`restoreRingForRadialMenu`). 억제만으로는 부족하다 — 이미 꺼진 링을 켜주진 않기 때문. 닫힘은 `$isRadialMenuActive` 구독으로 idle 타이머를 재개(ESC로 닫고 손 떼면 마우스 이동이 없어 재개 계기가 없다) |
| 2026-07-26 | 드래그 deadband를 `Tokens.Interaction.dragDeadband`로 승격 (Radial에서 이전) | mouse-up 클릭 효과가 클릭/드래그를 가르는 이동 임계값으로 `Radial.longPressDeadband`(5pt)를 재사용했다. 값·의미(제자리 press면 클릭, 초과 이동이면 드래그)는 정확히 같지만, 일반 클릭 효과 코드가 `Tokens.Radial.*`를 참조하면 라디얼 메뉴와 무관한 경로에 라디얼 네임스페이스가 새어 다음 독자를 혼란시킨다. 같은 물리 임계값이라 **단일 출처는 유지**하되(둘을 각자 5pt 리터럴로 두면 한쪽만 튜닝될 때 갈라진다), 캐노니컬을 중립 네임스페이스 `Interaction.dragDeadband`로 옮겼다. `Radial.longPressDeadband`는 이 값을 참조하는 alias로 남겨 라디얼 호출부(long-press cancel)는 의미 있는 지역 이름을 그대로 쓰고 코드 변경 0 — 라디얼 동작 무영향. 두 용도의 민감도를 실제로 분리해야 하면 그때 별도 토큰으로 쪼갠다(현재는 의도된 결합) |
| 2026-07-26 | ⚠️ **[일부 SUPERSEDED — 2026-07-26 매체 전환]** "버튼 뗄 때" 클릭 효과를 press-release(수축→확장)로 + `Tokens.ClickPress` | *(press-release의 방향(수축→확장)은 유효하나, **후광 인디케이터 매체**·`startScale`/`holdScale`/`opacity` 토큰·"후광↔파동 seam 단일 출처"는 아래 매체 전환으로 폐기.)* mouse-up 모드가 뗌 순간 파동만 튀어 누름↔뗌의 인과가 끊겼다. 이제 누를 때 눌림 인디케이터가 `startScale`(1.6)에서 `spring.snap`으로 `holdScale`(0.4)까지 수축해 유지되고, 뗄 때 같은 지점에서 파동이 `holdScale`→`startScale`로 확장하며 이어받는다 — 파동을 거꾸로 재생한 것이 눌림이다. handoff 정합을 위해 `holdScale`을 `LeftClickRippleView`의 파동 시작 배율과 **단일 출처**로 묶었다(리터럴 0.4 → `ClickPress.holdScale`, 파동 뷰가 이 토큰을 참조). `startScale`은 파동 최대 배율(single 1.6)을 mirror, `opacity`(0.5)는 유지 중 은은한 흰색. 수축=물리라 `spring.snap`, 드래그/라디얼 취소 페이드=상태전이라 `ease.medium` 재사용 — 새 모션 토큰 없음. base 52pt·lineWidth 2.5는 3개 파동 뷰가 공유하는 **기존 미토큰화 값**이라 이번엔 mirror만 하고 승격은 범위 밖(향후 `Tokens.Effect` 치수 그룹으로 별도 정리). 네임스페이스 방향(모드 무관한 파동 뷰가 release 전용 `ClickPress`를 참조)은 감수한 트레이드오프 — 둘은 같은 클릭 효과 가족이라 dragDeadband(이종 subsystem)만큼의 leak은 아니다 |
| 2026-07-26 | ⚠️ **[SUPERSEDED 전체 — 2026-07-26 매체 전환(후광 폐기)]** press 인디케이터 시각 강화 — `pressHoldScale` 분리 + 값·모션 튜닝 (위 press-release 후속) | *(후광 인디케이터 크기 튜닝 — 매체가 커서 링으로 바뀌며 `pressHoldScale`·후광 seam 수렴 전부 폐기. 역사 기록으로 보존.)* 유지 크기가 `52 × holdScale(0.4)` ≈ 21pt라 커서 링(기본 medium 54pt) 안에 완전히 묻혀 "누를 때 수축→유지"가 인지되지 않았다. 유지 크기를 파동 시작 seam(`holdScale`)에서 **분리**해 독립 토큰 `pressHoldScale`(1.3, ≈68pt 후광)로 키웠다. seam 자체(`holdScale`=0.4)는 불변이라 파동(가장 빈번한 좌클릭 효과)의 배율 구간을 손대지 않는다 — 유지 크기를 키우려 `holdScale`을 키우는 대안은 파동 확장 구간을 뭉갠다. 대신 뗄 때 인디케이터를 seam으로 **수렴**시켜(removal scale 계수 = `holdScale / pressHoldScale`, 퇴장 끝 절대 크기 = `52 × holdScale` = 파동 시작과 정확 일치) 1회차에 비준한 "`holdScale` = 파동 시작 = 단일 출처" 결합을 **깨지 않고 재사용**한다. 함께: `startScale` 1.6→1.8(`pressHoldScale`과 격차를 벌려 "줄어드는 동작" 인지 — 파동 peak mirror 근거는 폐기, 등장 배율은 이제 독립), `opacity` 0.5→0.85(밝은 배경 가독), 수축 모션 `spring.snap`(0.1s)→`spring.drag`(0.25s: snap은 너무 빨라 수축이 안 보였다, 둘 다 spring=물리·상한 0.5 이내). 새 모션 토큰 없음. **색은 흰색 유지(Passive)로 확정** — 아래 항목 |
| 2026-07-26 | ⚠️ **[SUPERSEDED 전체 — 2026-07-26 매체 전환(press=커서 링, 색=ringColor)]** press 유지 인디케이터 색 = 흰색 고정 (Passive로 판정) | *(별도 후광 뷰가 존재할 때의 색 판정 — 매체가 커서 링으로 흡수되며 무의미해졌다. 이제 press=링이니 색은 당연히 ringColor. 역사 기록으로 보존.)* 유지 인디케이터가 opt-in·지속 신호라 Active(ringColor follow)로 볼 여지가 있었으나 **Passive(흰색)로 확정**. 결정적 근거: 인디케이터는 좌클릭 파동의 **누름 절반**이고, 뗄 때 그 파동으로 수렴하는데 파동은 Color Rule상 Passive(흰색, 가장 빈번한 액션이라 ringColor와 비경쟁)다. 인디케이터를 ringColor로 하면 뗌 seam에서 컬러→흰 crossfade가 생겨, 기하 연속성(holdScale 단일 출처·seam 수렴)을 공들여 만든 바로 그 지점에 **색 불연속**이 생긴다 — 색 연속성은 기하 연속성과 일치해야 한다. 또한 release 모드에서도 좌클릭은 가장 빈번한 액션이라 Passive 규칙의 취지("빈번한 액션은 ringColor와 비경쟁")가 그대로 적용된다. Active 예시(드래그 glow·magnifier border·anchored line)는 초 단위 지속하는 독립 modal 상태인 반면, press-hold는 sub-second 클릭 lead-in이다. 구현은 `ClickPressView(color:)` 인자로 색을 주입받아(call site `.white`) 규칙이 바뀌면 1곳 교체로 대응 가능하게 열어 뒀으나, 이 결정으로 **흰색 확정** |
| 2026-07-26 | **press 표현 매체를 별도 후광 링 → 커서 링 자체로 전환** (`Tokens.ClickPress` 재정의) | 후광 인디케이터(`ClickPressView`, ≈68pt 흰 링)는 커서 링과 별개의 **두 번째 링**이라, 뗄 때 후광이 파동으로 수렴하는 seam(위 두 항목)을 정교하게 맞춰도 "경쟁하는 이중 링"으로 보일 위험이 남았고 큰 링(large/xlarge) 사용자에겐 후광이 링 안에 묻혔다. 사용자 결정으로 매체를 **커서 링 자체**로 바꿨다: 누를 때 링이 `pressScale`(0.85)로 수축해 **유지**, 뗄 때 `releaseScale`(1.12)로 확장 pulse 후 복귀, 드래그 전환 시 확장 없이 조용히 복귀. 매체가 하나의 링으로 흡수되며 (a) 후광 토큰 4개(`startScale`/`pressHoldScale`/`holdScale`/`opacity`)·`ClickPressView`·`EffectsState.PressIndicator`가 전부 제거되고, (b) 위 두 항목의 "후광↔파동 seam 단일 출처"(`holdScale`) 결합이 해제돼 `LeftClickRippleView`의 파동 시작 배율이 뷰 고유 리터럴 0.4로 환원됐다(파동 뷰는 이제 press와 무관 — 결합 해제가 정당), (c) "색=흰색 고정(Passive)"이 무의미해졌다 — press가 커서 링이니 색은 당연히 ringColor. 배율은 `ringClickScale` 채널 재사용(클릭 pulse·snap-back과 동일), 모션은 수축 `spring.drag`·확장 `spring.bounce`+`spring.return`·취소 `ease.medium` **전부 기존 재사용**이라 새 모션 토큰 0. `releaseScale`(1.12)는 `endDrag` snap-back 확장 정점(1.12)과 값·성격이 같으나, ClickPress 네임스페이스를 드래그 코드가 참조하는 leak을 피하려 지금은 별도 상수로 두고 값 일치만 토큰 주석·ClickPress Rule에 명시(진짜 단일출처화는 endDrag 스프링 리터럴까지 함께 토큰화하는 별도 부채로 이월). press 상태는 `EffectsState` 큐 → `CursorRuntimeState`(커서 위치·motion 소속)로 이동 |
| 2026-07-26 | "버튼 뗄 때" 표현에 **좌우 여닫이 틸트** 추가 + `ClickReleaseStyle` 배타 스타일 (`tilt.pressSwing` 30°) | 3회차의 커서 링 축소·확대(scale) 외에 **대안 표현**으로 좌우 여닫이(Y축 회전)를 더하고, 두 표현을 `CursorSettings.ClickReleaseStyle`(scale/tilt) enum으로 **배타 택일**하게 했다. 누를 때 링이 문처럼 Y축으로 열려 유지 → 뗄 때 닫힘. **축 처리:** 기존 tilt(warp/click)는 X축(`(1,0,0)`)인데 여닫이는 Y축(`(0,1,0)`)이라 별개 채널이 필요했다. `RingTilt`에 `axis` 파라미터(비-animatable)를 더하고 `CursorRingView`에 **두 개의 독립 RingTilt 모디파이어**(X축 warp+click / Y축 pressSwing)를 건다 — 각각 epsilon 게이팅되므로 둘 다 rest면 `rotation3DEffect`가 하나도 안 걸려 **고스트 잔상 완화가 유지**되고(2026-07-12 결정 불변), 한 축만 활성이면 그 축만 3D 승격, 겹치면 합성. 단일 `AnimatablePair` 모디파이어 대신 두 모디파이어인 이유: X 경로(warp/click)를 문자 그대로 안 건드려 회귀 위험 0. **배타는 값으로 보장:** 순수함수 `pressHoldTargets(style:)`가 `.scale`→`(0.85, 0°)` / `.tilt`→`(1.0, 30°)`로 **정확히 한 채널만** rest에서 벗어나게 반환(`beginRingPress`가 매 press에 두 채널 세팅 → 이전 스타일 잔여 자동 정리). **모션:** 열림/닫힘은 `spring.drag` **대칭**(scale의 확장 pulse `spring.bounce`+`spring.return`과 달리 overshoot 없음 — 문은 튕겨 열리지 않는다), 취소 `ease.medium` — 전부 기존 재사용, **새 모션 토큰 0**. **토큰 배치 판단(guardian):** 여닫이 각도(30°)는 처음 `ClickPress.tiltDegrees`로 제안됐으나 **`Tokens.Tilt.pressSwing`으로 이동**했다 — (1) rotation3DEffect 각도라 warp/click/doubleClick과 같은 vocabulary, (2) 렌더 시 `Tilt.perspective`·`Tilt.activationEpsilon`을 X축과 **공유**하므로 그 옆에 있어야 결합이 드러난다, (3) 값의 근거("warp보다 얕고 click보다 깊은")가 Tilt 형제와의 상대 비교, (4) 이 코드베이스는 토큰을 feature가 아니라 visual dimension으로 묶는다. `pressScale`/`releaseScale`은 scale 채널 값이라 `ClickPress`에 잔류. 값 30°는 doubleClick(28)보다 살짝 깊고 warp(32)보다 얕은 "확실히 열린 문"으로 비준 |
| 2026-07-26 | "버튼 뗄 때" scale·tilt에 **강도/각도/방향 조절** 추가 — 고정 스칼라를 "기본값 + 범위"로 재구성 (`ClickPress` 스칼라 2개 → 범위 5개, `Tilt.pressSwingMin/Max` 추가) | 4회차의 고정 배율(scale)·고정 각도(tilt)를 설정으로 뺐다. scale=**강도** 1개(수축 깊이+확대 정점을 함께 비례 조정), tilt=**각도** 1개 + **방향**(좌우 Y축 / 상하 X축) 2택. UI 라벨 "좌우 여닫이"→"기울임"(enum case `tilt`는 코드 호환 유지). **토큰 범위 재구성(guardian 비준):** 스칼라 `pressScale`(0.85)/`releaseScale`(1.12)를 **제거**하고 `pressScaleMin/Max`(0.75/0.95)·`releaseScaleMin/Max`(1.06/1.18)·`scaleIntensityDefault`(0.5)로 대체. endpoint를 **대칭 배치**(press ±0.10 / release ±0.06)해 **강도 0.5가 정확히 legacy 중점**(수축 0.85 / 확대 1.12)이 되게 했다 — 슬라이더를 안 건드리면 4회차와 픽셀 동일. 순수함수 `scaleTargets(intensity:)`가 하나의 강도로 두 채널을 선형 보간하고(강도 clamp), `test_defaultIntensityMatchesLegacyValues`가 0.5→0.85/1.12를 코드로 고정한다. `Tilt.pressSwing`(30°)은 **기본값 역할로 재해석**하고 `pressSwingMin`(10°)/`pressSwingMax`(45°) 범위를 추가 — 각도는 여전히 Tilt vocabulary라 같은 집에 산다(perspective·activationEpsilon 공유). 45°가 warp(32°)를 넘을 수 있으나 press는 별개 채널이라 무방. **방향 배타:** `pressHoldTargets`가 `(scale, tiltX, tiltY)` 세 채널 중 **정확히 하나만** rest 이탈(scale / tiltY(좌우) / tiltX(상하)) — 상하 press는 X축이라 기존 젤리 X 채널과 lifecycle(일시 vs 유지)·구동(`.animation` vs `withAnimation`)이 달라 **별개 채널 `ringClickTiltX` + 별개 모디파이어**로 뒀다(좌우 Y와 대칭). **releaseScale 앵커 재서술:** 스칼라 `releaseScale`이 사라져 "releaseScale == endDrag 1.12" Rule의 앵커가 없어졌으나, 관계는 **기본 강도에서 성립**(`scaleTargets(0.5).release == 1.12`)하도록 Rule을 재서술 — 확대 정점이 이제 강도의 함수라 endDrag가 참조하기엔 더 부적절해져 별도 상수 유지 근거가 강화됐다. **하드코딩 감사:** 각도 슬라이더 `in:`은 `Tokens.Tilt.pressSwingMin...Max`(토큰), 강도 슬라이더 `in: 0...1`은 정규화 %라 시각 치수가 아니어서 리터럴 정당. 신규 R·B·A 0건. **새 모션 토큰 0**(전부 재사용). scale↔tilt 배타·색 규칙은 3·4회차 결정 그대로 |
| 2026-07-26 | "버튼 뗄 때" **조절 범위 확대**(기울임 90° / 강도 0.5 앵커 piecewise) + **기본 ON** + 6회차 dead token 제거 | 5회차 슬라이더의 조절 범위를 넓혔다. **(1) 기울임 각도:** 상한 `pressSwingMax` 45°→**90°**(링이 완전히 옆으로 서는 "활짝 열린 문"), 기본 `pressSwing` 30°→**45°**(min 10° 유지). 45°/90°가 warp(32°)를 넘지만 press는 별개 X/Y 채널이라 무방(4·5회차 계승). **(2) 강도(scale):** 슬라이더 최대에서 더 깊은 수축(강도 1 → 0.60)·더 큰 확대(강도 1 → 1.30). 단 **기본값(강도 0.5)은 legacy(0.85/1.12) 불변** — 범위를 넓히면 5회차의 선형 매핑은 중점이 legacy에서 벗어나므로, 매핑을 **강도 0.5 고정 앵커 piecewise 선형**으로 재설계했다. `ClickPress` 스칼라 2점(Min/Max)→**3점**: `pressScaleMin`(0.60)/`Anchor`(0.85)/`Max`(0.95), `releaseScaleMin`(1.06)/`Anchor`(1.12)/`Max`(1.30). `scaleTargets(intensity:)`가 `[0,0.5]`·`[0.5,1]` 두 구간을 각각 보간하고 앵커=seam=강도 0.5를 legacy에 고정한다(`test_defaultIntensityMatchesLegacyValues`가 0.85/1.12 코드 고정). **naming = 값 순서(guardian 비준):** `Min`/`Max`를 값 크기로 붙여 press/release 모두 `Min<Anchor<Max`(형제 `pressSwingMin/Max` 관례). 강도 순서로 명명하면 press에서 Min(0.95)>Max(0.60) 숫자 역전이 생겨 버그처럼 읽히므로 value-ordering 유지 — 상수명 스왑 없음. **앵커=legacy 승격:** 5회차엔 확대 정점 앵커(1.12)가 스칼라였다가 사라졌었는데, 이제 명시 토큰 `releaseScaleAnchor`(1.12)로 다시 승격돼 endDrag 1.12 관계 Rule의 앵커를 코드가 갖는다. **(3) `clickEffectOnRelease` 기본값 false→true(사용자 결정):** "버튼 뗄 때 표시"가 신규 설치 시 기본 ON. @Persisted default라 기존 사용자(저장값 있음)는 그대로 유지되고 신규 설치·미설정만 ON — 강제 ON 아님. 시각 수치 아닌 동작 기본값이라 토큰 무관. **(4) 6회차 dead token 제거:** 6회차 기본 클릭 틸트(`triggerClickPulse` 젤리 X축) 제거로 사용처 0건 dead가 된 `Tilt.click`(18°)·`Tilt.doubleClick`(28°)을 제거(grep 0건 재확인). `totalTilt = warp + click` 서술을 `totalTilt = warp`로, DesignTokens/DESIGN.md Tilt 표·doc 동기화. **새 모션 토큰 0**(piecewise는 값 매핑). 신규 R·B·A 0건(변경분 감사) |
| 2026-07-26 | "버튼 뗄 때" press-release를 **우클릭에도 확장 — 좌우 미러** (좌=정방향, 우=반사, **새 토큰 0**) | 지금까지 좌클릭 전용이던 press-release(scale/tilt)를 우클릭에도 적용하되 좌우 **미러**로 구분한다. 설정(스타일·강도·각도·방향)은 좌우 **공유**하고 미러 변환만 다르다. **미러 = rest 기준 반사:** scale은 rest 1.0 기준 `2−s`(좌 수축 0.85/확장 1.12 ↔ 우 확대 1.15/수축 0.88), tilt은 rest 0° 기준 `−a`(좌↔우 반대 방향 열림, 축 동일, 닫힘은 좌우 공통 0°). 순수함수 `mirrorScale`/`mirrorAngle`/`mirrorTargets` + `pressHoldTargets(…, mirrored:)`·`releaseRingPress(…, mirrored:)`(우=`true`). **새 토큰 0 판정(guardian 확인):** 반사 기준점 `1.0`(scale)·`0°`(tilt)은 rest = **항등(identity) 값**이라 디자인 수치(색·간격·모션·거리)가 아니라 수학 상수다 — `2−s`의 2도 반사식(`1+(1−s)`)의 결과이지 튜닝 가능한 시각 파라미터가 아니다. 미러가 만드는 실제 값(1.15·0.88·−45° 등)은 전부 기존 토큰(`pressScale*`/`releaseScale*`/`pressSwing*`)의 반사라 별도 승격하면 "같은 값의 두 출처"가 되어 정합이 깨진다 → **토큰 추가 없음**(`DesignTokens.swift` 무변경, 이 결정으로 **DESIGN.md 2곳만** 동기화: ClickPress 미러 원리 서술 + 이 로그). **XOR 불변 좌·우 성립:** 반사는 rest를 고정점으로 하는 involution이라(`2−s=1⟺s=1`, `−a=0⟺a=0`) 어느 채널이 활성인지는 안 바꾸고 값 방향만 뒤집는다 → 좌·우 모두 정확히 한 채널만 rest 이탈(`test_mirrorPreservesExclusiveChannel`이 스타일×축×강도×각도 전수 XOR + 두 틸트축 동시금지를 코드 고정). **재사용 모션:** `spring.drag`(수축·열림·닫힘)·`spring.bounce`+`spring.return`(scale pulse)·`ease.medium`(취소)·`interaction.dragDeadband`(우클릭 제자리/드래그 판정) — 전부 좌클릭이 쓰던 값, 새 모션 토큰 0. **미러 방식의 시각 일관성:** 좌우가 같은 설정·같은 표현 vocabulary를 공유하고 변환(반사)만 다른 구조라, 좌우를 별도 값으로 튜닝할 여지를 원천 차단한다 — 한 곳을 조정하면 반대편이 수학적으로 따라오므로 갈라질 수 없다. 색 규칙 무관(press 매체가 커서 링 하나, 방향만 반전). 기본 즉시 모드의 우클릭 파동(`isRight` 색 구분·`triggerClickPulse`)은 무변경 |
| 2026-07-26 | glow 렌더 리터럴을 `Tokens.Glow`로 승격 + **글로우 강도 조절** 도입 (`glow.*` 표 신설) | 커서 링 3겹 shadow glow의 불투명도 계수(0.9/0.5/0.2)·반경 배율(0.9/2.2/4.0)·glowBase 식(선두께×0.8+4)이 `OverlayContentView` shadow 모디파이어에 **전부 리터럴**로 박혀 있었다(토큰 없음, DESIGN.md에도 glow 표 부재). 강도 슬라이더를 붙이며 이 값들을 `Tokens.Glow`로 승격하고(**값 그대로 — 픽셀 동일**) DESIGN.md에 Glow 표를 신설. **강도(`glowIntensity`, 기본 1.0, 범위 0.3~2.0)는 baseline 불투명도에만 곱하고 반경은 안 건드린다** — 강도는 glow의 *세기(밝기)*, 반경은 idle 배율(`glowMultiplier`)이 담당하는 *퍼짐(reach)*으로 분리. 구조 `최종 = baseline(계수×강도) × glowMultiplier`라 강도를 바꿔도 idle 펄스·speed glow(#14)의 상대 강화가 유지된다. speedBoost도 glowM에 포함된 동적 성분이라 강도와 함께 스케일된다. **기본값 1.0 = 픽셀 동일 앵커**(계수에 1.0 곱): 순수함수 `CursorRingView.glowLayerOpacity`가 강도 1.0에서 legacy 식 `min(1, 계수×링불투명도×glowM)`과 전수 비교로 항등(`test_defaultIntensity_matchesLegacyFormula`, 1e-12 이내). 상한 2.0에서 inner 겹은 강도 ~1.1에 saturate하나 넓은 mid/outer 겹이 세기 인지를 이어간다(실기기 육안 튜닝 여지). glow 계산은 static 순수함수로 분리(View는 호출만), 새 모션 토큰 0 |
| 2026-07-26 | **클릭 왜곡 제거** — velocity stretch 속도 완전 비례화(baseline 제거) + 젤리 토글·강도 (`Tokens.VelocityStretch` 신설) | "마우스를 고정하고 클릭해도 커서 링이 가끔 타원으로 왜곡"되던 버그. 원인은 velocity stretch가 `isDragging`만 켜지면(트랙패드 클릭의 미세 이동 포함) 속도 0에도 baseline 타원(x=1.05/y=0.95)을 걸었던 것. **속도 완전 비례화**로 baseline을 제거 — 속도 0이면 (1.0,1.0)=원, 빠를수록 타원. **max stretch(정점)는 보존**: 신 계수 `x=1.0+0.50·r` / `y=1.0−0.30·r`는 r=1에서 (1.5, 0.7)로 이전 max(1.05+0.45 / 0.95−0.25)와 **픽셀 동일** — baseline만 제거하고 정점은 유지(회귀 없음). 하드코딩 리터럴(1.05/0.45/0.95/0.25 → xDeviation 0.50 / yDeviation 0.30)을 `Tokens.VelocityStretch`로 승격 — 이전엔 DESIGN.md에 velocity stretch 토큰 표가 아예 없었다(신설). **젤리 토글·강도 노출:** `isVelocityStretchEnabled`(기본 ON=현행)·`velocityStretchIntensity`(기본 1.0=픽셀 동일 앵커, 범위 0.0~2.0, 강도 0=원, 2.0=2배 과장). 강도 min이 0.0인 건 glow(0.3)와 달리 "편차 0=원"이 연속적으로 의미 있어서다(완전 off는 토글, 강도 0도 원까지 연속). **deadband 미적용:** `isDragging`을 늦추면 트레일·각도 라벨 등 다른 드래그 효과 시작도 함께 늦어지고, baseline 제거만으로 왜곡이 완전 해결되므로 `MouseEventMonitor`는 무변경. **정규화 분모 1000은 미토큰화 유지** — #14 Speed Glow와 `body`에서 단일 변수(`velocityRatio`)를 공유해 코드상 한 리터럴이라 갈라질 수 없다(토큰화는 Speed Glow 전체 부채 정리로 이월, 위 Velocity Stretch Rule 참조). 매핑은 순수함수 `velocityStretch`(unit test로 속도0=원·기본강도max=legacy 픽셀 동일 고정). 새 모션 토큰 0. 신규 R·B·A 0건 |
| 2026-07-26 | **커서 링 채움 스타일 5종** + `Tokens.RingFill` 신설 (gradient는 ⚠️사용자 승인 대기) | 모양(`RingShape`)과 **직교**하는 새 시각 차원 "채움·장식 스타일"(`RingFillStyle`)을 추가. solid(기본·현행)/dashed/dotted/radialTicks(원 전용 다이얼 눈금)/gradient. **토큰 7개 비준**: dash 리듬 `dashOnFactor`(2.2)/`dashOffFactor`(1.4)는 `strokeStyle`에 박혀 있던 리터럴 `[lw*2.2, lw*1.4]`를 그대로 승격 — 값 무변경이고, borderStyle 대시와 fillStyle `.dashed`가 이 **단일 출처**로 수렴한다(둘이 각자 리터럴이면 한쪽만 튜닝될 때 갈라진다). `dotOnLength`(0.01)은 round cap으로 점을 만드는 near-zero **렌더 상수**(디자인 수치 아님, `Tilt.activationEpsilon`류)라 비준, `dotGapFactor`(1.8)·`tickCount`(24=15°마다)·`tickLengthFactor`(0.14)·`tickWidthFactor`(0.9)는 lineWidth/size 비례라 전 링 크기 일관. 전부 `handleMouseMove` hotpath 밖(SwiftUI body 렌더)이라 성능 무관. **BorderStyle 공존(비준) — ⚠️12회차 흡수 통합으로 SUPERSEDED:** 두 설정이 대시를 이중 정의하는 모순을, 무회귀 우선으로 "solid면 borderStyle 대시 유지 / 비-solid면 fillStyle 전담"으로 공존시키고 대시 look을 단일 토큰으로 묶었다 — 흡수 통합은 라디얼·단축키·마이그레이션 범위가 커 별도 회차 이월했으나, **아래 2026-07-26(12회차) 항목에서 `BorderStyle` 제거+마이그레이션으로 통합 완료. 이 "공존" Rule은 폐기됐다.** radialTicks는 원 전용, 비-원은 solid 폴백(방사 눈금이 원에서만 균일). **gradient 사용자 승인 완료 — Aesthetic anti-pattern Rule 정제:** Aesthetic anti-pattern "그라데이션·블러 장식 금지"(2026-05-30)가 mechanism(`RadialGradient`)을 명시 금지하는데 gradient 채움이 그 mechanism을 쓴다. guardian 기술 판단(단색 ringColor 알파 페이드는 다색·rainbow 아니고 이미 승인된 Glow(단색 알파 falloff)와 같은 vocabulary → 실질 위반 아님)을 근거로 **사용자에게 에스컬레이션 → 2026-07-26 승인**. 결정: Rule을 폐기가 아니라 **정제** — anti-pattern은 **다색을 섞는** 그라데이션(보라색·rainbow shimmer)이 타깃이고, **단색(링 색) 알파 페이드 채움은 허용**한다. gradient는 (a) 사용자 명시 선택형·기본 off(solid), (b) 한 색의 투명도만 낮추는 램프라 Glow와 동류다. **선례 통제 경계(중요):** 링 색 **한 색**의 알파 램프 O / **두 색 이상을 섞는** 그라데이션 X — 후자(다색)를 새로 추가하려면 별도 사용자 승인이 필요하다(이 승인이 다색 그라데이션 일반을 여는 것이 아니다). `gradientCenterOpacity`(0.28)/`gradientEdgeOpacity`(0.0)은 정식 토큰으로 확정. 신규 R·B·A 0건(변경분 감사 — 플래그된 R:3/B:3/A:33은 전부 RingFill 변경 영역 밖 기존 부채) |
| 2026-07-26 | **링 채움 재정리(12회차)** — `BorderStyle` 흡수 통합 · 눈금 24→60 촘촘화 · gradient 매체 전환(안쪽 채움→stroke 굵기 페이드) | 11회차 채움 스타일 5종에 대한 사용자 피드백 반영(11회차는 미커밋이라 그 위에 재작업). **(1) BorderStyle 흡수 통합:** 위 11회차의 "BorderStyle 공존" Rule을 **폐기**하고 `CursorSettings.BorderStyle` enum·`@Persisted borderStyle`을 제거, 대시를 `RingFillStyle.dashed` 하나로 일원화. 순수함수 `legacyFillStyle(borderStyle:)`+`migrateLegacyBorderStyle`이 `main.swift`에서 `CursorSettings` 생성 전 실행(레거시 `borderStyle="dashed"`→`.dashed` 이관, 무클로버 guard, 죽은 키 정리, 멱등). 라디얼 index 3 세 개소·`KeyboardHotkeyHandler` subSub도 `ringFillStyle`로 일관. dead token 0 — `dashOnFactor`/`dashOffFactor`는 borderStyle이 아니라 fillStyle `.dashed`가 계속 참조(단일 출처가 오히려 더 명확). **(2) 눈금 촘촘화(사용자 "듬성듬성" 피드백):** `tickCount` 24→**60**(6°마다, clock-minute 밀도)으로 비준. 촘촘함에 맞춰 `tickLengthFactor` 0.14→**0.11**(짧게)·`tickWidthFactor` 0.9→**0.55**(가늘게, 붙지 않게). ⚠️**밀도 caveat:** 눈금 두께가 lineWidth 비례라 굵은 테두리(bold/heavy)에선 60눈금이 붙어 solid처럼 보일 수 있다(medium 링 외곽 간격 ≈2.8pt < heavy 눈금폭 ≈4.95pt) — 얇은/보통(흔한 경우)은 정상. 그레이스풀 degradation으로 판단해 60 비준, 두께 model clamp는 별도 구현 작업 이월(Ring Fill "밀도 caveat" Rule 참조). **(3) gradient 매체 전환 — ⚠️[SUPERSEDED — 아래 13회차 도넛 폭 채움]:** 11회차의 링 **안쪽 RadialGradient 채움**(center 0.28→edge 0.0)을 걷어내고, 링 **스트로크 자체를 굵기 방향**으로 그린다 — 스트로크 반경 밴드 `[R−lw/2, R+lw/2]`(순수함수 `strokeGradientRadii`)에 알파를 매핑해 `gradientCenterOpacity` 0.28→**1.0**(안쪽 반경=진함)·`gradientEdgeOpacity` 0.0→**0.15**(바깥 반경=옅음)으로 비준. center=1.0은 얇은 스트로크에서도 링이 실하게, edge=0.15는 0이면 바깥 픽셀이 사라져 링이 얇아 보이는 것 방지. 토큰명은 유지(center=안쪽 반경 / edge=바깥 반경으로 의미 정합). 여전히 **한 색(ringColor) 알파 램프**라 gradient 다색 금지 Rule 준수 — 위 11회차 gradient 승인이 전제한 "안쪽 알파 페이드"를 "stroke 굵기 방향 알파 페이드"로 서술만 정밀화(Aesthetic anti-pattern 정제 결정은 불변, 재승인 불필요). "링 채우기(도넛)" 토글은 채움 스타일 섹션으로 UI 이동(로직 무변경), 구 "테두리 스타일" 섹션은 "링 효과"로 리라벨. **새 모션 토큰 0. 새 토큰 0**(5개 값 조정+의미 재해석뿐, `Tokens.RingFill` 심볼 집합 불변). **신규 R·B·A 0건**(변경분 감사 — 플래그된 R3/B3/A37은 전부 RingFill 변경 영역 밖 기존 부채, `references/known-drift.md` baseline). 값 조정으로 **QA 재빌드 필요** |
| 2026-07-26 | **gradient 도넛 폭 채움(13회차)** — 매체 재전환(stroke 굵기 밴드 → 도넛 폭) · 방향 반전(바깥 진함) · 값 무변경·의미 재정의 | 12회차 stroke 굵기 밴드 페이드가 실패했다: 스트로크 폭(얇음 1.5·보통 2.5px)이 좁아 그 안의 알파 램프가 실선과 육안 구별되지 않았다(12회차 미검증 항목이 실제 문제로 확인, **stroke 굵기 밴드 매체 superseded**). stroke 폭은 물리적 상한이라 토큰 튜닝으론 못 고친다. **도넛 폭 채움으로 전환:** 도넛 영역(innerSize~size)을 **바깥 반경(size/2) 진함 → 안쪽 반경(innerSize/2) 옅음** RadialGradient로 그린다(순수함수 `strokeGradientRadii` 제거 → `donutGradientRadii` 신설, 방향 불변식 start(안쪽 옅음)<end(바깥 진함)). 도넛 폭(≈size×0.12, medium 6.5pt)은 lineWidth와 무관해 얇은 테두리에서도 페이드가 보인다. **방향 반전:** 12회차는 안쪽 진함→바깥 옅음이었으나 13회차는 사용자 요구로 바깥 진함→안쪽 옅음. gradient일 때 베이스 실선 stroke는 안 그린다(도넛 하나로 링 표현, 바깥 경계 1.0이 실선만큼 진함). 중심은 eoFill 도넛이 비워 투명. **`isRingFillEnabled` 배타:** gradient도 도넛을 채우므로 균일 0.18 채우기와 겹치면 옅음 pole이 floor로 뭉개진다 → gradient일 때 균일 채우기 skip(`&& fillStyle != .gradient`), gradient가 균일 채우기를 대체. **토큰 값 무변경·의미 재정의:** `gradientCenterOpacity`(1.0)/`gradientEdgeOpacity`(0.15) 값 그대로, 의미만 재정의(center=진함 강도 pole=바깥 반경 / edge=옅음 강도 pole=안쪽 반경 — 이름의 center/edge는 이제 기하가 아니라 강도 pole). 강도 1.0/0.15가 그대로 타당(바깥 꽉 참 / 안쪽은 옅되 안쪽 링까지 존재)해 **재비준 불필요, doc 동기화만**. 토큰 **rename 안 함**(center/edge → outer/inner): rename은 DesignTokens 2정의 + OverlayContentView call site + QA 재빌드를 부르므로, 코드 변경 최소화 우선으로 이름 유지 + doc/토큰 주석에 pole 의미 명시로 갈음(guardian 판단). **새 토큰 0. 새 모션 토큰 0.** DESIGN.md만 동기화(코드·DesignTokens doc은 13회차 반영 완료), **QA 재빌드 불필요**(값 무변경) |
| 2026-07-26 | **방사 눈금 전 모양 적용(14회차)** — `drawsTicks`(원 전용) → `outlineRadius`(모양별 ray 교차) · 새 토큰 0 | 방사 눈금(`radialTicks`)을 원 전용에서 **전 모양**(원/둥근사각형/둥근마름모/둥근육각형)으로 확장. 눈금은 **균일 각도**(tickCount 60)로 쏘되 **바깥 끝이 모양 외곽선에 닿도록** 반경을 조정한다 — 순수함수 `drawsTicks(for:)` 제거 → `outlineRadius(shape:angle:size:cornerRadius:)` 신설(각도 θ에서 ray-외곽선 교차 반경 r(θ)를 닫힌 형식·반복 없이 계산). **정확도:** circle=상수(정확), squircle=정사각 변+원호 모서리 폐형식 교차(정확, 2차식 근 1개), rhombus/hexagon=날카로운 **다각형 근사**(L1 공 / apothem-cos — 변 위 정확, 둥근 꼭지점 부근만 미세 overshoot). squircle을 정확 교차로 한 이유: cornerRadius 28%가 커서 날카로운 사각형 근사 시 코너 overshoot(≈0.23a)이 눈에 띈다. rhombus/hexagon 둥근 꼭지점은 `roundedPolygonPath`의 quadratic curve(원호 아님)라 폐형식 정확 교차가 없어 다각형 근사 + 문서화로 처리(성능·복잡도 대비 완벽 교차 미채택). **새 토큰 0:** 모양별 교차는 전부 닫힌 형식 수학(apothem=a·cos30°, L1 공, rounded-rect 2차식)이라 근사 계수 상수가 필요 없었다. squircle에 넘기는 `size×0.28`은 **기존 squircle 비율 리터럴**(`DonutFillShape`·`ringShape`·`SquircleShape` 등 4곳에 이미 존재)을 mirror한 것으로 신규 하드코딩 아님 — 이 0.28 클러스터의 토큰 승격은 범위 밖(향후 `Tokens.Shape` 성격 부채로 이월, 승격 시 5곳 공유). **곁들여 채움 스타일 desc 문구 정리:** 12·13회차 이후 stale하던 "그라디언트=stroke 굵기 페이드 / 방사 눈금=원형에서만" desc를 "gradient=바깥 진함→안쪽 옅음 / 방사 눈금=모든 모양"으로 in-place 교체(i18n catalog ko+en, orphan 0). **신규 R·B·A 0건**(변경분 감사 — 플래그된 R3/B3은 전부 RingFill 변경 영역 밖 기존 부채, `references/known-drift.md` baseline). 11회차 "radialTicks 원 전용, 비-원 solid 폴백" 서술 **superseded** |
| 2026-07-13 | 라디얼 라이브 프리뷰 (z-order + idle 억제) | 라디얼은 커서 효과 설정을 바꾸는 UI인데 결과가 안 보였다. 두 원인: (1) **z-order** — ZStack에서 메뉴가 효과들보다 뒤에 그려져 덮었다. wedge 배경이 검정 0.85(가독성 개선으로 0.65→0.85 올린 직후라 더 심해짐)여서 밑에 깔린 링·좌표·트레일이 15%만 통과해 사실상 안 보였다. 메뉴를 가리지 않는 것만 위로 올린다(`radialPreviewZ`) — 링·좌표·트레일은 올리고, 돋보기(불투명 패널)·스포트라이트(전체 dim)·각도 라벨(드래그 전용)은 그대로. (2) **idle** — 항목을 고르려 커서를 멈추면 idle이 발동해 링이 페이드/글로우 과장/펄스까지 튀었다. 메뉴 중 idle 억제 + 열리는 순간 잔여 상태 청소 + 닫힘 구독으로 타이머 재개 |
| 2026-07-27 | **스포트라이트가 커서 링 모양을 따라감(16회차)** — 모양별 렌더 경로 분기(원=radialGradient 유지 / 그 외=destinationOut + blur) · `Tokens.Spotlight` 2개 신설 | 스포트라이트 밝은 영역이 링 모양(`RingShape`)과 무관하게 **항상 원**이었다 — 링은 마름모인데 조명은 원이라 "같은 커서를 가리키는 두 형태"가 어긋났다. **별도 설정 없이 `settings.ringShape`를 그대로 따른다**(사용자 요청 그대로 — 새 설정·새 UI 문자열 0, i18n 변경 0). **렌더 방식 판단(A vs B):** (B) Canvas에서 모양 path를 동심 스케일로 N겹 겹쳐 알파를 근사하는 안은 밴딩이 남고 도형 수만 늘어 기각. (A) **뷰 합성 + `destinationOut`** 채택 — dim `Rectangle` 위에 `shape.anyShape`를 뚫고 뚫는 레이어에 gaussian `blur`를 걸면 임의 모양에 **진짜 소프트 페더**가 나오고 CALayer 필터라 GPU 가속이다. 기존 주석의 "`.clear` blendMode는 중간 알파가 안 나온다"는 경위는 **Canvas 한정** 이슈여서 뷰 합성에는 해당하지 않고, `CursorRingView` 글로우 중심 구멍이 같은 destinationOut + compositingGroup 패턴을 이미 검증했다. **원은 기존 경로 유지(모양별 분기)** — 원형 동심 램프가 원을 정확히 표현하므로 픽셀 무회귀이고, 기본값·최다 사용 모양에서 offscreen blur 비용을 새로 지지 않는다(radialGradient가 비-원 외곽선을 못 따라간 것은 `ringFill.gradient`의 15회차 한계와 같은 원인). **밴드 일치 불변식:** 두 경로가 같은 `[core, core+feather]` 밴드를 그리도록 신규 토큰 2개를 **짝**으로 유도했다 — `featherCenterFraction`(0.5, 컷아웃 외곽선을 밴드 정중앙에) + `featherBlurFactor`(0.25, gaussian σ; 스텝 엣지 ±2σ 번짐이라 밴드 폭 = feather). 둘 다 기하 상수(디자인 튜닝 수치 아님)이며 한쪽만 바꾸면 밝은 영역이 설정 반경과 어긋난다 — `test_shapedBand_matchesCircleBand`가 불변식을 잠근다. **기존 동작 보존:** Timer + `@State phase` 등장/퇴장(dim 밝기·반경 동시 스케일), `cursorOnScreen == false` 전체 dim, `edgeSoftness` 슬라이더 모두 유지. 애니메이션 훅(`onAppear`/`onChange`/`onDisappear`)은 자식이 아니라 **컨테이너 ZStack**에 달아 모양 교체 시 phase가 튀지 않게 했다. **60Hz:** blur는 컷아웃 프레임(2r)에만 걸고 그 뒤 `.position`(순서를 뒤집으면 전체화면 블러), 꺼진 상태에선 모양 경로 언마운트. 인라인이던 원 경로 기하도 순수함수로 승격해 unit test 커버(값 무변경) |
