import XCTest
@testable import ValetudoApp

final class RobotNoticeTests: XCTestCase {

    private func consumable(_ type: String, percent: Int) throws -> Consumable {
        let json = #"{"type":"\#(type)","subType":null,"remaining":{"value":\#(percent),"unit":"percent"}}"#
        return try JSONDecoder().decode(Consumable.self, from: Data(json.utf8))
    }

    private func event(id: String, cls: String, processed: Bool, message: String? = nil) throws -> ValetudoEvent {
        let messageJSON = message.map { #""message":"\#($0)","# } ?? ""
        let json = #"{"__class":"\#(cls)","id":"\#(id)","timestamp":"2026-11-23T09:54:00.000Z","processed":\#(processed),\#(messageJSON)"type":null}"#
        return try JSONDecoder().decode(ValetudoEvent.self, from: Data(json.utf8))
    }

    // MARK: - Collecting

    func testNothingToReportIsEmpty() throws {
        let notices = RobotNotice.collect(
            error: nil,
            consumables: [try consumable("filter", percent: 80)],
            dockComponents: [DockComponent(type: "water_tank_clean", value: "ok")],
            events: [try event(id: "e1", cls: "DustBinFullValetudoEvent", processed: true)],
            pendingUpdate: nil
        )
        XCTAssertEqual(notices, [])
    }

    func testKindsAndOrderErrorWarningUpdate() throws {
        let notices = RobotNotice.collect(
            error: RobotErrorInfo(message: "LDS jammed"),
            consumables: [try consumable("filter", percent: 12)],
            dockComponents: [DockComponent(type: "water_tank_clean", value: "empty")],
            events: [],
            pendingUpdate: "2026.11.0"
        )
        XCTAssertEqual(notices.map(\.kind), [.error, .warning, .warning, .update])
        XCTAssertEqual(notices.first?.id, "error_LDS jammed")
        XCTAssertEqual(notices.last?.id, "update_2026.11.0")
    }

    func testConsumableBelowThresholdOnly() throws {
        let notices = RobotNotice.collect(
            error: nil,
            consumables: [try consumable("filter", percent: 19), try consumable("brush", percent: 20)],
            dockComponents: [],
            events: [],
            pendingUpdate: nil
        )
        XCTAssertEqual(notices.map(\.id), ["consumable_filter_main"])
    }

    func testOnlyUnprocessedEventsAndErrorEventsAreRed() throws {
        let notices = RobotNotice.collect(
            error: nil,
            consumables: [],
            dockComponents: [],
            events: [
                try event(id: "a", cls: "ErrorStateValetudoEvent", processed: false, message: "LDS jammed"),
                try event(id: "b", cls: "DustBinFullValetudoEvent", processed: false),
                try event(id: "c", cls: "ErrorStateValetudoEvent", processed: true, message: "LDS jammed"),
            ],
            pendingUpdate: nil
        )
        XCTAssertEqual(notices.map(\.id), ["event_a", "event_b"])
        XCTAssertEqual(notices.map(\.kind), [.error, .warning])
    }

    func testDockComponentIdIncludesState() {
        let notices = RobotNotice.collect(
            error: nil,
            consumables: [],
            dockComponents: [DockComponent(type: "water_tank_dirty", value: "full")],
            events: [],
            pendingUpdate: nil
        )
        XCTAssertEqual(notices.map(\.id), ["dock_water_tank_dirty_full"])
    }

    func testWarningSeverityErrorIsOrange() {
        let error = RobotErrorInfo(severity: .init(kind: "transient", level: "warning"), message: "Wheel lost floor contact")
        let notices = RobotNotice.collect(error: error, consumables: [], dockComponents: [], events: [], pendingUpdate: nil)
        XCTAssertEqual(notices.map(\.kind), [.warning])
    }

    // MARK: - New indicator

    private func notice(_ id: String, _ kind: RobotNotice.Kind) -> RobotNotice {
        RobotNotice(id: id, kind: kind, icon: "bell", title: id, detail: nil, date: nil, source: .consumable)
    }

    func testIndicatorTakesMostUrgentUnseenKind() {
        let notices = [notice("u", .update), notice("w", .warning), notice("e", .error)]
        XCTAssertEqual(NoticeSeenStore.newestKind(of: notices, seen: []), .error)
        XCTAssertEqual(NoticeSeenStore.newestKind(of: notices, seen: ["e"]), .warning)
        XCTAssertEqual(NoticeSeenStore.newestKind(of: notices, seen: ["e", "w"]), .update)
        XCTAssertNil(NoticeSeenStore.newestKind(of: notices, seen: ["e", "w", "u"]))
    }

    func testSeenStoreRemembersAndForgetsResolvedNotices() {
        let defaults = UserDefaults(suiteName: "RobotNoticeTests")!
        defaults.removePersistentDomain(forName: "RobotNoticeTests")
        let store = NoticeSeenStore(robotId: UUID(), defaults: defaults)

        store.markSeen([notice("a", .warning), notice("b", .error)])
        XCTAssertEqual(store.seenIds, ["a", "b"])

        // "a" was resolved; if it comes back later it must count as new.
        store.markSeen([notice("b", .error)])
        XCTAssertEqual(store.seenIds, ["b"])
        XCTAssertEqual(NoticeSeenStore.newestKind(of: [notice("a", .warning), notice("b", .error)], seen: store.seenIds), .warning)

        store.clear()
        XCTAssertEqual(store.seenIds, [])
    }

    func testIndicatorColors() {
        XCTAssertEqual(RobotNotice.Kind.error.color, .red)
        XCTAssertEqual(RobotNotice.Kind.warning.color, .orange)
        XCTAssertEqual(RobotNotice.Kind.update.color, .blue)
    }

    // MARK: - History

    private func historyStore() -> NoticeHistoryStore {
        let defaults = UserDefaults(suiteName: "NoticeHistoryTests")!
        defaults.removePersistentDomain(forName: "NoticeHistoryTests")
        return NoticeHistoryStore(robotId: UUID(), defaults: defaults)
    }

    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func statistics(area: Double, time: Double) throws -> [StatisticEntry] {
        // Shape of Valetudo's CurrentStatisticsCapability response.
        let json = #"[{"type":"time","value":\#(time)},{"type":"area","value":\#(area)}]"#
        return try JSONDecoder().decode([StatisticEntry].self, from: Data(json.utf8))
    }

    func testCleaningEntryTakesAreaTimeAndRooms() throws {
        let entry = NoticeHistoryEntry.cleaningComplete(statistics: try statistics(area: 254_000, time: 1_980), rooms: ["Küche", "Bad"], date: start)
        XCTAssertEqual(entry.kind, .cleaningComplete)
        XCTAssertEqual(entry.area, 254_000)
        XCTAssertEqual(entry.duration, 1_980)
        XCTAssertEqual(entry.rooms, ["Küche", "Bad"])
        XCTAssertEqual(entry.roundedSquareMeters, 25)
    }

    func testCleaningEntryWithoutStatisticsHasNoArea() {
        let entry = NoticeHistoryEntry.cleaningComplete(statistics: [], rooms: [], date: start)
        XCTAssertNil(entry.area)
        XCTAssertNil(entry.roundedSquareMeters)
        XCTAssertNil(entry.rooms)
        XCTAssertNil(entry.detail)
    }

    func testRecordsEntriesNewestFirst() {
        let store = historyStore()
        XCTAssertTrue(store.record(NoticeHistoryEntry(kind: .stuck, date: start)))
        XCTAssertTrue(store.record(NoticeHistoryEntry(kind: .error, date: start.addingTimeInterval(60), error: RobotErrorInfo(message: "LDS jammed"))))
        XCTAssertEqual(store.entries(now: start.addingTimeInterval(120)).map(\.kind), [.error, .stuck])
    }

    func testKeepsAtMostFiftyEntries() {
        let store = historyStore()
        for index in 0..<60 {
            let entry = NoticeHistoryEntry(kind: .dockComponent, date: start.addingTimeInterval(Double(index) * 7_200), subjectType: "detergent", value: "empty")
            XCTAssertTrue(store.record(entry))
        }
        let now = start.addingTimeInterval(60 * 7_200)
        let entries = store.entries(now: now)
        XCTAssertEqual(entries.count, 50)
        XCTAssertEqual(entries.first?.date, start.addingTimeInterval(59 * 7_200))
        XCTAssertEqual(entries.last?.date, start.addingTimeInterval(10 * 7_200))
    }

    func testDropsEntriesOlderThanFourteenDays() {
        let store = historyStore()
        store.record(NoticeHistoryEntry(kind: .stuck, date: start))
        store.record(NoticeHistoryEntry(kind: .stuck, date: start.addingTimeInterval(13 * 86_400)))
        XCTAssertEqual(store.entries(now: start.addingTimeInterval(13 * 86_400)).count, 2)
        XCTAssertEqual(store.entries(now: start.addingTimeInterval(14 * 86_400 + 1)).map(\.date), [start.addingTimeInterval(13 * 86_400)])
    }

    // The app and the background check both see the same job end; only the first one counts.
    func testSameJobIsRecordedOnce() throws {
        let store = historyStore()
        store.noteCleaning(at: start)
        let first = NoticeHistoryEntry.cleaningComplete(statistics: [], rooms: nil, date: start.addingTimeInterval(1_800))
        XCTAssertTrue(store.record(first))

        // Hours later the background check still compares against its stale "cleaning" status.
        let late = NoticeHistoryEntry.cleaningComplete(statistics: try statistics(area: 120_000, time: 900), rooms: nil, date: start.addingTimeInterval(4 * 3_600))
        XCTAssertFalse(store.record(late))

        let entries = store.entries(now: start.addingTimeInterval(4 * 3_600))
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.date, start.addingTimeInterval(1_800))
        // The second report fills in what the first one lacked.
        XCTAssertEqual(entries.first?.area, 120_000)
    }

