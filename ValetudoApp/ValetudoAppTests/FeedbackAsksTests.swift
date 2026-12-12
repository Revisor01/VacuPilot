import XCTest
@testable import ValetudoApp

final class FeedbackAsksTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "FeedbackAsksTests"

    override func setUp() {
        super.setUp()
        UserDefaults().removePersistentDomain(forName: suite)
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func opened(_ times: Int, into asks: inout FeedbackAsks) {
        for _ in 0..<times { asks.opened() }
    }

    func testNoAskBeforeTheFifthOpening() {
        var asks = FeedbackAsks()
        XCTAssertNil(asks.due)
        opened(4, into: &asks)
        XCTAssertNil(asks.due)
        asks.opened()
        XCTAssertEqual(asks.due, .support)
    }

    /// Tip and rating take turns, and only every fifth opening asks.
    func testEveryFifthOpeningAsksByTurns() {
        var asks = FeedbackAsks()
        var seen: [Int: FeedbackAsks.Ask] = [:]
        for _ in 0..<20 {
            asks.opened()
            if let ask = asks.due {
                seen[asks.opens] = ask
                asks.asked(ask)
            }
        }
        XCTAssertEqual(seen, [5: .support, 10: .review, 15: .support, 20: .review])
    }

    /// One opening asks only once, even when checked again.
    func testOneOpeningAsksOnlyOnce() {
        var asks = FeedbackAsks()
        opened(5, into: &asks)
        asks.asked(.support)
        XCTAssertNil(asks.due)
        asks.opened()
        XCTAssertNil(asks.due)
    }

    /// "Not Now" ends nothing; after a tip only the rating is asked.
    func testAfterATipOnlyTheReviewIsAsked() {
        var asks = FeedbackAsks()
        opened(5, into: &asks)
        asks.asked(.support)
        opened(5, into: &asks)
        XCTAssertEqual(asks.due, .review)
        asks.asked(.review)
        opened(5, into: &asks)
        XCTAssertEqual(asks.due, .support)
        asks.supported()
        XCTAssertEqual(asks.due, .review)
        asks.asked(.review)
        opened(5, into: &asks)
        XCTAssertEqual(asks.due, .review)
    }

    func testSurvivesBeingStored() {
        var asks = FeedbackAsks()
        opened(7, into: &asks)
        asks.asked(.support)
        asks.save(to: defaults)
        XCTAssertEqual(FeedbackAsks.load(from: defaults), asks)
    }

    /// A purchase or "Already Did" from an earlier version keeps the tip request away.
    func testEarlierSupportStillCounts() {
        defaults.set(true, forKey: "hasSupported")
        var asks = FeedbackAsks.load(from: defaults)
        XCTAssertTrue(asks.supportDone)
        XCTAssertEqual(asks.opens, 0)
        opened(5, into: &asks)
        XCTAssertEqual(asks.due, .review)
    }

    func testWithoutEarlierSupportTheTipComesFirst() {
        defaults.set(false, forKey: "hasSupported")
        var asks = FeedbackAsks.load(from: defaults)
        XCTAssertFalse(asks.supportDone)
        opened(5, into: &asks)
        XCTAssertEqual(asks.due, .support)
    }
}
