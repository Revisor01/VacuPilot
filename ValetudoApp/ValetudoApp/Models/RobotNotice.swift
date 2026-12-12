import Foundation

/// One entry in a robot's notice bell: error, warning or available update.
struct RobotNotice: Identifiable, Equatable {
    /// Ordered by urgency; the bell's dot takes the colour of the most urgent unseen notice.
    enum Kind: Int, Comparable {
        case update, warning, error

        static func < (lhs: Kind, rhs: Kind) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    enum Source: Equatable {
        case robotError(RobotErrorInfo)
        case consumable
        case dockComponent
        case event(id: String, canDismiss: Bool)
        case update(version: String)
    }

    let id: String
    let kind: Kind
    let icon: String
    let title: String
    let detail: String?
    let date: Date?
    let source: Source

    static func collect(
        error: RobotErrorInfo?,
        consumables: [Consumable],
        dockComponents: [DockComponent],
        events: [ValetudoEvent],
        pendingUpdate: String?,
        consumableThreshold: Double = 20
    ) -> [RobotNotice] {
        var notices: [RobotNotice] = []

        if let error {
            let explanation = error.explanation
            notices.append(RobotNotice(
                // The robot's own message, not the translated text, so a language change does not make it new again.
                id: "error_\(error.message ?? error.subsystem ?? "unknown")",
                kind: error.severityLevel == .warning || error.severityLevel == .info ? .warning : .error,
                icon: "exclamationmark.triangle.fill",
                title: explanation.title,
                detail: explanation.help,
                date: nil,
                source: .robotError(error)
            ))
        }

        for event in events where !event.processed {
            let explanation = event.errorExplanation
            notices.append(RobotNotice(
                id: "event_\(event.id)",
                kind: event.__class == "ErrorStateValetudoEvent" ? .error : .warning,
                icon: event.iconName,
                title: explanation?.title ?? event.displayName,
                detail: explanation?.help ?? event.message,
                date: event.date,
                source: .event(id: event.id, canDismiss: true)
            ))
        }

        for consumable in consumables where consumable.remainingPercent < consumableThreshold {
            let percent = Int(consumable.remainingPercent.rounded())
            notices.append(RobotNotice(
                id: "consumable_\(consumable.id)",
                kind: .warning,
                icon: "wrench.and.screwdriver.fill",
                title: consumable.displayName,
                detail: String(format: String(localized: "notices.consumable.remaining"), percent),
                date: nil,
                source: .consumable
            ))
        }

        for component in dockComponents where component.needsAttention {
            notices.append(RobotNotice(
                id: "dock_\(component.type)_\(component.value)",
                kind: .warning,
                icon: component.icon,
                title: component.displayName,
                detail: component.valueDisplay,
                date: nil,
                source: .dockComponent
            ))
        }

        if let pendingUpdate {
            notices.append(RobotNotice(
                id: "update_\(pendingUpdate)",
                kind: .update,
                icon: "arrow.down.circle.fill",
                title: String(localized: "notices.update.title"),
                detail: pendingUpdate,
                date: nil,
                source: .update(version: pendingUpdate)
            ))
        }

        return notices.sorted { $0.kind > $1.kind }
    }
}

/// Remembers per robot which notices were already looked at, so only new ones light up the bell.
struct NoticeSeenStore {
    let robotId: UUID
    var defaults: UserDefaults = .standard

    private var key: String { "seen_notices_\(robotId.uuidString)" }

    var seenIds: Set<String> {
        Set(defaults.stringArray(forKey: key) ?? [])
    }

    /// Replaces the seen set with what is showing now; a problem that goes away and returns counts as new again.
    func markSeen(_ notices: [RobotNotice]) {
        defaults.set(notices.map(\.id), forKey: key)
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }

    /// Most urgent kind among notices not seen yet; nil if nothing is new.
    static func newestKind(of notices: [RobotNotice], seen: Set<String>) -> RobotNotice.Kind? {
        notices.filter { !seen.contains($0.id) }.map(\.kind).max()
    }
}

/// One entry in the bell's history: something the app announced, kept after the cause is gone.
struct NoticeHistoryEntry: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        case cleaningComplete, stuck, error, dockComponent, consumableLow
    }

    var id = UUID()
    let kind: Kind
    var date = Date()
    /// Cleaned area in cm², as Valetudo reports it.
    var area: Double?
    /// Cleaning time in seconds.
    var duration: Double?
    var rooms: [String]?
    var error: RobotErrorInfo?
    /// Dock component or consumable type; names are resolved on display so a language change applies.
    var subjectType: String?
    var subjectSubType: String?
    var value: String?
    var percent: Int?

    /// Completed cleaning with what Valetudo's current statistics say about it.
    static func cleaningComplete(statistics: [StatisticEntry], rooms: [String]?, date: Date = Date()) -> NoticeHistoryEntry {
        let area = statistics.first { $0.statType == .area }?.value
        let duration = statistics.first { $0.statType == .time }?.value
        return NoticeHistoryEntry(
            kind: .cleaningComplete,
            date: date,
            area: area.flatMap { $0 > 0 ? $0 : nil },
            duration: duration.flatMap { $0 > 0 ? $0 : nil },
            rooms: rooms.flatMap { $0.isEmpty ? nil : $0 }
        )
    }

    /// Area in whole square metres, as the notification shows it.
    var roundedSquareMeters: Int? {
        guard let area else { return nil }
        let squareMeters = Int((area / 10_000).rounded())
        return squareMeters > 0 ? squareMeters : nil
    }

    /// Same key = same announcement, so foreground and background do not both add it.
    var dedupeKey: String {
        switch kind {
        case .cleaningComplete: return "cleaning"
        case .stuck: return "stuck"
        case .error: return "error_\(error?.dedupeKey ?? "placeholder")"
        case .dockComponent: return "dock_\(subjectType ?? "")_\(value ?? "")"
        case .consumableLow: return "consumable_\(subjectType ?? "")_\(subjectSubType ?? "")"
        }
    }

    /// How long a repeat of the same announcement counts as the same one.
    var repeatWindow: TimeInterval {
        switch kind {
        case .cleaningComplete: return 0
        case .stuck, .error: return 30 * 60
        case .dockComponent: return 60 * 60
        // The app checks consumables hourly while a part stays low.
        case .consumableLow: return 24 * 60 * 60
        }
    }

    var icon: String {
        switch kind {
        case .cleaningComplete: return "checkmark.circle"
        case .stuck: return "exclamationmark.octagon"
        case .error: return "exclamationmark.triangle"
        case .dockComponent: return DockComponent(type: subjectType ?? "", value: value ?? "").icon
        case .consumableLow: return "wrench.and.screwdriver"
        }
    }

    var title: String {
        switch kind {
        case .cleaningComplete:
            return String(localized: "notification.cleaning_complete.title")
        case .stuck:
            return String(localized: "notification.stuck.title")
        case .error:
            return (error ?? RobotErrorInfo()).explanation.title
        case .dockComponent:
            return DockComponent(type: subjectType ?? "", value: value ?? "").displayName
        case .consumableLow:
            return Consumable.displayName(type: subjectType ?? "", subType: subjectSubType)
        }
    }

    var detail: String? {
        switch kind {
        case .cleaningComplete:
            var parts: [String] = []
            if let area {
                parts.append((area / 10_000).formatted(.number.precision(.fractionLength(0...1))) + " m²")
            }
            if let duration {
                parts.append(Duration.seconds(Int64(duration)).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
            }
            if let rooms {
                parts.append(rooms.formatted(.list(type: .and)))
            }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        case .stuck:
            return nil
        case .error:
            return error?.explanation.help
        case .dockComponent:
            return DockComponent(type: subjectType ?? "", value: value ?? "").valueDisplay
        case .consumableLow:
            return percent.map { String(format: String(localized: "notices.consumable.remaining"), $0) }
        }
    }

    fileprivate mutating func fillMissing(from other: NoticeHistoryEntry) {
        area = area ?? other.area
        duration = duration ?? other.duration
        rooms = rooms ?? other.rooms
    }
}

/// Keeps the bell's history per robot on the device, limited in count and age.
struct NoticeHistoryStore {
    static let maxEntries = 50
    static let maxAge: TimeInterval = 14 * 24 * 60 * 60
    /// Rooms the app started are only trusted for a job that ends within this time.
    static let roomsMaxAge: TimeInterval = 12 * 60 * 60

    let robotId: UUID
    var defaults: UserDefaults = .standard

    private var entriesKey: String { "notice_history_\(robotId.uuidString)" }
    private var lastCompletionKey: String { "notice_history_last_completion_\(robotId.uuidString)" }
    private var cleaningSeenKey: String { "notice_history_cleaning_seen_\(robotId.uuidString)" }
    private var roomsKey: String { "notice_history_rooms_\(robotId.uuidString)" }