    func testNextJobIsRecordedAgain() {
        let store = historyStore()
        store.noteCleaning(at: start)
        XCTAssertTrue(store.record(.cleaningComplete(statistics: [], rooms: nil, date: start.addingTimeInterval(30))))
        // Within a minute of the last mark, but a completion lies between, so the new job must be noted.
        store.noteCleaning(at: start.addingTimeInterval(50))
        XCTAssertTrue(store.record(.cleaningComplete(statistics: [], rooms: nil, date: start.addingTimeInterval(100))))
        XCTAssertEqual(store.entries(now: start.addingTimeInterval(100)).count, 2)
    }

    func testClearingDoesNotBringBackTheLastJob() {
        let store = historyStore()
        store.noteCleaning(at: start)
        XCTAssertTrue(store.record(.cleaningComplete(statistics: [], rooms: nil, date: start.addingTimeInterval(600))))
        store.clear()
        XCTAssertEqual(store.entries(now: start.addingTimeInterval(700)), [])
        XCTAssertFalse(store.record(.cleaningComplete(statistics: [], rooms: nil, date: start.addingTimeInterval(700))))
        XCTAssertEqual(store.entries(now: start.addingTimeInterval(700)), [])
    }

    func testRepeatedConsumableWarningWithinADayIsOneEntry() {
        let store = historyStore()
        let warning = { (offset: TimeInterval) in
            NoticeHistoryEntry(kind: .consumableLow, date: self.start.addingTimeInterval(offset), subjectType: "filter", subjectSubType: "main", percent: 12)
        }
        XCTAssertTrue(store.record(warning(0)))
        XCTAssertFalse(store.record(warning(3_600)))
        XCTAssertTrue(store.record(warning(86_400)))
        XCTAssertEqual(store.entries(now: start.addingTimeInterval(86_400)).count, 2)
    }

