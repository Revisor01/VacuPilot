import Foundation

/// Every fifth opening asks, by turns, for a tip until one was given and for a rating.
struct FeedbackAsks: Codable, Equatable, Sendable {
    enum Ask: String, Codable, Equatable, Sendable { case review, support }

    static let every = 5
    static let storageKey = "feedbackAsks"
    /// Set by earlier versions after a purchase or "Already Did"; those people are not asked for a tip again.
    static let legacySupportedKey = "hasSupported"

    private(set) var opens = 0
    private(set) var supportDone = false
    private var lastAsk: Ask?
    /// The opening that asked last, so one opening asks only once.
    private var askedAt: Int?

    init() {}

    mutating func opened() {
        opens += 1
    }

    var due: Ask? {
        guard opens > 0, opens % Self.every == 0, askedAt != opens else { return nil }
        if supportDone { return .review }
        return lastAsk == .support ? .review : .support
    }

    mutating func asked(_ ask: Ask) {
        lastAsk = ask
        askedAt = opens
    }

    mutating func supported() {
        supportDone = true
    }

    static func load(from defaults: UserDefaults) -> FeedbackAsks {
        var asks = defaults.data(forKey: storageKey)
            .flatMap { try? JSONDecoder().decode(FeedbackAsks.self, from: $0) } ?? FeedbackAsks()
        if defaults.bool(forKey: legacySupportedKey) { asks.supported() }
        return asks
    }

    func save(to defaults: UserDefaults) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.storageKey)
    }
}
