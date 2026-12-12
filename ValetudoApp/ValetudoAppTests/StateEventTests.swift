import XCTest
@testable import ValetudoApp

final class StateEventTests: XCTestCase {

    private func status(_ value: String, flag: String? = nil, isOnline: Bool = true) -> RobotStatus {
        RobotStatus(isOnline: isOnline, attributes: [
            RobotAttribute(__class: "StatusStateAttribute", type: nil, subType: nil, value: value, level: nil, flag: flag)
        ])
    }

    func testCleaningToDockedReportsCompletion() {
        let tracker = RobotStateTracker()
        let id = UUID()
        XCTAssertEqual(tracker.apply(status("cleaning"), for: id), [])
        XCTAssertEqual(tracker.apply(status("docked"), for: id), [.cleaningComplete(segment: false)])
    }

    // Roborock ends a job with cleaning, returning, docked (Valetudo STATUS_MAP 5, 6, 8).
    func testCompletionAfterDrivingHome() {
        let tracker = RobotStateTracker()
        let id = UUID()
        let events = [status("cleaning", flag: "segment"), status("returning", flag: "none"), status("docked", flag: "none")]
            .flatMap { tracker.apply($0, for: id) }
        XCTAssertEqual(events, [.cleaningComplete(segment: true)])
    }

    func testRechargeInTheMiddleIsNotACompletion() {
        let tracker = RobotStateTracker()
        let id = UUID()
        let midJob = [status("cleaning", flag: "segment"), status("returning", flag: "resumable"), status("docked", flag: "resumable")]
            .flatMap { tracker.apply($0, for: id) }
        XCTAssertEqual(midJob, [])
        let rest = [status("cleaning", flag: "segment"), status("returning"), status("docked")]
            .flatMap { tracker.apply($0, for: id) }
        XCTAssertEqual(rest, [.cleaningComplete(segment: true)])
    }

    func testDrivingHomeWithoutCleaningIsNotACompletion() {
        let tracker = RobotStateTracker()
        let id = UUID()
        let events = ["idle", "returning", "docked"].flatMap { tracker.apply(status($0), for: id) }
        XCTAssertEqual(events, [])
    }

    func testMixedJobIsNotARoomCleaning() {
        XCTAssertEqual(CleaningRun.advance(CleaningRun(segment: true), value: "cleaning", flag: "none").run, CleaningRun(segment: false))
        XCTAssertEqual(CleaningRun.advance(CleaningRun(segment: false), value: "cleaning", flag: "segment").run, CleaningRun(segment: false))
        XCTAssertEqual(CleaningRun.advance(nil, value: "cleaning", flag: "segment").run, CleaningRun(segment: true))
    }

    func testGoingOfflineKeepsTheJob() {
        let tracker = RobotStateTracker()
        let id = UUID()
        XCTAssertEqual(tracker.apply(status("cleaning"), for: id), [])
        XCTAssertEqual(tracker.apply(RobotStatus(isOnline: false), for: id), [])
        XCTAssertEqual(tracker.apply(status("docked"), for: id), [.cleaningComplete(segment: false)])
    }

    func testDockedToDockedReportsNothing() {
        XCTAssertEqual(status("docked").stateEvents(since: status("docked")), [])
    }

    func testWithoutPreviousStatusNothingIsReported() {
        XCTAssertEqual(status("error").stateEvents(since: nil), [])
        XCTAssertEqual(status("docked").stateEvents(since: RobotStatus(isOnline: false)), [])
    }

    func testStuckAndErrorOnlyOnEntry() {
        XCTAssertEqual(status("error", flag: "stuck").stateEvents(since: status("cleaning")), [.stuck, .error(nil)])
        XCTAssertEqual(status("error", flag: "stuck").stateEvents(since: status("error", flag: "stuck")), [])
    }

    func testRepeatedUpdatesReportCompletionOnce() {
        let tracker = RobotStateTracker()
        let id = UUID()
        let events = ["cleaning", "docked", "docked", "docked"].flatMap { tracker.apply(status($0), for: id) }
        XCTAssertEqual(events, [.cleaningComplete(segment: false)])
    }

    func testTrackerKeepsRobotsApart() {
        let tracker = RobotStateTracker()
        let a = UUID(), b = UUID()
        XCTAssertEqual(tracker.apply(status("cleaning"), for: a), [])
        XCTAssertEqual(tracker.apply(status("docked"), for: b), [])
        XCTAssertEqual(tracker.apply(status("docked"), for: a), [.cleaningComplete(segment: false)])
    }
}