    func testDifferentErrorsAreSeparateEntries() {
        let store = historyStore()
        XCTAssertTrue(store.record(NoticeHistoryEntry(kind: .error, date: start, error: RobotErrorInfo(message: "LDS jammed"))))
        XCTAssertFalse(store.record(NoticeHistoryEntry(kind: .error, date: start.addingTimeInterval(60), error: RobotErrorInfo(message: "LDS jammed"))))
        XCTAssertTrue(store.record(NoticeHistoryEntry(kind: .error, date: start.addingTimeInterval(120), error: RobotErrorInfo(message: "Wheel stuck"))))
        XCTAssertEqual(store.entries(now: start.addingTimeInterval(120)).count, 2)
    }

    func testRemoveSingleEntry() {
        let store = historyStore()
        let keep = NoticeHistoryEntry(kind: .stuck, date: start)
        let drop = NoticeHistoryEntry(kind: .dockComponent, date: start.addingTimeInterval(60), subjectType: "dustbag", value: "full")
        store.record(keep)
        store.record(drop)
        store.remove(id: drop.id)
        XCTAssertEqual(store.entries(now: start.addingTimeInterval(120)).map(\.id), [keep.id])
    }

    func testRoomsAreUsedOnceAndExpire() {
        let store = historyStore()
        store.noteRoomsStarted(["Küche", "Flur"], at: start)
        XCTAssertEqual(store.takeRooms(now: start.addingTimeInterval(3_600)), ["Küche", "Flur"])
        XCTAssertNil(store.takeRooms(now: start.addingTimeInterval(3_700)))

        store.noteRoomsStarted(["Bad"], at: start)
        XCTAssertNil(store.takeRooms(now: start.addingTimeInterval(13 * 3_600)))
    }

    func testRoomNamesFollowTheSelectionOrder() {
        let segments = [Segment(id: "1", name: "Küche"), Segment(id: "2", name: nil), Segment(id: "3", name: "Bad")]
        XCTAssertEqual(segments.names(for: ["3", "1", "9"]), ["Bad", "Küche"])
        XCTAssertEqual(segments.names(for: ["2"]), ["Room 2"])
    }
}
