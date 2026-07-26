import XCTest

/// 링 "그리는 방식"을 **테두리 축(`RingBorderStyle`)** 과 **채움 축(`RingFillStyle`)** 으로 분리(15회차)한
/// 레거시 마이그레이션 검증.
///
/// v1.4.x 이전에는 단일 `RingFillStyle`(solid/dashed/dotted/radialTicks/gradient)이 성격이 다른 둘을 섞고
/// 있었다. 두 독립 축으로 분리하면서, 저장돼 있던 구 단일 값을 두 키로 분해하지 못하면 사용자의 링 외형이
/// 조용히 기본값(실선·장식없음)으로 돌아간다(회귀) — 그래서 분해 로직을 순수 함수로 분리해 검증한다.
@MainActor
final class BorderStyleMigrationTests: XCTestCase {

    // MARK: - 분해 결정 로직 (순수 함수)

    func test_split_solid() {
        let s = CursorSettings.legacyRingStyleSplit("solid")
        XCTAssertEqual(s.border, "solid"); XCTAssertEqual(s.fill, "none")
    }

    func test_split_dashed_goesToBorderAxis() {
        // 대시는 테두리 축으로 — 채움은 없음.
        let s = CursorSettings.legacyRingStyleSplit("dashed")
        XCTAssertEqual(s.border, "dashed"); XCTAssertEqual(s.fill, "none")
    }

    func test_split_dotted_goesToBorderAxis() {
        let s = CursorSettings.legacyRingStyleSplit("dotted")
        XCTAssertEqual(s.border, "dotted"); XCTAssertEqual(s.fill, "none")
    }

    func test_split_gradient_goesToFillAxis() {
        // 그라디언트는 채움 축으로 — 테두리는 실선.
        let s = CursorSettings.legacyRingStyleSplit("gradient")
        XCTAssertEqual(s.border, "solid"); XCTAssertEqual(s.fill, "gradient")
    }

    func test_split_radialTicks_goesToFillAxis() {
        let s = CursorSettings.legacyRingStyleSplit("radialTicks")
        XCTAssertEqual(s.border, "solid"); XCTAssertEqual(s.fill, "radialTicks")
    }

    func test_split_unknownAndEmpty_defaultToSolidNone() {
        for raw in ["", "garbage", "SOLID"] {
            let s = CursorSettings.legacyRingStyleSplit(raw)
            XCTAssertEqual(s.border, "solid", "\(raw) → 방어적 solid")
            XCTAssertEqual(s.fill, "none", "\(raw) → 방어적 none")
        }
    }

    /// 분해 결과 rawValue가 실제 enum case로 되살아나는지 — 저장/복원 왕복 계약.
    func test_split_producesValidEnumRawValues() {
        for raw in ["solid", "dashed", "dotted", "gradient", "radialTicks", "garbage"] {
            let s = CursorSettings.legacyRingStyleSplit(raw)
            XCTAssertNotNil(CursorSettings.RingBorderStyle(rawValue: s.border), "\(raw) border rawValue 유효")
            XCTAssertNotNil(CursorSettings.RingFillStyle(rawValue: s.fill), "\(raw) fill rawValue 유효")
        }
    }

    // MARK: - 마이그레이션 UserDefaults 반영

    /// 테스트 전용 격리 defaults — .standard를 오염시키지 않는다.
    private func makeDefaults(_ name: String = #function) -> UserDefaults {
        let suite = "CluxoTests.\(name)"
        UserDefaults().removePersistentDomain(forName: suite)
        return UserDefaults(suiteName: suite)!
    }

    func test_migrate_gradient_splitsIntoTwoKeys() {
        let d = makeDefaults()
        d.set("gradient", forKey: "ringFillStyle")

        CursorSettings.migrateLegacyRingStyle(d)

        XCTAssertEqual(d.string(forKey: "ringBorderStyle"), "solid")
        XCTAssertEqual(d.string(forKey: "ringFillStyle"), "gradient")
    }

    func test_migrate_dashed_movesToBorderAxisFillNone() {
        // 구 .dashed 사용자 → 테두리=점선, 채움=없음. 무회귀 핵심 케이스.
        let d = makeDefaults()
        d.set("dashed", forKey: "ringFillStyle")

        CursorSettings.migrateLegacyRingStyle(d)

        XCTAssertEqual(d.string(forKey: "ringBorderStyle"), "dashed")
        XCTAssertEqual(d.string(forKey: "ringFillStyle"), "none")
    }

    func test_migrate_radialTicks_movesToFillAxisSolidBorder() {
        let d = makeDefaults()
        d.set("radialTicks", forKey: "ringFillStyle")

        CursorSettings.migrateLegacyRingStyle(d)

        XCTAssertEqual(d.string(forKey: "ringBorderStyle"), "solid")
        XCTAssertEqual(d.string(forKey: "ringFillStyle"), "radialTicks")
    }

    func test_migrate_newUser_noLegacyKeys_isNoOp() {
        // 신규 사용자(레거시 원자 없음) → 두 키 모두 미기록, @Persisted 기본값(solid/none)에 맡긴다.
        let d = makeDefaults()

        CursorSettings.migrateLegacyRingStyle(d)

        XCTAssertNil(d.object(forKey: "ringBorderStyle"))
        XCTAssertNil(d.object(forKey: "ringFillStyle"))
    }

    func test_migrate_idempotent_whenBorderStyleAlreadySet() {
        // 이미 두 축으로 분리됨(ringBorderStyle 존재) → 재실행해도 값 불변.
        let d = makeDefaults()
        d.set("dotted", forKey: "ringBorderStyle")
        d.set("radialTicks", forKey: "ringFillStyle")

        CursorSettings.migrateLegacyRingStyle(d)

        XCTAssertEqual(d.string(forKey: "ringBorderStyle"), "dotted")
        XCTAssertEqual(d.string(forKey: "ringFillStyle"), "radialTicks")
    }

    func test_migrate_runTwice_isStable() {
        let d = makeDefaults()
        d.set("gradient", forKey: "ringFillStyle")

        CursorSettings.migrateLegacyRingStyle(d)
        CursorSettings.migrateLegacyRingStyle(d)   // 두 번째 실행은 멱등 no-op

        XCTAssertEqual(d.string(forKey: "ringBorderStyle"), "solid")
        XCTAssertEqual(d.string(forKey: "ringFillStyle"), "gradient")
    }

    func test_migrate_ancientBorderStyleKey_dashedAbsorbed() {
        // 12회차를 건너뛴 직행 업그레이드 — pre-12회차 죽은 borderStyle="dashed"만 남아 있는 경우.
        let d = makeDefaults()
        d.set("dashed", forKey: "borderStyle")

        CursorSettings.migrateLegacyRingStyle(d)

        XCTAssertEqual(d.string(forKey: "ringBorderStyle"), "dashed")
        XCTAssertEqual(d.string(forKey: "ringFillStyle"), "none")
        XCTAssertNil(d.object(forKey: "borderStyle"), "죽은 레거시 키는 정리한다")
    }

    func test_migrate_clearsAncientBorderStyleKeyEvenWithFill() {
        // 레거시 fill이 우선하되, 죽은 borderStyle 키는 언제나 정리한다.
        let d = makeDefaults()
        d.set("gradient", forKey: "ringFillStyle")
        d.set("solid", forKey: "borderStyle")

        CursorSettings.migrateLegacyRingStyle(d)

        XCTAssertEqual(d.string(forKey: "ringBorderStyle"), "solid")
        XCTAssertEqual(d.string(forKey: "ringFillStyle"), "gradient")
        XCTAssertNil(d.object(forKey: "borderStyle"))
    }
}
