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

MainActor.assumeIsolated {
    let delegate = AppDelegate()
    NSApplication.shared.delegate = delegate
    NSApp.run()
}
