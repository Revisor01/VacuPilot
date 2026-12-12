import BackgroundTasks
import Foundation
import os

final class BackgroundMonitorService {
    static let shared = BackgroundMonitorService()
    static let taskIdentifier = "de.simonluthe.ValetudiOS.backgroundRefresh"

    private let logger = Logger(subsystem: "de.simonluthe.ValetudiOS", category: "BackgroundMonitor")

    private init() {}

    // MARK: - Public API

    func scheduleBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: BackgroundMonitorService.taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        do {
            try BGTaskScheduler.shared.submit(request)
            logger.info("Background refresh scheduled")
        } catch {
            logger.error("Failed to schedule background refresh: \(error.localizedDescription, privacy: .public)")
        }
    }

    func handleBackgroundRefresh(task: BGAppRefreshTask) {
        // 1. Sofort reschedulen — garantiert naechsten Zyklus auch wenn dieser Task abbricht
        scheduleBackgroundRefresh()

        let workTask = Task {
            await checkAllRobots()
        }

        // 3. Expiration Handler — iOS kann den Task jederzeit abbrechen
        task.expirationHandler = {
            workTask.cancel()
            task.setTaskCompleted(success: false)
        }

        Task {
            _ = await workTask.result
            task.setTaskCompleted(success: true)
        }
    }

    // MARK: - Private: Robot Checks

    private func checkAllRobots() async {
        let configs = loadRobotConfigs()
        for config in configs {
            guard !Task.isCancelled else { break }
            await checkRobot(config: config)
        }
    }

    private func checkRobot(config: RobotConfig) async {
        let api = ValetudoAPI(config: config)
        do {
            let attributes = try await api.getAttributes()
            let previous = loadPersistedStatus(for: config.id)
            var newStatus = PersistedRobotStatus(attributes: attributes)
            let step = CleaningRun.advance(previous?.activeRun, value: newStatus.statusValue, flag: newStatus.statusFlag)
            newStatus.run = step.run
            let store = NoticeHistoryStore(robotId: config.id)
            if newStatus.statusValue == "cleaning" {
                store.noteCleaning()
            }
            if let finished = step.finished {
                await finishCleaning(api: api, store: store, robotName: config.name, segment: finished.segment)
            }
            checkStateChanges(robotId: config.id, robotName: config.name, store: store, previous: previous, current: newStatus)
            saveStatus(newStatus, for: config.id)
        } catch {
            logger.warning("Background check failed for \(config.name, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Same rule as in the app: announced only if the app has not reported this job already.
    private func finishCleaning(api: ValetudoAPI, store: NoticeHistoryStore, robotName: String, segment: Bool) async {
        let rooms = store.takeRooms()
        let statistics = (try? await api.getCurrentStatistics()) ?? []
        let entry = NoticeHistoryEntry.cleaningComplete(statistics: statistics, rooms: segment ? rooms : nil)
        guard store.record(entry) else { return }
        let area = entry.roundedSquareMeters
        await MainActor.run {
            NotificationService.shared.notifyCleaningComplete(robotName: robotName, area: area)
        }
    }

    private func checkStateChanges(robotId: UUID, robotName: String, store: NoticeHistoryStore, previous: PersistedRobotStatus?, current: PersistedRobotStatus) {
        guard let prevStatus = previous?.statusValue else { return }
        let currentStatus = current.statusValue ?? ""

        if current.statusFlag == "stuck" && previous?.statusFlag != "stuck" {
            store.record(NoticeHistoryEntry(kind: .stuck))
            Task { @MainActor in
                NotificationService.shared.notifyRobotStuck(robotName: robotName)
            }
        }

        if currentStatus == "error" && prevStatus != "error" {
            let error = current.error
            store.record(NoticeHistoryEntry(kind: .error, error: error))
            Task { @MainActor in
                NotificationService.shared.notifyRobotError(robotId: robotId, robotName: robotName, error: error)
            }
        }
    }

    // MARK: - Persistence

    private struct PersistedRobotStatus: Codable {
        let statusValue: String?
        let statusFlag: String?
        let error: RobotErrorInfo?
        let timestamp: Date
        var run: CleaningRun?

        /// Status saved by an earlier version has no run; a robot that was cleaning then is in one.
        var activeRun: CleaningRun? {
            run ?? (statusValue == "cleaning" ? CleaningRun(segment: statusFlag == "segment") : nil)
        }

        init(attributes: [RobotAttribute]) {
            let statusAttr = attributes.first { $0.__class == "StatusStateAttribute" }
            statusValue = statusAttr?.value
            statusFlag = statusAttr?.flag
            error = statusAttr?.error
            timestamp = Date()
        }
    }

    private func userDefaultsKey(for robotId: UUID) -> String {
        "bg_last_status_\(robotId.uuidString)"
    }

    private func loadRobotConfigs() -> [RobotConfig] {
        RobotConfigStore.robotsForBackgroundCheck()
    }

    private func loadPersistedStatus(for robotId: UUID) -> PersistedRobotStatus? {
        guard let data = UserDefaults.standard.data(forKey: userDefaultsKey(for: robotId)),
              let decoded = try? JSONDecoder().decode(PersistedRobotStatus.self, from: data)
        else { return nil }
        return decoded
    }

    private func saveStatus(_ status: PersistedRobotStatus, for robotId: UUID) {
        if let data = try? JSONEncoder().encode(status) {
            UserDefaults.standard.set(data, forKey: userDefaultsKey(for: robotId))
        }
    }
}
