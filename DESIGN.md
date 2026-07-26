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
- **Decoration level:** minimal — 그라데이션·블러 장식 금지. 강조는 색의 채도와 명료한 모션으로만.
- **Mood:** 도구처럼 단정 · 인터랙션 순간엔 확실한 피드백 · 그 외엔 시각적으로 거의 없는 듯.
- **Anti-pattern:**
  - 보라색 그라데이션·rainbow shimmer·sparkle particle 금지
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
| `surface.panel` | `black.opacity(0.85)` | 키스트로크 알림 · dwell 설명 캡슐 | ✓ |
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
링을 x축으로 기울여 "바닥에 누운 원"처럼 보이게 한다. 두 출처가 **합산**된다.

| Token | 값 | 용도 |
|---|---|---|
| `tilt.warp` | `32°` | 원근 왜곡 설정 ON일 때 상시 적용 (기본값 OFF) |
| `tilt.click` | `18°` | 단일 클릭 순간 기울기 (젤리 피드백) |
| `tilt.doubleClick` | `28°` | 더블클릭 — 더 깊게 눌린 느낌 |
| `tilt.perspective` | `0.3` | `rotation3DEffect`의 원근 강도 (0 = 직교 투영) |

```
totalTilt = warp + click
            ↑      ↑
        설정 ON:32  클릭 순간: 0 → 18/28 → 0
        설정 OFF: 0
```

**Rule — totalTilt가 (사실상) 0이면 `rotation3DEffect`를 적용하지 않는다.** 커서 링 고스트
잔상 버그(외곽 고속 이동 시 프레임버퍼에 남는 흐릿한 잔상)의 완화책이다.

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
- **0.5초 초과 금지** — `ease.long`이 상한선. 더 길면 사용자 의도와 어긋남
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
| 2026-07-12 | 그리기 색을 링 색과 분리 (`drawingColor`) | **2026-05-30 "모든 강조 색은 ringColor follow" 정책의 예외.** 그리기는 annotation 도구라 발표 중 색을 자주 바꾸는데, 그때마다 커서 링까지 바뀌면 링이 시각 앵커 역할을 못 한다. 그리기 모드 중의 모든 색 조작(툴바 dot·`⌃⌥1~7`·`⌃⌥C`)이 `drawingColor`로 간다 — 툴바만 바꾸면 그리는 중 `⌃⌥2`가 펜은 두고 링만 바꿔 앞뒤가 안 맞는다. 라디얼의 "링 색" sector는 라벨이 명시적이라 계속 `ringColor` |
| 2026-07-13 | 라디얼 메뉴 강조색을 흰색 고정 (ringColor 미추종) | **2026-05-30 "모든 강조 색은 ringColor follow" 정책의 두 번째 예외.** 그 정책은 클릭 ripple·드래그·트레일 같은 **커서 효과**를 위한 것이고, 라디얼 메뉴는 UI **크롬**이다. 크롬까지 물들이면 노랑·흰색·시안을 고른 순간 선택된 wedge(accent 0.9) 위에 흰 라벨(white 0.95)이 얹혀 안 보였다. 함께 고친 구조 결함: wedge가 `.fill()` 하나만 그려서 "현재값"·"branch" 상태는 어두운 바탕 없이 반투명 tint만 바탕화면 위에 얹혔다 — 흰 문서 위에선 옅어져 라벨이 또 묻혔다. 이제 어두운 바탕을 먼저 깔고 tint를 얹으며, 밝아지는 tint(current 0.55 / selected 0.92)엔 라벨을 검정으로 뒤집는다. 강조색이 고정이라 뒤집는 조건도 고정 — `needsDarkText` 런타임 판정 불필요 |
| 2026-07-13 | 라디얼 중 idle 억제 (링을 설정 그대로 유지) | 라디얼은 링 설정을 바꾸는 UI인데, 항목을 읽거나 고르려고 커서를 멈추면 idle이 발동해 링이 페이드 아웃(`isCursorVisible=false`)되고 글로우가 세지고(1.7) 펄스까지 튀었다 — 변경 결과를 확인하려는 순간에 링이 변해 확인이 불가능했다. 메뉴 중엔 idle 스케줄을 억제하고(`scheduleIdleAndGlow` 조기 반환), 열리는 순간의 잔여 idle 상태를 청소한다(`restoreRingForRadialMenu`). 억제만으로는 부족하다 — 이미 꺼진 링을 켜주진 않기 때문. 닫힘은 `$isRadialMenuActive` 구독으로 idle 타이머를 재개(ESC로 닫고 손 떼면 마우스 이동이 없어 재개 계기가 없다) |
| 2026-07-26 | 드래그 deadband를 `Tokens.Interaction.dragDeadband`로 승격 (Radial에서 이전) | mouse-up 클릭 효과가 클릭/드래그를 가르는 이동 임계값으로 `Radial.longPressDeadband`(5pt)를 재사용했다. 값·의미(제자리 press면 클릭, 초과 이동이면 드래그)는 정확히 같지만, 일반 클릭 효과 코드가 `Tokens.Radial.*`를 참조하면 라디얼 메뉴와 무관한 경로에 라디얼 네임스페이스가 새어 다음 독자를 혼란시킨다. 같은 물리 임계값이라 **단일 출처는 유지**하되(둘을 각자 5pt 리터럴로 두면 한쪽만 튜닝될 때 갈라진다), 캐노니컬을 중립 네임스페이스 `Interaction.dragDeadband`로 옮겼다. `Radial.longPressDeadband`는 이 값을 참조하는 alias로 남겨 라디얼 호출부(long-press cancel)는 의미 있는 지역 이름을 그대로 쓰고 코드 변경 0 — 라디얼 동작 무영향. 두 용도의 민감도를 실제로 분리해야 하면 그때 별도 토큰으로 쪼갠다(현재는 의도된 결합) |
| 2026-07-13 | 라디얼 라이브 프리뷰 (z-order + idle 억제) | 라디얼은 커서 효과 설정을 바꾸는 UI인데 결과가 안 보였다. 두 원인: (1) **z-order** — ZStack에서 메뉴가 효과들보다 뒤에 그려져 덮었다. wedge 배경이 검정 0.85(가독성 개선으로 0.65→0.85 올린 직후라 더 심해짐)여서 밑에 깔린 링·좌표·트레일이 15%만 통과해 사실상 안 보였다. 메뉴를 가리지 않는 것만 위로 올린다(`radialPreviewZ`) — 링·좌표·트레일은 올리고, 돋보기(불투명 패널)·스포트라이트(전체 dim)·각도 라벨(드래그 전용)은 그대로. (2) **idle** — 항목을 고르려 커서를 멈추면 idle이 발동해 링이 페이드/글로우 과장/펄스까지 튀었다. 메뉴 중 idle 억제 + 열리는 순간 잔여 상태 청소 + 닫힘 구독으로 타이머 재개 |