    private struct StartedRooms: Codable {
        let names: [String]
        let date: Date
    }

    /// Entries within the limits, newest first.
    func entries(now: Date = Date()) -> [NoticeHistoryEntry] {
        Self.pruned(load(), now: now)
    }

    /// Adds an entry unless it repeats one already kept; returns true only for a new announcement.
    @discardableResult
    func record(_ entry: NoticeHistoryEntry) -> Bool {
        var list = load()
        if entry.kind == .cleaningComplete {
            if let last = defaults.object(forKey: lastCompletionKey) as? Date, !cleaningSeen(after: last) {
                // Same job reported a second time, e.g. by the background check after the app; keep any extra details.
                if let index = list.firstIndex(where: { $0.kind == .cleaningComplete && abs($0.date.timeIntervalSince(last)) < 1 }) {
                    list[index].fillMissing(from: entry)
                    save(Self.pruned(list, now: entry.date))
                }
                return false
            }
            defaults.set(entry.date, forKey: lastCompletionKey)
        } else if list.contains(where: {
            $0.dedupeKey == entry.dedupeKey && abs($0.date.timeIntervalSince(entry.date)) < entry.repeatWindow
        }) {
            return false
        }
        list.append(entry)
        save(Self.pruned(list, now: entry.date))
        return true
    }

    /// Notes that the robot was seen cleaning, so the next completion counts as a new job.
    func noteCleaning(at date: Date = Date()) {
        let seen = defaults.object(forKey: cleaningSeenKey) as? Date
        let last = defaults.object(forKey: lastCompletionKey) as? Date
        // Written at most once a minute while cleaning; status updates arrive every few seconds.
        if let seen, date.timeIntervalSince(seen) < 60, last.map({ seen > $0 }) ?? true { return }
        defaults.set(date, forKey: cleaningSeenKey)
    }

    /// Remembers the rooms the app just asked the robot to clean.
    func noteRoomsStarted(_ names: [String], at date: Date = Date()) {
        guard !names.isEmpty, let data = try? JSONEncoder().encode(StartedRooms(names: names, date: date)) else { return }
        defaults.set(data, forKey: roomsKey)
    }

    /// Rooms started by the app for the job that just ended; consumed so a later job cannot inherit them.
    func takeRooms(now: Date = Date()) -> [String]? {
        defer { defaults.removeObject(forKey: roomsKey) }
        guard let data = defaults.data(forKey: roomsKey),
              let started = try? JSONDecoder().decode(StartedRooms.self, from: data),
              now.timeIntervalSince(started.date) < Self.roomsMaxAge
        else { return nil }
        return started.names
    }

    func remove(id: UUID) {
        save(load().filter { $0.id != id })
    }

    /// Empties the history but keeps what it knows about the last job, so it is not reported again.
    func clear() {
        defaults.removeObject(forKey: entriesKey)
    }

    /// Removes everything kept for a robot that is deleted.
    func forget() {
        for key in [entriesKey, lastCompletionKey, cleaningSeenKey, roomsKey] {
            defaults.removeObject(forKey: key)
        }
    }

    private func cleaningSeen(after date: Date) -> Bool {
        guard let seen = defaults.object(forKey: cleaningSeenKey) as? Date else { return false }
        return seen > date
    }

    private func load() -> [NoticeHistoryEntry] {
        guard let data = defaults.data(forKey: entriesKey),
              let list = try? JSONDecoder().decode([NoticeHistoryEntry].self, from: data)
        else { return [] }
        return list
    }

    private func save(_ list: [NoticeHistoryEntry]) {
        if let data = try? JSONEncoder().encode(list) {
            defaults.set(data, forKey: entriesKey)
        }
    }

    private static func pruned(_ list: [NoticeHistoryEntry], now: Date) -> [NoticeHistoryEntry] {
        Array(list
            .filter { now.timeIntervalSince($0.date) < maxAge }
            .sorted { $0.date > $1.date }
            .prefix(maxEntries))
    }
}

extension Array where Element == Segment {
    /// Names of the selected rooms in the order they were chosen; unknown ids are left out.
    func names(for ids: [String]) -> [String] {
        ids.compactMap { id in first { $0.id == id }?.displayName }
    }
}
