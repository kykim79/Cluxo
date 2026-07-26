import AppKit

// 사용자가 메뉴/환경설정에서 선택한 UI 언어를 NSApplication 생성 전에 override.
// .system(또는 키 없음)이면 AppleLanguages를 비워 macOS 시스템 언어 fallback.
if let raw = UserDefaults.standard.string(forKey: "preferredLanguage"),
   let lang = CursorSettings.PreferredLanguage(rawValue: raw),
   let code = lang.languageCode {
    UserDefaults.standard.set([code], forKey: "AppleLanguages")
} else {
    UserDefaults.standard.removeObject(forKey: "AppleLanguages")
}

// 레거시 설정 마이그레이션 — CursorSettings 생성 **전**에 돌려야 한다.
// @Persisted는 property wrapper의 init에서 UserDefaults를 즉시 읽으므로
// CursorSettings.init() 본문에서 옮기면 이미 늦다.
CursorSettings.migrateLegacyTrailFlags()
// 15회차: 링 "그리는 방식"을 테두리 축(RingBorderStyle)·채움 축(RingFillStyle) 둘로 분리.
// 구 단일 ringFillStyle 값을 두 키(ringBorderStyle/ringFillStyle)로 분해(무회귀·멱등).
CursorSettings.migrateLegacyRingStyle()

MainActor.assumeIsolated {
    let delegate = AppDelegate()
    NSApplication.shared.delegate = delegate
    NSApp.run()
}
