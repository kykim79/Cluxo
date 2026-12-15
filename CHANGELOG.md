# Changelog

[Keep a Changelog](https://keepachangelog.com/ko/1.1.0/) 형식 + [Semantic Versioning](https://semver.org/lang/ko/) 따름.

## [Unreleased]

## [1.5.2] — 2026-12-15

### Fixed

- **오래 켜 두면 메모리가 수 GB까지 늘어나던 문제** (#4) — 마우스 이벤트(이동·클릭·스크롤)를 처리할 때마다 이벤트가 해제되지 않고 쌓여, 며칠 켜 두면 메모리 사용량이 하루 수백 MB씩 늘었다(12일 가동 시 약 3.6GB). 이제 사용 시간과 무관하게 메모리가 일정하게 유지된다.

## [1.5.1] — 2026-07-27

### Added

- **스포트라이트가 커서 링 모양을 따라감** — 링 모양을 둥근 사각형·마름모·육각형으로 바꿔도 스포트라이트 밝은 영역은 항상 원형이라 따로 놀았다. 이제 골라둔 링 모양 그대로 스포트라이트가 뚫린다. 경계 부드러움 슬라이더도 동일하게 적용된다.

## [1.5.0] — 2026-07-27

### Added

- **클릭 효과를 버튼 뗄 때 표시** (기본 켜짐) — 클릭은 누르고 떼는 한 동작인데 누르는 즉시 파동이 터져 인과가 끊겼다. 이제 **누르면 커서 링이 반응하고 뗄 때 마무리**된다. 누른 채 끌면(드래그) 효과를 내지 않아 순수 클릭만 강조한다. 표현 방식은 두 가지 중 고른다 — **축소·확대**(누르면 링이 수축, 뗄 때 튕겨 나옴)와 **기울임**(누르면 링이 여닫이 문처럼 열리고, 뗄 때 닫힘). 기울임은 방향(좌우/상하)과 각도(10~90°)를, 축소·확대는 강도를 조절할 수 있다.
- **우클릭도 같은 표현, 좌우 미러로 구분** — 우클릭은 좌클릭의 거울상으로 동작한다. 축소·확대에선 누를 때 **부풀어 오르고**(좌클릭은 수축), 기울임에선 **반대쪽으로** 열린다. 설정은 좌우가 공유하고 방향만 뒤집힌다.
- **커서 링 테두리·채움 스타일** — 링의 "그리는 방식"을 모양과 별개로 고른다. **테두리 스타일**(실선/점선/도트)과 **채움 스타일**(없음/그라디언트/방사형 눈금)이 독립이라 자유 조합된다. 그라디언트는 링 바깥이 진하고 안쪽으로 옅어지며, 방사형 눈금은 원주를 따라 다이얼 눈금을 얹는다(모든 모양 지원). 기존 "테두리 스타일: 실선/대시" 설정은 이 두 축으로 자동 이관된다.
- **글로우 강도 조절** — 글로우의 세기를 30~200%로 조절한다(기본 100% = 기존과 동일). 정지 시 강해지는 동작은 그대로 유지되고 기준 밝기만 바뀐다.
- **드래그 젤리 늘림 켜기/끄기와 강도 조절** — 드래그 방향으로 링이 늘어나는 젤리 효과를 끄거나 강도를 조절할 수 있다(기본 켜짐).

### Fixed

- **돋보기가 화면 가장자리에서 커서 지점을 잘못 보여주던 문제** — 커서가 화면 끝에 있으면 확대 영역이 화면 밖으로 걸치면서 이미지가 잘리고, 그 잘린 조각이 렌즈를 가득 채워 **렌즈 중앙이 실제 커서 위치와 어긋났다**. 이제 화면 밖은 검게 채우고 커서 지점을 언제나 렌즈 정중앙에 고정한다.
- **멀티모니터에서 돋보기가 검게 깜빡이던 문제** — 모니터 사이로 커서를 옮기는 순간 캡처 중인 화면과 커서 위치가 어긋나 검은 프레임이 표시됐다. 전환 중에는 이전 프레임을 유지한다.
- **클릭할 때 링이 타원으로 찌그러지던 문제** — 드래그 젤리 효과가 이동 속도와 무관하게 최소 늘림을 걸고 있어, 트랙패드에서 클릭만 해도 미세한 손가락 움직임에 링이 찌그러졌다. 이제 늘림이 속도에 완전히 비례해 **느리거나 멈추면 정원을 유지**한다(빠른 드래그의 젤리는 그대로).

### Changed

- **기본 클릭의 위아래 기울임 제거** — 클릭할 때마다 링이 위아래로 기울던 효과를 없애고 수축 펄스만 남겼다. 기울임이 필요하면 "버튼 뗄 때 표시"의 기울임 표현을 쓴다.

## [1.4.2] — 2026-07-13

### Changed

- **라디얼 메뉴 중 커서 자리의 작은 흰 원 제거** — v1.4.1에서 커서 링이 메뉴 위에 그려지게 되면서, 커서 위치를 알리던 14pt 흰 원이 링과 겹쳐 산만해졌다. 그 원은 링이 메뉴에 가려 안 보이던 시절의 대체 단서였으므로 이제 필요 없다.

## [1.4.1] — 2026-07-13

### Fixed

- **라디얼 메뉴 라벨이 링 색에 따라 안 보이던 문제** — 링 색을 노랑·흰색·시안처럼 밝은 색으로 두면 선택된 항목의 배경이 밝아지는데 글씨는 항상 흰색이라 사라졌다. 라디얼 강조색을 **링 색과 무관하게 흰색 고정**으로 바꾸고, 밝아지는 항목의 글씨는 검정으로 뒤집는다. 라디얼은 커서 효과가 아니라 UI 크롬이므로 사용자 색을 따르지 않는 게 맞다.
- **라디얼 메뉴 항목이 바탕화면 글씨에 묻히던 문제** — 항목 배경이 반투명 tint만 얹혀 있어 흰 문서 위에서는 옅어졌다. 어두운 바탕을 먼저 깔고 그 위에 상태 tint를 얹어 바탕화면과 무관하게 대비를 보장한다.
- **라디얼 메뉴 중 설정 변경 결과가 안 보이던 문제** — 라디얼은 커서 효과 설정을 바꾸는 UI인데, 메뉴가 링·좌표·트레일을 **덮어 가려서** 값을 골라도 변화를 확인할 수 없었다. 이제 메뉴를 가리지 않는 효과(링·좌표 라벨·트레일)는 메뉴 위에 그려져 라이브 프리뷰가 된다. 또한 항목을 고르려 커서를 멈추면 idle이 발동해 링이 페이드 아웃되고 글로우가 세지던 것도 메뉴가 떠 있는 동안 억제한다.

## [1.4.0] — 2026-07-12

### Fixed

- **커서 링 고스트 잔상 완화** — 커서를 화면 외곽으로 빠르게 옮길 때 프레임버퍼에 흐릿한 노란 잔상이 남던 문제. 기울기가 사실상 0일 때는 `rotation3DEffect`를 아예 걸지 않는다(`RingTilt`) — 0도에도 perspective를 주면 CALayer가 3D(non-affine) 레이어로 승격돼 컴포지터가 stale 픽셀을 남긴다는 가설에 따른 완화책이다. **원근 왜곡을 켜면 32°가 상시 적용되므로 그 설정에서는 여전히 발생할 수 있다.**
- **클릭 틸트 스프링 복구** — 위 수정의 조건부 적용이 뷰 아이덴티티를 바꿔 SwiftUI가 보간을 포기하면서, 원근 왜곡 OFF(기본값)일 때 클릭 틸트가 부드럽게 기울지 않고 툭 끊겼다. `RingTilt`가 `Animatable`을 준수하도록 해 스프링을 되살렸다.
- **트레일·코멧 선의 이음새 점 제거** — 세그먼트마다 둥근 끝단(`lineCap: .round`)이 겹치면서 반투명 색이 이중 합성돼 샘플 지점마다 밝은 점이 찍히던 문제.

### Changed

- **트레일·코멧 궤적이 부드러워짐** — 샘플 점들을 직선이 아니라 **Catmull-Rom 곡선**으로 잇는다. 기존엔 ~15Hz 샘플링(66ms)을 직선으로 연결해, 빠르게 움직이면 샘플 간격이 66pt까지 벌어져 곡선을 그린 손동작이 각진 다각형으로 보였다.
- **트레일과 코멧이 배타 선택으로 변경** — 둘 다 같은 색 streak라 함께 켜면 드래그 중 겹쳐 서로 뭉갠다. 환경설정 “링 효과 → 커서 경로”와 라디얼 메뉴 “✨효과 → 트레일”에서 **없음 / 커서 트레일 / 코멧 테일** 중 하나를 고른다. 기존에 둘 다 켜두었다면 코멧 테일로 이관된다.
- **그리기 색이 커서 링 색과 분리** — 그리기 모드(`⌃⌥D`)에서 색을 바꿔도 커서 링 색은 그대로 유지된다. 발표 중 annotation 색을 여러 번 바꿔도 링이 시각 앵커 역할을 유지한다. 그리기 모드 중에는 툴바 색 dot뿐 아니라 `⌃⌥1~7`·`⌃⌥C`도 펜 색을 바꾼다(모드 밖에서는 기존대로 링 색).
- **라디얼 메뉴 가독성 개선** — 배경 뒤에 문서·코드처럼 글씨가 있으면 회색으로 비쳐 메뉴 라벨과 섞였다. 텍스트가 얹히는 배경의 불투명도를 올려(sub wedge·알림 0.85) 뒷글씨를 눌러 없앴다.

## [1.3.0] — 2026-06-24

### Added

- **트랙패드 세 손가락 탭으로 라디얼 메뉴 열기** — 트랙패드엔 가운데 버튼이 없어, 세 손가락을 움직임 없이 빠르게 탭하면 라디얼 메뉴가 열린다(`MultitouchService`로 raw 터치 감지, 순수 함수 `isThreeFingerTap`로 분류·unit test). 환경설정 단축키 탭 → 라디얼 메뉴에 토글 추가(기본 ON). 가운데 버튼(마우스)과 독립적으로 동작하며, macOS ‘조회 및 데이터 감지기’ 세 손가락 탭과 함께 발동할 수 있다.

### Changed

- **입력 모니터링(Input Monitoring) 권한 요청 제거** — 키보드 `CGEventTap`이 `.defaultTap`(능동)이라 손쉬운 사용(Accessibility) 권한만으로 동작한다. 입력 모니터링은 redundant라 더 이상 요청·안내하지 않아 권한 부담을 줄였다(손쉬운 사용·화면 녹화 2종만 안내).

## [1.2.9] — 2026-06-24

### Changed

- **라디얼 메뉴 열기 방식 선택 + 기본을 가운데 버튼으로** — 좌클릭 길게 누름은 드래그·텍스트 선택 등 다른 길게-누르기 동작과 충돌이 잦아, 환경설정(단축키 탭 → 라디얼 메뉴)에 ‘마우스로 열기’ 옵션을 추가하고 기본값을 **가운데(휠) 버튼**으로 변경했다. 선택지: `가운데 버튼`(기본) / `좌클릭 길게` / `끄기(단축키만)`. `⌃⌥,` 단축키는 설정과 무관하게 항상 열린다. 가운데 버튼을 트리거로 쓰면 기존 휠 클릭 효과는 표시되지 않는다(트랙패드엔 가운데 버튼이 없어 ‘좌클릭 길게’ 권장).

## [1.2.8] — 2026-06-24

### Added

- **업데이트 자동 알림** — 시작 시 + 하루 1회 백그라운드로 GitHub Releases의 최신 버전을 확인해, 새 버전이 있으면 **메뉴바 아이콘에 빨간 점 배지** + 우클릭 메뉴 맨 위에 `🆕 새 버전 v1.2.x — 지금 업데이트` 항목을 표시한다. 항목을 누르면 환경설정 일반 탭(업데이트 섹션)이 열려 인앱 업데이트로 이어진다. 마지막 확인 시각을 저장해 과도한 요청을 막고, 오프라인 등 실패는 조용히 무시 후 다음 주기에 재시도. 환경설정을 열면 자동으로 한 번 더 확인한다.

## [1.2.7] — 2026-06-24

### Added

- **커서 정지 시 링 페이드 아웃** — idle 타임아웃 후 링이 툭 사라지던 것을 부드럽게 페이드 아웃(`ease.long`, 0.35초)하도록 변경. 다시 움직이면 빠르게(`ease.micro`, 0.12초) 페이드 인하는 비대칭 모션. 즉시 제거(opacity 조건부 렌더)가 아니라 opacity 전환으로 처리한다.

### Fixed

- **휠 클릭·스크롤 후 링이 사라지지 않던 버그** — 클릭·우클릭·휠 클릭·스크롤·흔들기 이벤트가 커서를 다시 보이게만 하고 idle 숨김 타이머를 재시작하지 않아, 그 뒤 마우스를 움직이지 않으면 링이 계속 떠 있던 문제. 이동 외 모든 마우스 활동이 타이머를 재시작하도록 `registerCursorActivity()`로 일원화.
- **가운데·오른쪽 버튼 드래그 시 링이 커서를 따라오지 않던 버그** — CGEventTap 이벤트 마스크에 `otherMouseDragged`·`rightMouseDragged`가 빠져 있어 해당 버튼 드래그 중 위치 갱신이 안 되던 문제. 마스크와 핸들러를 추가해 위치를 추적한다(왼쪽 드래그 전용 시각 효과는 미적용).

## [1.2.6] — 2026-06-07

### Fixed

- **돋보기 + 스크린샷 모드 동시 사용 시 렌즈가 검게 깨지던 버그** — 스크린샷 모드(오버레이 `sharingType=.readOnly`)에서 돋보기 `SCStream`이 자기 오버레이를 재캡처해 렌즈 안이 검게 표시되던 문제. `SCContentFilter`가 자기 앱(Cluxo) 윈도우를 항상 제외하도록 수정해, 스크린샷 모드와 무관하게 깨끗하게 확대된다(데모·녹화 중 돋보기 정상 동작).

## [1.2.5] — 2026-06-02

### Added

- **라디얼 항목 dwell 설명** — 메뉴에서 sector/branch/leaf 위에 커서가 잠시(0.6초) 머무르면 메뉴 하단에 해당 항목의 설명 한 줄이 캡슐로 표시된다. 선택이 바뀌면 사라지고 다시 머물면 재등장. leaf에 설명이 없으면 상위(branch→sector) 설명으로 폴백. 빠른 조작은 방해하지 않고(머물러야만 등장) 입문 학습만 보조. 첫 5회 사용법 안내(help)와 자리를 공유하며 설명 표시 중엔 help를 양보.

## [1.2.4] — 2026-06-01

### Changed

- **라디얼 잡아끌기 이동을 ⌃⌥, 토글로 연 경우로 한정** — 좌클릭 long-press로 연 경우는 hold-drag가 sector 선택(marking menu)으로 동작하도록 되돌림. grab은 leftMouseDown 시점에만 시작하므로, down 시 메뉴가 아직 안 열린 long-press 경로에서는 잡아끌기가 발동하지 않는다.

## [1.2.3] — 2026-06-01

### Added

- **라디얼 메뉴 잡아끌기 이동** — 메뉴 활성 중 중심을 좌클릭으로 잡고 드래그하면 메뉴 전체가 따라 이동. 제자리 클릭(deadband 이내)은 기존처럼 실행/닫기. clamp 없이 모니터 union 안에서 자유 — 인접 모니터로 넘어가되 모니터 없는 방향은 거부. ⌃⌥,·좌클릭 long-press 둘 다 동작.
- **sector/branch/leaf 시각 구분** — branch sub에 옅은 accent 배경(`branchFillOpacity` 0.22) + 바깥 방향 chevron으로 "펼칠 수 있음"을 명시. leaf는 어두운 단색. sector(아이콘)/branch(tint+chevron)/leaf(단색) 3계층 위계.

### Changed

- **라디얼 중심 dead zone에 어두운 원 배경**(`surface.veil`) — 흰 배경에서도 흰색 ✕·라벨이 보이게.
- **마지막 확장 영역 이탈 시 닫기 일관화** — leaf sub는 sub 영역 너머로, branch sub는 subSub 영역 너머로 끌면 닫기(✕). "더 갈 데 없는데 바깥으로 = 닫힘"이 leaf/branch 공통.

## [1.2.2] — 2026-06-01

### Fixed

- **라디얼 메뉴를 ✕로 닫아도 클릭이 막히던 버그** — 중심 ✕(닫기)는 dead zone과 메뉴 바깥 양쪽에서 보이는데, 클릭 닫기는 dead zone(중심)만 처리했다. 메뉴 바깥에서 ✕를 클릭하면 닫히지 않고 좌클릭 소비가 풀리지 않아, ESC를 눌러야만 다시 클릭할 수 있었다. `selectedSector == nil`(선택 없음 = dead zone/바깥 모두) 클릭이면 닫도록 통합.

## [1.2.1] — 2026-06-01

### Added

- **라디얼 메뉴 등장/퇴장 애니메이션** — 한 번에 나타나지 않고 wedge가 12시부터 시계방향으로 순차로 빙 둘러 등장(scale+fade), 닫을 땐 역순으로 사라진다. sub·subSub fan도 sector/branch 선택 시 같은 방식으로 순차 펼쳐짐. 외곽 가이드 원은 wedge가 다 등장한 뒤 마지막에 그려진다(미리 안 그림).
  - 닫기를 2단계로(`radialMenuDismissing`): 입력은 즉시 차단하되 시각은 역순 fade-out 후 제거.

### Added

- **라디얼 메뉴 2단계(계층) 확장** — 환경설정 수준의 외형 설정을 라디얼에서도 조절. sub가 leaf면 클릭으로 즉시(1단계), branch면 더 바깥으로 drag하면 3번째 ring에 값이 펼쳐진다(2단계).
  - 스포트라이트: 반경(60~220pt) / 경계 부드럽게(또렷·보통·부드럽게)
  - 돋보기: 배율(1.5~4×) / 렌즈 크기(160~320pt)
  - 링 외형: 크기 / 투명도(100~20%) / 테두리 두께 / 테두리 스타일
  - 거리→sector/sub/subSub 분류를 순수 함수 `RadialHitTest`로 분리(`RadialHitTestTests`). fan 각도는 항목 수가 아니라 **라벨 내용 폭** 기반으로 계산해 긴 라벨도 안 붙음. branch는 바깥 방향 chevron으로 "더 drag" 암시.
- **스포트라이트 경계 부드럽게(feather) 옵션** — 또렷한 원부터 깃털 같은 가장자리까지 슬라이더(환경설정)·라디얼로 조절. `spotlightEdgeSoftness`.
- **흔들기 강조 on/off 토글 + 민감도 설정** — 환경설정 Effects 탭에서 끄거나 민감/보통/둔감 선택. `isShakeEnabled`/`shakeSensitivity`.
- **링 모양 "둥근 육각형"** 추가, 마름모는 **둥근 마름모**로 변경 (공통 `roundedPolygonPath` 헬퍼).

### Changed

- **스포트라이트 ON/OFF가 Mousepose 스타일로** — 갑자기 나타나지 않고 dim이 서서히 어두워지며 원이 확장/수축(fade + scale). `Tokens.Motion.easeLong`. (Canvas의 withAnimation 보간 한계로 Timer 구동 `@State` 사용.)
- **라디얼 메뉴 컴팩트화** — 메인 wedge는 아이콘만 표시하고 라벨은 중심 컨텍스트로 이동, 거리 토큰 축소(반경 ~236pt). sub 영역은 sector 선택 시에만 표시(미리 안 그림).
- **흔들기 감지 둔감화** — 일반 이동 오발동을 줄이게 0.5초 내 방향 전환 **5회** 요구(기존 3회). 속도 임계는 유지(흔들기는 닿게).

### Fixed

- **돋보기 화질 흐림** — crop을 CILanczos로 표시 해상도까지 업스케일 + 가벼운 sharpen, `Image` scale을 실제 이미지 기준으로 정확히 + `.interpolation(.high)`.
- **돋보기 이동 시 떨림** — 렌즈 위치를 이미지 캡처 시점 좌표(`magnifierImageCenter`)와 동기화하고 캡처 60fps로 — 렌즈(60Hz)와 내용(캡처 fps) 불일치로 밀리던 문제 해결. crop 정수 정렬(.integral)은 떨림 유발이라 제거.

## [1.1.4] — 2026-05-31

### Fixed

- **라디얼 메뉴 중심 상태값 + 하단 상태 알림이 영어 모드에서도 한국어로 표시** — `RadialMenuItem.currentValue`와 `showStatusNotification`에 넘기는 문자열이 `String` 변수로 `Text(변수)`에 그려져 SwiftUI catalog matching이 일어나지 않았음(1.1.0~1.1.3에서 잡은 것과 같은 유형의 누락 잔존).
  - 라디얼 중심 상태값(`켜짐 · 220pt`, `꺼짐`, `3/4 켜짐`, `켜짐 · 2초` 등)의 한글 토큰에 `.loc` 적용.
  - 상태 알림은 `KeyboardHotkeyHandler`에 빌더 헬퍼 `statusText`/`valueText` 신설(DESIGN.md `[아이콘] [라벨] · [값/상태]` 포맷을 한곳에 집약) — 라디얼 메뉴/서브 액션 30여 곳을 헬퍼로 통일. 라벨·켜짐/꺼짐은 catalog lookup, 이미 번역된 `.label`·숫자·단위는 그대로 합성.
  - `DrawingState.Tool.displayName`(펜/직선/화살표/사각형/타원/형광펜/뱃지)에 `.loc`.
  - catalog에 새 source key 추가 (`켜짐`→On, `초`→s, `돋보기 줌`, `키 입력 시간`, `빛 효과`, `좌표 표시`, `그리기`, `도구`, `되돌리기`, `개 남음`, 그리기 안내문 전체).
- **라디얼 메뉴 레이블이 영어 등 긴 번역에서 wedge 박스를 벗어남** — `Text` 레이블에 폭 제약·줄바꿈·축소가 없어 `Coordinates / Angle`·`Extra Large (96pt)` 같은 긴 번역이 흘러넘쳤음.
  - 메인 sector·서브 항목·중심 컨텍스트 레이블에 `frame(maxWidth:)` + `lineLimit(2)` + `multilineTextAlignment(.center)` + `minimumScaleFactor` 적용.
  - 폭/축소 값은 `Tokens.Radial`에 토큰화(`mainLabelWidth`/`subLabelWidth`/`centerLabelWidth`/`labelScale`) — 하드코딩 금지 원칙 준수. 한글 레이블은 짧아 wrap/축소가 트리거되지 않아 기존 레이아웃 유지.
- **돋보기 모드에서 마우스 포인터가 이중으로 표시** — `MagnifierCaptureService`의 `SCStreamConfiguration.showsCursor = true`라 캡처 이미지에 시스템 커서가 포함됐음. 렌즈는 커서 위치 중심 crop을 확대하므로 확대된 커서가 렌즈 안에 한 번 더 그려지고, 그 위에 실제 시스템 커서(원본 크기)가 겹쳐 이중으로 보였음.
  - `showsCursor = false`로 변경 — 렌즈 정중앙 = 커서 지점이고 실제 시스템 커서가 그 위에 떠 지점을 가리키므로, 캡처에서 커서를 빼면 중복 없이 포인터 하나만 남음.

## [1.1.3] — 2026-05-31

### Fixed

- **In-app 업그레이드 흐름의 진행/오류 메시지가 영어 모드에서도 한국어로 표시** — `upgradeStage`/`upgradeError` 8곳이 `String` 변수에 동적 String을 그대로 대입해 `.loc` 적용이 누락됐었음.
  - 진행 라벨(`업데이트 시작…`, `Homebrew 갱신 중…`, `다운로드 중…`, `검증 중…`, `이전 버전 제거 중…`, `설치 중…`, `마무리 중…`)에 `.loc`.
  - 오류 메시지 4종은 `String(format: "...".loc, args…)` 패턴으로 분리: `업데이트 실패 (exit %d)`, `실행 실패: %@`, `재시작 실패: %@`, `Terminal 실행 실패: %@`.
  - 성공 메시지 `✓ v%@ 설치 완료. 곧 재시작됩니다...`도 format으로 분리.
  - catalog에 새 source key 5개 추가 + 죽은 interpolation entry 정리.

## [1.1.2] — 2026-05-31

### Fixed

- **업데이트 확인 메시지가 영어 모드에서도 한국어로 표시** — "Check for Updates" 결과 5개 메시지가 모두 String interpolation 포함 동적 문자열이라 catalog matching이 일어나지 않아 영어 모드에서도 한국어 그대로 노출됐음.
  - `String(format: "...%@...".loc, args…)` 패턴으로 분리해 catalog lookup이 동작하도록 수정.
  - 새 source key 5개 + en 번역 추가 (`📥 새 버전 v%@ 사용 가능 (현재 v%@)`, `✓ 최신 버전입니다 (v%@)`, `⚠️ 로컬 버전(v%@)이 …`, `확인 실패: 서버 응답 %d`, `확인 실패: %@`).
  - 죽은 interpolation source key 정리.

## [1.1.1] — 2026-05-31

### Fixed

- **In-app 업데이트 명령에 옛 cask 이름 잔존** — v1.0의 CursorHighlight → Cluxo 이름 변경 후 5곳이 누락됐던 것을 정리.
  - `PreferencesView` "지금 업데이트" 버튼이 호출하는 `brew upgrade --cask kykim79/tap/cursorhighlight` → `…/cluxo`. v1.1.0 빌드에선 in-app 업데이트가 실패했음(터미널에서 수동 `brew upgrade --cask kykim79/tap/cluxo`로 우회 가능).
  - Terminal fallback 스크립트와 임시 파일명(`cursorhighlight-upgrade.sh` → `cluxo-upgrade.sh`)도 정리.
  - README.md / README.en.md 설치·업그레이드 안내 명령 cluxo로 통일.
- **README 라디얼 메뉴 발견성** — 마우스 좌클릭 길게 누름(0.5s)과 트랙패드 길게 누름으로도 동일하게 열린다는 점을 단축키 표와 기능 설명에 명시. 트랙패드 제스처 시각 피드백(실험적) 항목도 새로 추가.

## [1.1.0] — 2026-05-31

### Added

- **UI 언어 선택** — 메뉴바 우클릭 메뉴와 환경설정 "정보" 탭에서 시스템 기본 / 한국어 / English 즉시 선택. 변경 시 alert로 "지금 재시작 / 나중에" 안내. 새 인스턴스로 자동 재시작(`open -n`).
  - 구현: `CursorSettings.PreferredLanguage` enum + `@Persisted("preferredLanguage")`. `main.swift`에서 `NSApplication` 인스턴스 생성 전 `AppleLanguages` 키 override. `.system` 선택 시 키 자체 삭제로 macOS 시스템 언어 fallback.

### Changed

- **i18n 대대적 영어 번역 보강** — 기존엔 영어 모드에서도 환경설정·라디얼 메뉴·notification 대부분이 한국어로 표시되던 문제 해결.
  - 원인: SwiftUI `LocalizedStringKey` 자동 추출은 정적 리터럴만 인식. `Text(enum.label)`처럼 String 변수는 fixed로 표시되어 catalog matching 자체가 일어나지 않았음.
  - `Localization.swift` 새 helper — `extension String { var loc: String { NSLocalizedString(self, comment: "") } }`. 한 줄로 동적 String을 catalog lookup.
  - `CursorSettings`의 `RingColor`/`RingShape`/`RingSize`/`AnimationSpeed`/`BorderWeight`/`BorderStyle`/`RadialMenuItem`/`SubItem` label 모든 case에 `.loc`.
  - `TrackpadGesture.label`, `PrefSection.label`, `desc()`, `PrefTab.label`, `window.title`, `ColorSwatch`, `ShortcutRow`, Lens Size Picker, `String(format: "%.1f초", …)` format string 등에 `.loc` 적용.
  - `Localizable.xcstrings`에 새 source key + en 번역 약 180개 추가 (총 83 → 약 260 keys). enum 토큰부터 환경설정 긴 설명문까지 UI 노출 모든 한국어 문자열 포함.
- **환경설정 창 폭 확장** — 영어 라벨 길이 수용. 창 520×580 → 620×600, `PrefSection` label 폭 100 → 140, sub-row 라벨 폭 70 → 100.

### Known Limitations

- 라디얼 메뉴·notification의 String interpolation 포함 동적 문자열(예: "켜짐 · 130pt")은 일부 component만 영어로 변환되어 부분 한국어가 남을 수 있음. 후속 PR에서 component 분리 예정.

## [1.0.0] — 2026-05-31

### Changed (BREAKING)

- **앱 이름 변경: CursorHighlight → Cluxo** — 단순 커서 강조 도구로 시작했으나 v0.7.0까지 라디얼 메뉴·그리기 7종·키스트로크·인스펙터·자동 모니터 감지 등 발표/스크린캐스트 종합 도우미로 진화. 새 정체성 반영. cursor + lux(빛) 합성어 — 빛나는 커서, unique한 신조어.
  - **Bundle ID**: `com.ktoy.CursorHighlight` → `com.ktoy.Cluxo`
  - **앱 파일**: `CursorHighlight.app` → `Cluxo.app`
  - **GitHub repo**: `kykim79/CursorHighlight` → `kykim79/Cluxo` (별도 마이그레이션)
  - **Homebrew Cask**: `kykim79/tap/cursor-highlight` → `kykim79/tap/cluxo` (별도 PR)
  - **소스 디렉토리**: `Sources/CursorHighlight` → `Sources/Cluxo`, `Tests/CursorHighlightTests` → `Tests/CluxoTests`
  - **재설치 시 TCC 권한 재부여 필요** — 새 Bundle ID라 기존 권한 무효. 시스템 설정에서 4종 권한(손쉬운 사용·입력 모니터링·화면 녹화·이벤트 전송) 재부여.

### Added (v0.7.0 누적 — Cluxo 1.0 마일스톤에 포함)

(v0.7.0 section 참조 — 그리기 도구 7종, 라디얼 menu long-press 트리거, 단축키 재정의, 도구 toolbar 등 모두 1.0에 포함)

### Migration (기존 사용자)

```bash
# 기존 앱 제거
brew uninstall --cask cursor-highlight   # 또는: rm -rf /Applications/CursorHighlight.app
# 옛 권한 정리 (선택)
tccutil reset Accessibility com.ktoy.CursorHighlight
tccutil reset ScreenCapture com.ktoy.CursorHighlight
tccutil reset ListenEvent com.ktoy.CursorHighlight

# 새 앱 설치
brew install --cask kykim79/tap/cluxo   # Cask 갱신 후
```

## [0.7.0] — 2026-05-31

### Added

- **그리기 모드 도구 7종 확장** — v0.6.0의 펜·직선·화살표에 4종 추가:
  - **사각형** (Cmd+드래그) — 코드 영역·UI 요소 박스 강조
  - **타원** (Cmd+Shift+드래그) — 원형 강조
  - **형광펜** (Cmd+Opt+드래그) — 25pt 반투명 영역 강조 ("이 부분 보세요")
  - **번호 뱃지** (Shift+Opt+클릭) — 자동 번호 1·2·3... step-by-step 시연용. ringColor 채움 + 흰색 외곽선/숫자
- **Cmd+Z 마지막 도형 제거** — 그리기 모드 활성 중에만 소비 (다른 앱 undo 영향 없음). 뱃지 제거 시 counter도 함께 감소
- **두께 조절 `[` / `]`** — 5단계 [2, 4, 6, 10, 14]pt, 그리기 모드 활성 중에만 키 소비. 이미 그린 도형엔 영향 없음 (per-shape 캡처)
- **모디파이어 우선순위 명문화** — Shift+Opt = badge > Cmd+Opt = highlighter > Cmd+Shift = ellipse > Cmd = rectangle > Opt = arrow > Shift = line > 그 외 = pen
- **그리기 도구박스 (영구 표시)** — 그리기 모드 ON 시 화면 좌하단에 7개 도구·5단계 두께·7색 팔레트가 vibrancy material로 항상 표시. 클릭으로 도구·두께·색 직접 선택, drag handle로 위치 이동(화면 안 clamp). modifier preview로 단축키 사용자엔 즉시 도구 미리보기. 첫 5회 사용 시 6초간 하단에 단축키 cheat sheet 자동 표시.
- **DrawingStateTests +17 cases** — 신규 도구 분기, undo, lineWidth 조절/clamp, badge counter 증감/reset, per-shape lineWidth 캡처 검증.
- **흰색 링 (⌃⌥7)** — 7번째 색으로 추가. 다크 모드/녹화 화면 위에서 high contrast. 도구박스 뱃지·뱃지 도형 텍스트는 WCAG luminance(L>0.6) 기반 자동 dark/light 전환.
- **장단축키 / Inspector 사용자 재정의** — ⌃⌥, (radial), ⌃⌥D (drawing), ⌃⌥I (inspector) 단축키를 환경설정의 KeyRecorder로 자유 키 지정 가능. 색 1~7·줌·순환 등 예약 키와 충돌 시 inline 경고.
- **마우스 좌클릭 long press → radial menu (0.5s)** — 트랙패드/원-핸드 호출용. 5pt deadband로 드래그 false-trigger 방지.

### Changed

- **링 색상 단축키 재배치 (확장성)** — 숫자 1~7을 색 전용으로 예약하고, 순환 키는 알파벳으로 이동:
  - ⌃⌥0 (색 순환) → **⌃⌥C** (Color cycle)
  - ⌃⌥7 (모양 순환) → **⌃⌥H** (sHape cycle)
  - ⌃⌥7 = 흰색 링 (신규)
  - **이유:** 색이 늘어날 때마다 cycle 키를 옮기지 않아도 되도록 — 숫자 = 색, 알파벳 = cycle 컨벤션 확립.
- `DrawingState.Shape`에 `lineWidth: CGFloat` + `badgeNumber: Int?` property 추가
- `DrawingState`에 `lineWidth: CGFloat` (Published, 기본 4) + `badgeCounter: Int` (기본 1) state 추가
- `clearAndExit()` 확장 — 도형 clear 외 counter/lineWidth도 초기값 reset
- `Tokens.Drawing` 확장 — `lineWidthSteps`, `highlighterWidth/Opacity`, `badgeRadius/BorderWidth/FontSize`, `Toolbar.*` 추가
- `CursorSettings.RingColor` enum case 순서 변경: yellow, red, blue, green, cyan, purple, **white**, custom (⌃⌥1~7 매핑 안정화)
- `Color.needsDarkText` extension 추가 (WCAG luminance) — 밝은 색 위 텍스트 가독성 보장
- **도구박스 selection vs 색 채널 분리** — 기존 `accent.opacity(0.9)` fill 배경(색이 큰 면적 차지) → 색은 외곽 ring(작은 면적)에만, selection은 고정 `white.opacity(0.18)` surface tint로 표시. ringColor 변경 시 luminance contrast 계산 필요 없는 구조. `toolButton`/`thicknessButton`에서 `needsDarkText` 분기 제거 (colorButton은 본질이 색 표시라 유지)

## [0.6.0] — 2026-05-31

### Added

- **그리기 모드 (⌃⌥D)** — 발표·스크린캐스트용 화면 annotation. ⌃⌥D 토글로 모드 ON, 좌클릭 드래그로 그리기. 모드 OFF 시에도 도형은 유지 — 그린 후 모드 끄고 마우스로 발표 진행, 다시 켜서 추가 가능.
  - **도구 (모디파이어 기반):** 그냥 드래그 = 펜(free stroke) · Shift+드래그 = 직선 · Opt+드래그 = 화살표(끝에 ±30° arrowhead). Sketch/Figma 컨벤션.
  - **색:** 현재 ringColor follow (DESIGN.md Active = ringColor follow 일관성).
  - **ESC:** 모든 도형 clear + 모드 종료.
  - **시각 단서:** 모드 활성 시 cursor 옆 `+` 인디케이터.
  - 그리기 모드 활성 중 좌클릭 down·drag·up 모두 underlying app에 전달 안 함 (overlay 캡처 전용).
- **Radial menu SF Symbols 통일** — 메인 sector(🔦→`flashlight.on.fill` 등 8종)와 효과/좌표 sub(💡→`lightbulb.fill` 등 6종) 아이콘이 emoji → SF Symbol로 전환. 일관 선화 두께·macOS HIG 정렬. PreferencesView 탭은 이미 SF Symbols 사용 중. 알림(keystroke overlay) emoji는 transient text라 유지.

### Changed

- `RadialMenuItem.subLabels: [String]` → `subItems: [SubItem]` 구조로 변경. SubItem은 optional SF Symbol icon + label 조합. 값 선택형 sub(반경/줌/색/시간 등)는 icon=nil 텍스트만, 카테고리형 sub(효과·좌표/각도)는 icon 노출.
- `RadialMenuItem`에 `icon: String`(SF Symbol)과 `label: String` property 추가 — 메인 sector 단일 source.
- `MouseEventMonitor`에 `isDrawingModeActive` 플래그 + `onDrawingDrag`/`onDrawingRelease` 콜백 추가. 그리기 활성 중 leftMouseDragged·leftMouseUp을 그리기 콜백으로 라우팅 + underlying 차단.

## [0.5.11] — 2026-05-30

### Added

- **Radial Menu (⌃⌥,)** — 마우스 커서 위치에 8 sector ring 메뉴. 메뉴 활성 중 sub 클릭으로 여러 효과/설정을 연속 토글 가능. 닫기: ⌃⌥, 다시 / ESC / dead zone(✕) 클릭. 메뉴 영역(subOuter 230pt) 바깥에선 모든 강조 해제 — 실수 클릭 보호.
  - 8 sector: 🔦 스포트라이트 / 🔍 돋보기 / ✨ 효과 / 🔘 링크기 / 🎨 링색 / ⭕ 링모양 / 📐 좌표/각도 / ⌨ 키 입력
  - ✨ 효과 sub 4종 (글로우·트레일·정지펄스·코멧)
  - 📐 좌표/각도 sub 2종 (좌표 표시·드래그각도) — 위치/방향 라벨 카테고리로 묶음
  - 거리 토큰: dead 50 / mainOuter 150 / subOuter 230 / edgeClamp 240
  - 현재 active 상태를 **wedge 바탕색**으로 표시 (accent 40%) + 중앙 컨텍스트에 "n/m 켜짐" / 현재값 동시 노출
  - 화면 가장자리 clamp — cursor가 모서리 가까이여도 메뉴가 잘리지 않음
- **인스펙터 (⌃⌥I)** — cursor 옆에 시스템 좌표(Quartz top-left) 라벨. 디자인/개발 디버깅용. radial menu 📐 sub로도 접근.
- **드래그 거리 라벨** — 드래그 각도 라벨에 거리(pt) 동시 표시.
- **DESIGN.md + DesignTokens.swift** — 색/spacing/corner radius/모션/radial 거리/notification 포맷을 토큰화. RadialMenuView·SpotlightView·KeystrokeDisplayView·InspectorView가 하드코딩 대신 `Tokens.*` 참조. 새 효과 추가 시 일관성 baseline.

### Changed

- **MouseEventMonitor** `.listenOnly` → `.defaultTap`. 평소엔 통과시키되 radial menu 활성 중에만 좌클릭 소비 → underlying app으로 누수 방지.
- **드래그 컴맷 테일 → 드래그 코멧 테일** — 환경설정 라벨 오타 수정 + Localizable.xcstrings 동기화.

## [0.5.10] — 2026-05-30

### Fixed

- **v0.5.9 빌드 실패 fix → 통합 릴리스** — v0.5.9 커밋에서 레이저 포인터 코드 제거할 때 정지 펄스 트리거 조건의 `!runtime.isLaserPointerActive` 참조를 놓쳐 CI 컴파일이 실패해 v0.5.9 릴리스가 만들어지지 못했다(v0.5.2/v0.5.3와 동일 패턴). 그 참조 제거 + 같은 변경 사항(레이저 포인터 폐기)을 v0.5.10으로 통합 릴리스.

## [0.5.9] — 2026-05-30 *(빌드 실패로 미배포 — v0.5.10에서 통합)*

### Removed

- **레이저 포인터 기능 폐기** — v0.5.8에 추가한 레이저 포인터(오른쪽 ⌥ hold, 시스템 cursor를 빨간 점으로 전환)는 평소엔 깜빡임 없이 잘 동작하는 듯 보였으나, **클릭하면 active context가 다른 앱으로 옮겨가면서 cursor가 즉시 그 앱의 cursor로 덮여 빨간 점이 깜빡거리는** 본질적 한계가 확인됐다. `NSCursor.set` cross-app, `CGDisplayHideCursor`, hold 방식 어느 우회로도 macOS의 cross-app cursor 모델을 안정적으로 우회 불가 → 기능 자체 제거. 모양 cycle(⌃⌥7)·정지 펄스는 그대로 유지.

## [0.5.8] — 2026-05-30

### Added

- **링 모양 순환 단축키 (⌃⌥7)** — 누를 때마다 원형 → 둥근 사각형 → 마름모로 순환. 색 단축키(⌃⌥1~6, ⌃⌥0 cycle)와 같은 그룹.
- **정지 펄스** — 마우스가 1.5초 멈춰 있으면 현재 ring shape·색으로 1회 외곽 확장 fade. "여기 보세요" 자연스러운 강조 동작. 환경설정 → 동작 → "정지 시 펄스 강조"로 OFF 가능 (default ON).
- **레이저 포인터 (오른쪽 ⌥ hold)** — 오른쪽 Option 키를 단독으로 누르고 있는 동안 시스템 cursor가 빨간 점으로 바뀌고, 떼면 즉시 원래 cursor로 복귀. 발표·녹화 중 한 손으로 호출 가능, 다른 ⌃⌥ 단축키와 충돌 없음.
  - 구현: `NSCursor.set()` cross-app + 매 mouseMove 재 set + `didResignActiveNotification`에서 재 activate 조합으로, macOS 26.x에서 cursor 모양만 변경(visibility 토글 없음)이라 클릭 시 깜빡임도 없고 `flagsChanged` 이벤트 기반이라 auto-repeat 소리도 없음.

## [0.5.7] — 2026-05-29

### Fixed

- **낯선 모니터가 아닌데도 키스트로크가 계속 표시되던 버그** — 자동 키스트로크 상태(`autoKeystrokeActive`·`keystrokeStateBeforeAuto`)가 메모리 변수라, 앱 재시작 시 "우리가 자동으로 켰다"는 사실이 유실됐다. 그 결과 낯선 모니터로 자동 ON된 키스트로크가 재시작 후엔 모니터를 분리하거나 신뢰 등록해도 복원(꺼짐)되지 않고 `isKeystrokeEnabled`(영구 저장)가 ON으로 남았다. 두 상태를 `UserDefaults`에 persist해 재시작 후에도 올바르게 복원되도록 수정. 또 신뢰 모니터 등록·기능 토글 등 설정 변화를 구독해 `evaluateAutoKeystroke`를 즉시 재평가 — 같은 세션에서도 바로 반영된다.

## [0.5.6] — 2026-05-29

### Added

- **업데이트로 깨진 권한 자동 초기화** — ad-hoc 빌드는 업데이트마다 cdhash가 바뀌어 TCC 권한이 깨지는데(시스템 설정엔 체크돼 보이지만 실제로는 작동 안 함), 그동안 사용자가 권한을 직접 껐다 켜야 했다. 이제 **버전이 바뀐 실행에서 권한이 실제로 깨진(missing) 경우에만** 해당 권한의 TCC 엔트리를 `tccutil reset`으로 초기화하고 시스템 목록에 재등록한다 — 사용자는 시스템 설정에서 켜기만 하면 된다. 정상 유지된 권한과 신규 설치 첫 실행은 건드리지 않는다. (버전 기록은 이 버전부터 시작하므로 **v0.5.6 이후의 업데이트**부터 동작한다.)

### Internal

- `PermissionsManager.isUpdateLaunch(previous:current:)`·`resetTCCEntries(for:)`, `PermissionType.tccServiceName` 추가. 업데이트 감지는 `UserDefaults`의 `lastRunVersion` 비교. 권한 reset 시 `os.Logger`로 진단 로그 1줄. 순수 로직 단위 테스트 5개 추가(총 72개). PostEvent는 앱이 이벤트를 inject하지 않아 대상에서 제외.

## [0.5.5] — 2026-05-29

### Added

- **스포트라이트·돋보기가 ring shape를 따라감 (실제 구현)** — v0.5.3 CHANGELOG가 이 기능을 주장했지만, 실제 v0.5.3 커밋은 `CHANGELOG.md`·`project.yml`만 바꾼 빈 커밋이라 코드가 전혀 없었다(언급된 `SpotlightMask`·`MagnifierLensView` struct도 부재). 이번에 실제로 구현: 스포트라이트의 밝게 뚫리는 cutout과 돋보기 렌즈의 clip·외곽선이 선택한 ring shape(원형/둥근 사각형/마름모)를 따른다. gradient는 radial 유지(중심→가장자리 fade). `RingShape.anyShape`(v0.5.2 인프라) 재사용 — 원형은 기존과 동일 렌더.

## [0.5.4] — 2026-05-29

### Fixed

- **클릭 리플 효과 빌드 실패 수정 — v0.5.2·v0.5.3 미배포 복구** — v0.5.2에서 좌·우클릭·더블클릭·흔들기 효과 호출부에 `ringShape` 인자를 추가했으나 `ClickRippleView`·`LeftClickRippleView`·`RightClickRippleView`·`DoubleClickBurstView`·`ShakeEffectView`·`ExpandingRing` 정의에는 `ringShape` 프로퍼티가 빠져 컴파일이 실패했다. 이 때문에 v0.5.2·v0.5.3 릴리스 빌드가 CI에서 실패해 배포되지 못했다(공개 최신은 v0.5.1에 머묾). 누락된 정의를 채워 좌클릭(1중)·우클릭(2중+회전)·더블클릭(채움+외곽선)·흔들기(3중 확장)가 모두 선택한 ring shape를 따르도록 완성 — v0.5.2 CHANGELOG의 의도대로 동작.
- **Xcode 26.5 `ForEach` 타입 추론 회귀 대응** — 효과 배열을 도는 `ForEach`가 `Binding<C>` 오버로드로 잘못 해소돼 컴파일이 깨지던 문제를 `id: \.id` 명시로 해결(7곳). 구버전 Xcode와도 호환.

## [0.5.3] — 2026-05-29

### Changed

- **스포트라이트·돋보기도 ring shape를 따라감** — v0.5.2에서 클릭 효과를 ring shape에 맞췄는데, 스포트라이트 밝은 영역과 돋보기 렌즈는 여전히 원형 고정이었다. 이제 둘 다 선택한 ring shape(원형/둥근 사각형/마름모)와 같은 모양으로:
  - **스포트라이트** — 어두운 오버레이에서 밝게 뚫리는 영역이 ring shape를 따름 (마스크 cutout).
  - **돋보기** — 확대 렌즈 외형(clip + 외곽선)이 ring shape를 따름.

### Internal

- `SpotlightMask`·`SpotlightOverlayView`·`MagnifierLensView`에 `ringShape` 전달. cutout/clip을 `RingShape.anyShape.path(in:)`로 통일 — v0.5.2의 효과 shape 인프라 재사용. 원형은 기존과 동일 렌더.

## [0.5.2] — 2026-05-28

### Changed

- **클릭·효과가 ring shape를 따라감** — 기존엔 ring을 둥근 사각형·마름모로 바꿔도 클릭 파동·버스트·흔들기·휠클릭이 항상 원형(우클릭만 마름모)이라 안 어울렸다. 이제 모든 효과가 선택한 ring shape(원형/둥근 사각형/마름모)와 같은 모양으로:
  - **좌클릭** — ring shape 1중 파동 (흰색)
  - **우클릭** — ring shape 2중 파동 + 회전 (색·2중·회전으로 좌클릭과 차별)
  - **더블클릭** — ring shape 버스트 (채움 + 외곽선)
  - **휠클릭** — ring shape 2개가 반대 방향 회전하며 확장 (회전 의미 유지)
  - **흔들기 SOS** — ring shape 3중 확장
  - 스크롤 화살표·키스트로크·클립보드 이모지는 모양 무관이라 그대로.

### Internal

- `CursorSettings.RingShape.anyShape` (AnyShape) — 모든 효과가 재사용하는 type-erased shape. `SquircleShape` struct 분리 (cornerRadius = 28% 비율). 효과별 `Circle()`/`RhombusShape()` 하드코딩 제거. 미사용 `Arc` shape 삭제.

## [0.5.1] — 2026-05-28

### Fixed

- **v0.5.0 빌드의 트랙패드 기능 누락 회귀** — v0.5.0 tag가 트랙패드 제스처(v0.4.2~v0.4.4)가 merge되기 전 commit을 가리킨 채 release돼, 트랙패드 swipe·핀치 효과와 전역 단축키 consume 수정이 빠진 빌드가 나갔다. 코드는 이미 main에 올바르게 merge돼 있어 버전만 범프해 재배포. 트랙패드 제스처 + 낯선 모니터 자동 키스트로크 둘 다 포함.

## [0.5.0] — 2026-05-18

### Added

- **낯선 모니터 자동 키스트로크** — 신뢰 목록에 없는 외장 모니터(회의실·강의실 등)에 연결되면 키스트로크 표시가 자동으로 켜짐. 발표 상황을 모니터로 감지. 모니터 분리 시 원래 상태로 복원 (자동 ON 전 이미 켜둔 상태였으면 유지).
  - **신뢰 모니터 등록** — 환경설정 > 동작 탭에 현재 연결된 외장 모니터 목록 + 신뢰 체크박스. 자주 쓰는 데스크탑 모니터는 신뢰 등록해 자동 활성화에서 제외.
  - **안정적 식별** — `CGDisplayCreateUUIDFromDisplayID`로 물리 디스플레이 UUID. 재연결해도 같은 모니터 인식 (EDID 있는 경우). default OFF.

### Internal

- `MonitorIdentity.swift` — NSScreen 확장 (displayID/stableUUID/isBuiltin/friendlyName) + `ExternalMonitor` 스냅샷.
- `CursorSettings`: `autoKeystrokeOnUnknownMonitor` (@Persisted) + `trustedMonitorUUIDs` ([String], UserDefaults 직접).
- `AppDelegate.evaluateAutoKeystroke()` — `screensChanged()` + launch 시 호출. 자동 ON/OFF 상태 추적 (autoKeystrokeActive + keystrokeStateBeforeAuto로 복원).

## [0.4.4] — 2026-05-27

### Fixed

- **트랙패드 좌·우 스와이프 효과 가시성 / 중복** — Space 전환 중 컴포지터 스냅샷에 effect가 묻혀 슬라이드 종료 후에야 보이던 문제, 연속 swipe 시 이전 화면 effect와 새 화면 effect가 겹쳐 보이던 문제를 해결. boundary(끝단)에서는 즉시 softReveal로 발사하고, 중간 화면에서는 `CGSManagedDisplayGetCurrentSpace`로 Space commit을 50ms 간격 polling해 슬라이드 종료 시점에 자연스럽게 합류시킴. 가장 최근 swipe의 firedAt만 살리는 stale 보호로 빠른 연속 swipe 시 항상 마지막 swipe의 effect만 표시.

### Added

- **입력 모니터링 권한 자동 등록** — 앱 실행 시 `CGRequestListenEventAccess`로 silent 등록 호출. macOS Sonoma+에서 `IOHIDRequestAccess`가 prompt를 안 띄우는 회귀가 있어 CoreGraphics 쪽 private API로 우회. 첫 실행 시 macOS 표준 prompt 한 번 뜨고 시스템 설정 → 입력 모니터링 목록에 앱이 자동 등장.
- **권한 안내 UI 정리** — 환경설정 → 돋보기 탭의 화면 녹화 권한 배너를 작은 info 아이콘 + caption + 작은 "설정 열기" 버튼으로 축소. ad-hoc 사이닝 앱이 자동 등록되지 않는 경우 시스템 설정에서 "+" 버튼으로 직접 추가하는 가이드 추가.

### Internal

- Space commit 타이밍 차이(외장 ~580ms, 내장 600~1000ms+)는 OS 동작이라 polling deadline 1.6s로 양쪽 흡수. NSWorkspace의 `activeSpaceDidChangeNotification`이 내장 모니터에서 안 오는 케이스 대비해 `CGSManagedDisplayGetCurrentSpace` 디스플레이별 query로 fallback.

## [0.4.3] — 2026-05-26

### Added

- **트랙패드 시스템 제스처 효과** (실험적, 기본 OFF) — 4·5손가락 핀치(Launchpad / Show Desktop), 3·4손가락 위·아래 스와이프(Mission Control / App Exposé), 3·4손가락 좌·우 스와이프(Space 전환)에 시각 피드백. 환경설정 → 동작 → 기타 → "트랙패드 제스처 효과"에서 켬.

### Internal

- macOS는 멀티터치 시스템 제스처를 컴포지터 레벨에서 처리해 `NSEvent`/`CGEventTap` 같은 공식 API로 안 보임. 비공식 `MultitouchSupport.framework`를 `dlopen`해서 raw 터치 frame을 직접 읽음 (BetterTouchTool/MiddleClick 등이 쓰는 이 분야 표준 우회로). macOS 업데이트로 깨질 수 있어 `isAvailable` 가드로 graceful no-op 처리. 토글 OFF 시 service 시작 자체 안 함 → CPU 0.
- `TrackpadGestureClassifier`를 순수 함수로 분리해 18개 단위 테스트로 검증 — swipe threshold 0.08(정규화), pinch threshold 0.05, 일관성 검사 tolerance 0.02. 수평 swipe는 시스템 Space slide 애니메이션과 시각 경쟁 회피 위해 0.2초 지연 fade-in.

## [0.4.2] — 2026-05-24

### Fixed

- **전역 단축키가 포커스된 앱으로 새던 버그** — `⌃⌥` 단축키를 `NSEvent.addGlobalMonitorForEvents`(수동 모니터)로 받아, 우리 핸들러가 처리하면서도 같은 키가 포커스 앱에도 그대로 전달됐다. 예: 돋보기 토글 `⌃⌥M`이 YouTube 쇼츠의 `M`(음소거)로 새고, `⌃⌥0~6`이 YouTube 숫자 탐색으로 샜다. 키보드 핸들링을 마우스와 동일한 CGEventTap(`.defaultTap`)으로 바꿔, 우리가 처리하는 `⌃⌥` 단축키는 이벤트를 삼킨다(consume). 일반 타이핑·`⌘⇧3/4/5`·`⌘V`는 그대로 통과해 키스트로크 표시 등 기능 유지.

## [0.4.1] — 2026-05-18

### Added

- **README.en.md** — 영어 README. 한국어 README 상단에서 링크. 다국어 앱에 어울리는 docs.
- **단위 테스트 9개 추가** — `DragAngleLabelTests` (atan2 라디안 → 시계방향 12시 기준 0~359° 변환 + 8방향 화살표 매핑). 총 47 tests.

### Changed

- **환경설정 윈도우 다국어 점진** — 5개 탭 이름, 9개 섹션 헤더, 11개 토글 라벨, 5개 LabeledContent 라벨, InfoTab 9개 항목 (앱 정보/버전/개발자/업데이트 등). SwiftUI Text/Toggle/Section/Label은 자동 LocalizedStringKey라 코드 변경 없이 `Localizable.xcstrings`에 key + en 번역만 추가.

### Internal

- `DragAngleLabel.displayDegrees`와 `directionArrow`를 `static func`으로 분리 — Tests 접근 가능. View 본문에서는 같은 함수를 호출.

## [0.4.0] — 2026-05-18

### Added

- **영어 다국어 지원 (English localization)** — `Localizable.xcstrings` String Catalog 도입. macOS 시스템 언어가 영어인 사용자에게 영어로 표시. 한국어 사용자는 그대로.

### Localized

- 메뉴바: 환경설정, 스포트라이트, 돋보기, 키스트로크, 스크린샷 모드, 비활성화/활성화, 종료
- 권한 alert: 제목 + 본문 단계별 안내 + 4개 권한 이름 (손쉬운 사용/화면 녹화/입력 모니터링/입력 보내기) + 버튼 (시스템 설정 열기/모든 패널 열기/나중에)
- 상태 알림 toast: 스포트라이트/키스트로크/스크린샷 모드 켜짐·꺼짐, 돋보기 줌 level

### Internal

- `project.yml`에 `developmentLanguage: ko` + `LOCALIZATION_PREFERS_STRING_CATALOGS: YES` 설정.
- `String(localized:)` API 사용 (macOS 12+). 코드의 한국어 literal이 그대로 xcstrings 키로 동작.
- 빌드 시 `en.lproj` + `ko.lproj` 자동 생성, 시스템 언어 따라 자동 선택.

### Not yet localized (v0.4.x 점진)

- 환경설정 윈도우 전체 (탭 이름, 옵션 라벨, 설명문, 정보 탭의 Motion Semantics 등)
- 색상 이름 (노란색/빨간색/...) — RingColor.label
- 색상 cycle toast (🎨 ColorName)
- README, 설치/권한 안내문

## [0.3.1] — 2026-05-18

### Added

- **⌃⌥0 링 색상 순환** — 발표 중 빠른 색 변경용. 한 키로 다음 색 (1~6 개별 키 누르기 귀찮을 때).
- **드래그 각도 라벨** — 드래그 중 cursor 우상단에 "↗ 45°" 라벨 (8방향 화살표 + degrees). 도면·일러스트레이션에서 각도 확인. 환경설정 동작 탭에서 토글, default OFF.

### Changed

- **환경설정 돋보기 배율 Picker → Slider** — 1.5/2/3/4 4단 segmented picker를 0.5 step slider + "2.5×" 값 라벨로. 단축키 ⌃⌥= / ⌃⌥-의 0.5 step과 일관 + 2.5x, 3.5x 같은 중간 값도 선택 가능.

## [0.3.0] — 2026-05-17

### Added

- **휠 클릭 (middle click) 효과** — 마우스 button 2 누르면 두 개의 호(arc)가 반대 방향으로 회전하며 확장 fade out. 좌/우 클릭의 단순 파동과 차별 — "휠 클릭"의 회전 의미가 시각적으로 전달.
- **Scroll 진폭 비례 화살표 크기** — 기존엔 모든 스크롤이 같은 크기. 이제 deltaY/deltaX에 비례 (트랙패드 1지손 ~17pt, 휠 한 칸 ~20pt, 강한 swipe 30+pt). 작은 정밀 스크롤과 큰 page 스크롤을 한눈에 구분.
- **돋보기 줌 ⌃⌥= / ⌃⌥- 단축키** — 돋보기 켜진 상태에서 빠른 줌 in/out. 환경설정 안 열고 0.5x step 조정. clamp 1.5x ~ 4.0x.
- **줌 변경 toast** — 줌 단축키 누르면 "🔍 돋보기 줌 2.5x" 짧은 알림. 현재 줌 level을 즉시 확인.

## [0.2.10] — 2026-05-17

### Changed

- **권한 alert 본문 강화** — ① 시스템 설정 열기 ② 항목 클릭 후 「-」 버튼으로 제거 ③ 앱 다시 실행 단계별 안내. cdhash 변경으로 토글 ON 상태인데도 stuck인 경우 제거 후 재부여만 동작한다는 점 명시.
- **앱 이름 자동 클립보드 복사** — alert 띄울 때 "CursorHighlight" 문자열을 클립보드에 복사 → 시스템 설정 검색창에 ⌘V로 바로 붙여넣기.
- **「모든 패널 열기」 버튼** — missing 권한이 2개 이상이면 표시. 0.5초 간격으로 각 권한 패널 순차 오픈 → 사용자가 한 번에 다 처리 가능.

## [0.2.9] — 2026-05-17

### Fixed

- **Launch 시 권한 체크 false negative** — v0.2.6은 launch 1초 후 단발 체크라 TCC 권한 동기화가 안 끝난 상태에서 false 반환 → 이미 부여된 권한도 missing이라 안내하던 문제. 1초 간격으로 5번 retry, 모든 시도에서 일관되게 missing인 권한만 진짜 missing 판단. 총 대기 약 6초. 한 번이라도 부여 검출되면 그 권한은 OK 처리.

## [0.2.8] — 2026-05-17

### Fixed

- **Silent 업데이트가 tap 24시간 캐시 때문에 "이미 latest" 잘못 판단** — v0.2.7은 `HOMEBREW_NO_AUTO_UPDATE` 제거만으로 부족. brew의 auto-update가 기본 24시간 interval(`HOMEBREW_AUTO_UPDATE_SECS=86400`)로 일정 시간 안에는 tap fetch를 skip. 새 release 직후 사용자가 click하면 local tap이 옛 cask file에 멈춰 또 no-op. `HOMEBREW_AUTO_UPDATE_SECS=0`로 매 호출마다 강제 update — 5-10초 추가되지만 silent UX에서 한 번이라 trade-off 받아들임.

## [0.2.7] — 2026-05-17

### Fixed

- **Silent 업데이트가 "이미 latest" 잘못 판단** — v0.2.5에서 추가한 `HOMEBREW_NO_AUTO_UPDATE=1` 환경 변수가 tap fetch도 막아 local cask file이 옛 버전에 멈춰 "이미 latest 설치됨" 메시지로 no-op 종료하던 회귀. 환경 변수 제거 → brew가 자동으로 tap 갱신 후 upgrade. 진행 stage에 "Homebrew 갱신 중..." 라벨 추가.

## [0.2.6] — 2026-05-17

### Added

- **Launch 시 권한 자동 체크 + 안내** — 손쉬운 사용 / 화면 녹화 / 입력 모니터링 / 입력 보내기 4개 권한을 launch 1초 후 자동 확인. 일부라도 missing 시 NSAlert로 어느 권한이 부여 안 됐는지 명시 + 「시스템 설정 열기」 버튼으로 첫 missing 패널 직접 오픈. brew upgrade (cdhash 변경)로 권한이 reset되는 macOS 동작에 대비.

### Internal

- `PermissionsManager.PermissionType` enum 추가 (4개 권한 + 각 settingsURL).
- `IOHIDCheckAccess`로 ListenEvent/PostEvent 권한 상태 prompt 없이 조회.
- 기존 단발 `requestAccessibility()` 호출 제거 — 새 통합 alert로 대체.

## [0.2.5] — 2026-05-17

### Changed

- **Silent in-app 업데이트** — "지금 업데이트" 클릭 시 Terminal.app을 띄우지 않고 환경설정 안에서 spinner + 진행 stage(다운로드 중/검증 중/설치 중...) 표시. 성공 시 자동 재시작.
- **실패 시 Terminal fallback** — brew 실패하면 마지막 출력 일부를 monospace로 표시 + 「Terminal로 재시도」 버튼. brew stuck 같은 edge case에 사용자가 직접 대응 가능.

### Internal

- `Process()`로 `/opt/homebrew/bin/brew` 직접 호출 (Apple Silicon) — Intel `/usr/local/bin/brew` fallback.
- LSUIElement는 PATH 최소라 brew 절대 경로 명시.
- `HOMEBREW_NO_AUTO_UPDATE=1` + `HOMEBREW_NO_ANALYTICS=1` + `HOMEBREW_NO_ENV_HINTS=1` 으로 출력 깔끔 + 속도 빠르게.

## [0.2.4] — 2026-05-17

### Changed

- **"지금 업데이트" 자동 재시작** — brew upgrade 성공 후 `pkill -x CursorHighlight && open -a CursorHighlight`를 안내만 출력하던 것을 자동 실행으로 변경. 사용자가 별도 액션 없이 새 버전이 메뉴바에 바로 표시.

## [0.2.3] — 2026-05-17

### Fixed

- **"지금 업데이트" 스크립트의 zsh 호환** — `status=$?`가 zsh에서 read-only built-in 충돌로 실패하던 문제. `if cmd; then ... else ... fi` 직접 구조로 단순화 — 변수 없이 exit 분기. "Enter를 눌러 닫기" 프롬프트도 정상 표시.

## [0.2.2] — 2026-05-17

### Added

- **"지금 업데이트" 버튼** — 환경설정 > 정보 > 업데이트 섹션. 새 버전 감지 시 표시. 클릭하면 임시 shell script 생성 후 Terminal.app으로 자동 실행 (`brew upgrade --cask kykim79/tap/cursorhighlight`). 사용자가 명령어 복사·붙여넣기 안 해도 됨. Homebrew 미설치 사용자는 기존 「Release 페이지」 버튼으로 zip 직접 다운로드.

## [0.2.1] — 2026-05-17

### Added

- **스크린샷 모드 토글** — 메뉴바에 추가. 평소 overlay window의 `sharingType = .none` (자체 돋보기가 자기 overlay 재캡처 방지)이라 외부 `screencapture`/OBS에 잡히지 않던 제약을, 토글 ON 시 `.readOnly`로 일시 해제. 발표 자료/데모 GIF 만들 때 사용. 앱 재시작 시 자동 OFF.
- **README 스크린샷 2장** — hero (스포트라이트 + 보라색 ring), 환경설정 모양 탭.

### Changed

- **README 프로젝트 구조** — God Object 분할 후 새 파일 구조 반영 (State/Services/Views 그룹). 옛 `CursorState.swift` 단일 파일 표기를 4개 store + 6개 service로 갱신.
- **아키텍처 노트** — 돋보기 캡처 `CGWindowListCreateImage` → `ScreenCaptureKit SCStream` 표기. Overlay `sharingType` 동작 설명 추가.

## [0.2.0] — 2026-05-17

사용자에게 의미 있는 첫 release. 드래그 효과 5종 + 자동 모드 + 업데이트 확인 + 안정화.

### Added

- **드래그 속도 비례 glow** — 빠르게 끌수록 ring이 더 환하게 빛남 (발표·녹화에서 가속이 시각적으로 강조).
- **드래그 종료 시 spring snap back** — "탁! 놓았다" 마이크로인터랙션.
- **속도 비례 jelly stretch** — 느린 드래그는 거의 원형, 빠른 드래그는 더 길쭉.
- **드래그 앵커 라인** — 시작점에 작은 dot + 시작점→현재 위치 점선 연결. 의도적 긴 드래그(100pt 또는 1초 이상)에만 자동 fade in. 환경설정에서 토글.
- **드래그 컴맷 테일** — 드래그 중 cursor 뒤에 굵은 streak (발표·녹화 가시성용, default OFF).
- **업데이트 확인** — 환경설정 > 정보 탭에서 GitHub Releases 비교, 새 버전 있으면 안내 + Release 페이지 링크 + `brew upgrade` 명령.
- **메뉴바 빠른 토글** — 메뉴바 아이콘 클릭 시 스포트라이트/돋보기/키스트로크 표시 직접 토글 (✓ state + 단축키 표시).
- **앱별 자동 모드 확장** — Keynote/PowerPoint/Zoom/Teams/WebEx/Discord/Slack/QuickTime/OBS/Loom/CleanShot 등 12개 앱 활성화 시 자동으로 ring 활성. event-driven (즉시 반응).
- **Homebrew Cask 배포** — `brew install --cask kykim79/tap/cursorhighlight` 한 줄로 설치. quarantine 우회 불필요.

### Changed

- **환경설정 색상 섹션 UI 정리** — 8슬롯 4×2 grid (커스텀 swatch 포함, 빈 자리 없음). 커스텀 선택 시만 ColorPicker 노출.
- **돋보기 캡처 backend** — deprecated `CGWindowListCreateImage` → `ScreenCaptureKit (SCStream)` 마이그레이션.
  - 이중 모니터 완전 지원: cursor가 다른 디스플레이로 옮기면 stream 자동 재구성.
- **앱별 자동 모드 동작** — 5초 polling → event-driven (`NSWorkspace.didActivateApplicationNotification`).

### Fixed

- **환경설정 윈도우 누수 — CPU 60% 폭주 수정** — 닫혀도 view tree가 메모리에 살아 매 cursorPosition 60Hz 변경 시 layout 재계산. `windowWillClose`에서 controller 해제로 0%로.
- **비밀번호 필드 force cast 잠재 크래시** — 키스트로크 표시 핫패스의 `AXUIElement` 가드.
- **다중 모니터 스크롤 race** — 한 화면 스크롤 시 다른 화면 스크롤 인디케이터까지 사라지던 문제.
- **흔들기 감지 비대칭** — 수평 흔들기 detect 안 되고 좌하-우상 대각선만 과도 trigger되던 알고리즘 문제. 각 축 독립 추적 + dedup window로 모든 방향 일관.
- **돋보기 1초 후 자동 off** — 권한 polling이 false 일시 감지 시 magnifier 강제 off하던 회귀 제거.

### Internal

- **God Object 분할 (2개)** — `CursorState` (460줄, @Published 44개) → 4개 ObservableObject로. `AppDelegate` (543줄) → 297줄 + 4개 서비스 (`PermissionsManager`, `AppActivationDetector`, `MagnifierCaptureService`, `KeyboardHotkeyHandler`).
- **`@Persisted` PropertyWrapper** — UserDefaults boilerplate 25개 → 한 줄. enum/CGFloat/UInt16 bridging + debounce 옵션.
- **단위 테스트 인프라 + 38개 테스트** — standalone test bundle (test host 없이), `xcodebuild test`로 실행. PersistedTests (11) / DragAngleTests (6) / KeyFormatTests (7) / ShakeDetectionTests (14).
- **GitHub Actions release 자동화** — `git tag vX.Y.Z && git push --tags` 두 줄로 빌드 + zip + GitHub Release + tap repo cask 자동 갱신.
- **xcode-build-server** — SourceKit-LSP가 .xcodeproj 모듈을 정확히 인식하게 BSP 설정. 외부 에디터 (VS Code/Cursor) 진단 깨끗.
- **성능 마이크로** — `primaryScreenHeight` 캐시 (60Hz hotpath의 NSScreen 쿼리 제거), `saveCustomColor` debounce 일관성, `addScrollEffect` 화면별 분리.
- **CursorRingView API 정리** — 매개변수 16개 → `RingAppearance` + `RingMotion` struct (호출부 3줄).

## [0.1.x] — 2026-05-17

초기 release 인프라 검증용. v0.2.0이 사용자에게 의미 있는 첫 release.
