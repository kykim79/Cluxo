import XCTest

/// 트레일·코멧 배타(TrailMode)와 레거시 설정 마이그레이션 검증.
///
/// v1.3.0 이전에는 독립 Bool 2개(isTrailEnabled/isCometTailEnabled)라 **둘 다 켤 수 있었다**.
/// 둘 다 켜면 드래그 중 같은 색 streak가 겹쳐 서로 뭉갠다. TrailMode 하나로 접어
/// "둘 다 켜짐"을 타입 레벨에서 표현 불가능하게 만들었다.
///
/// 마이그레이션이 틀리면 기존 사용자의 설정이 조용히 사라진다 — 그래서 순수 함수로 분리해 검증한다.
@MainActor
final class TrailModeTests: XCTestCase {

    typealias Mode = CursorSettings.TrailMode

    // MARK: - 마이그레이션 결정 로직

    func test_legacyTrailMode_neitherEnabled_isNil() {
        // 아무것도 안 켠 사용자 → 키를 쓰지 않고 넘어간다 (기본값 .none 적용).
        XCTAssertNil(CursorSettings.legacyTrailMode(hadTrail: false, hadComet: false))
    }

    func test_legacyTrailMode_trailOnly_becomesCursor() {
        XCTAssertEqual(CursorSettings.legacyTrailMode(hadTrail: true, hadComet: false), .cursor)
    }

    func test_legacyTrailMode_cometOnly_becomesComet() {
        XCTAssertEqual(CursorSettings.legacyTrailMode(hadTrail: false, hadComet: true), .comet)
    }

    func test_legacyTrailMode_bothEnabled_prefersComet() {
        // 핵심 케이스 — 예전엔 둘 다 켤 수 있었다. 더 강한 효과를 의도했다고 보고 코멧을 남긴다.
        XCTAssertEqual(CursorSettings.legacyTrailMode(hadTrail: true, hadComet: true), .comet)
    }

    // MARK: - 마이그레이션 UserDefaults 반영

    /// 테스트 전용 격리 defaults — .standard를 오염시키지 않는다.
    private func makeDefaults(_ name: String = #function) -> UserDefaults {
        let suite = "CluxoTests.\(name)"
        UserDefaults().removePersistentDomain(forName: suite)
        return UserDefaults(suiteName: suite)!
    }

    func test_migrate_writesTrailModeAndClearsLegacyKeys() {
        let d = makeDefaults()
        d.set(true, forKey: "isTrailEnabled")
        d.set(false, forKey: "isCometTailEnabled")

        CursorSettings.migrateLegacyTrailFlags(d)

        XCTAssertEqual(d.string(forKey: "trailMode"), Mode.cursor.rawValue)
        XCTAssertNil(d.object(forKey: "isTrailEnabled"), "레거시 키는 지워야 다음 실행에서 재적용되지 않는다")
        XCTAssertNil(d.object(forKey: "isCometTailEnabled"))
    }

    func test_migrate_bothEnabled_collapsesToComet() {
        let d = makeDefaults()
        d.set(true, forKey: "isTrailEnabled")
        d.set(true, forKey: "isCometTailEnabled")

        CursorSettings.migrateLegacyTrailFlags(d)

        XCTAssertEqual(d.string(forKey: "trailMode"), Mode.comet.rawValue)
    }

    func test_migrate_neitherEnabled_leavesTrailModeUnset() {
        // 키를 안 써야 @Persisted의 기본값(.none)이 그대로 적용된다.
        let d = makeDefaults()

        CursorSettings.migrateLegacyTrailFlags(d)

        XCTAssertNil(d.object(forKey: "trailMode"))
    }

    func test_migrate_isIdempotent_doesNotClobberUserChoice() {
        // 이미 마이그레이션한 뒤 사용자가 값을 바꿨다면, 재실행이 그걸 덮어쓰면 안 된다.
        let d = makeDefaults()
        d.set(Mode.none.rawValue, forKey: "trailMode")   // 사용자가 명시적으로 껐다
        d.set(true, forKey: "isTrailEnabled")            // (있을 리 없지만) 레거시 키가 남아있어도

        CursorSettings.migrateLegacyTrailFlags(d)

        XCTAssertEqual(d.string(forKey: "trailMode"), Mode.none.rawValue,
                       "trailMode가 이미 있으면 마이그레이션은 건드리지 않는다")
    }

    func test_migrate_runTwice_isStable() {
        let d = makeDefaults()
        d.set(true, forKey: "isCometTailEnabled")

        CursorSettings.migrateLegacyTrailFlags(d)
        CursorSettings.migrateLegacyTrailFlags(d)   // 두 번째 실행은 no-op이어야 한다

        XCTAssertEqual(d.string(forKey: "trailMode"), Mode.comet.rawValue)
    }

    // MARK: - enum 자체

    func test_allCases_orderIsNoneCursorComet() {
        // 환경설정 Picker·라디얼 자식 fan의 표시 순서를 결정한다.
        XCTAssertEqual(Mode.allCases, [.none, .cursor, .comet])
    }

    func test_everyMode_hasLabelAndDesc() {
        for m in Mode.allCases {
            XCTAssertFalse(m.label.isEmpty, "\(m) 라벨 누락")
            XCTAssertFalse(m.desc.isEmpty, "\(m) 설명 누락 — 라디얼 dwell 툴팁이 빈다")
        }
    }

    func test_rawValues_areStable() {
        // rawValue가 UserDefaults에 저장된다. 바꾸면 기존 사용자 설정이 날아간다.
        XCTAssertEqual(Mode.none.rawValue, "none")
        XCTAssertEqual(Mode.cursor.rawValue, "cursor")
        XCTAssertEqual(Mode.comet.rawValue, "comet")
    }
}
