import Foundation
import SwiftUI
import os
import Observation

@MainActor
@Observable
final class RobotDetailViewModel {
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.valetudio", category: "RobotDetailViewModel")

    // MARK: - Identity
    let robot: RobotConfig
    let robotManager: RobotManager

    // MARK: - Data state
    var segments: [Segment] = []
    var consumables: [Consumable] = []
    var selectedSegments: [String] = [] {
        didSet { robotManager.roomSelections[robot.id] = selectedSegments }
    }
    var selectedIterations: Int = 1 {
        didSet { robotManager.iterationSelections[robot.id] = selectedIterations }
    }
    var isLoading = false

    var fanSpeedPresets: [String] = []
    var waterUsagePresets: [String] = []
    var operationModePresets: [String] = []

    var hasManualControl = DebugConfig.showAllCapabilities
    var hasAutoEmptyTrigger = DebugConfig.showAllCapabilities
    var hasMopDockClean = DebugConfig.showAllCapabilities
    var hasMopDockDry = DebugConfig.showAllCapabilities
    var hasEvents = DebugConfig.showAllCapabilities
    var hasCleanRoute = DebugConfig.showAllCapabilities
    var hasObstacleImages = DebugConfig.showAllCapabilities

    // ErrorRouter — injected from View
    var errorRouter: ErrorRouter?

    // UpdateService is the single source of truth
    private(set) var updateService: UpdateService?

    var updateInProgress: Bool {
        guard let svc = updateService else { return false }
        switch svc.phase {
        // Without .checking, otherwise the banner shows the large in-progress panel during a mere check.
        case .downloading, .applying, .rebooting:
            return true
        default:
            return false
        }
    }

    var lastCleaningStats: [StatisticEntry] = []
    var totalStats: [StatisticEntry] = []

    var events: [ValetudoEvent] = []

    var cleanRoutePresets: [String] = []
    var currentCleanRoute: String = ""

    // Obstacles (from map entities)
    var obstacles: [(id: String, label: String?)] = []

    var robotProperties: RobotProperties?

    var valetudoVersion: ValetudoVersion?
    var systemHostInfo: SystemHostInfo?

    // Live stats polling
    @ObservationIgnored private var statsPollingTask: Task<Void, Never>?

    // MARK: - Computed properties

    var status: RobotStatus? {
        robotManager.robotStates[robot.id]
    }

    var isCleaning: Bool {
        status?.statusValue?.lowercased() == "cleaning"
    }

    /// Fehler, den der Roboter gerade meldet; nil, solange er keinen Fehlerstatus hat.
    var currentError: RobotErrorInfo? {
        guard status?.isOnline == true, status?.statusValue?.lowercased() == "error" else { return nil }
        return robotManager.robotErrors[robot.id] ?? status?.robotError ?? RobotErrorInfo()
    }

    var isPaused: Bool {
        status?.statusValue?.lowercased() == "paused"
    }

    var isRunning: Bool {
        let s = status?.statusValue?.lowercased() ?? ""
        return s == "cleaning" || s == "returning" || s == "moving"
    }

    var api: ValetudoAPI? {
        robotManager.getAPI(for: robot.id)
    }

    var currentFanSpeed: String? {
        status?.attributes.first(where: {
            $0.__class == "PresetSelectionStateAttribute" && $0.type == "fan_speed"
        })?.value
    }

    var currentWaterUsage: String? {
        status?.attributes.first(where: {
            $0.__class == "PresetSelectionStateAttribute" && $0.type == "water_grade"
        })?.value
    }

    var currentOperationMode: String? {
        status?.attributes.first(where: {
            $0.__class == "PresetSelectionStateAttribute" && $0.type == "operation_mode"
        })?.value
    }

    /// Address in use, only for robots with an address away from home.
    var endpoint: EndpointSelector.Endpoint? {
        robotManager.robotEndpoints[robot.id]
    }

    var isConnectionEncrypted: Bool {
        robot.isEncrypted(via: endpoint)
    }

    // MARK: - Notices

    @ObservationIgnored private lazy var noticeSeenStore = NoticeSeenStore(robotId: robot.id)
    private(set) var seenNoticeIds: Set<String> = []

    /// Update the robot offers and the user has not skipped, or one already downloaded.
    var pendingUpdateVersion: String? {
        guard let service = updateService else { return nil }
        if service.showsUpdateAvailableBanner || service.phase == .readyToApply {
            return service.pendingVersion
        }
        return nil
    }

    var notices: [RobotNotice] {
        let online = status?.isOnline == true
        return RobotNotice.collect(
            error: currentError,
            consumables: online ? consumables : [],
            dockComponents: online ? (status?.dockComponents ?? []) : [],
            events: online && hasEvents ? events : [],
            pendingUpdate: pendingUpdateVersion
        )
    }

    /// What the app announced for this robot; never lights up the bell.
    var noticeHistory: [NoticeHistoryEntry] {
        robotManager.noticeHistory[robot.id] ?? []
    }

    func deleteHistoryEntry(_ entry: NoticeHistoryEntry) {
        robotManager.deleteHistoryEntry(entry.id, for: robot.id)
    }

    func clearHistory() {
        robotManager.clearHistory(for: robot.id)
    }

    var newNoticeKind: RobotNotice.Kind? {
        NoticeSeenStore.newestKind(of: notices, seen: seenNoticeIds)
    }

    func markNoticesSeen() {
        let current = notices
        noticeSeenStore.markSeen(current)
        seenNoticeIds = Set(current.map(\.id))
    }

    var hasConsumableWarning: Bool {
        consumables.contains { $0.remainingPercent < 20 }
    }

    // MARK: - Init

    init(robot: RobotConfig, robotManager: RobotManager) {
        self.robot = robot
        self.robotManager = robotManager
        self.selectedSegments = robotManager.selectedRooms(for: robot.id)
        self.selectedIterations = robotManager.selectedIterationCount(for: robot.id)
        self.seenNoticeIds = NoticeSeenStore(robotId: robot.id).seenIds
    }

    // MARK: - Data Loading

    func loadData() async {
        guard api != nil else { return }
        async let segmentsTask: () = loadSegments()
        async let consumablesTask: () = loadConsumables()
        async let capabilitiesTask: () = loadCapabilities()
        async let fanSpeedTask: () = loadFanSpeedPresets()
        async let updateTask: () = checkForUpdate()
        async let statsTask: () = loadLastCleaningStats()
        async let eventsTask: () = loadEvents()
        async let cleanRouteTask: () = loadCleanRoute()
        async let obstaclesTask: () = loadObstacles()
        async let propertiesTask: () = loadRobotProperties()
        async let deviceInfoTask: () = loadDeviceInfo()
        _ = await (segmentsTask, consumablesTask, capabilitiesTask, fanSpeedTask, updateTask, statsTask, eventsTask, cleanRouteTask, obstaclesTask, propertiesTask, deviceInfoTask)
    }

    func refreshData() async {
        await robotManager.refreshRobot(robot.id)
        await loadData()
    }

    private func loadSegments() async {
        guard let api = api else { return }
        do {
            segments = try await api.getSegments()
        } catch {
            logger.error("Failed to load segments: \(error, privacy: .public)")
        }
    }

    private func loadConsumables() async {
        guard let api = api else { return }
        do {
            consumables = try await api.getConsumables()
        } catch {
            logger.error("Failed to load consumables: \(error, privacy: .public)")
        }
    }

    private func loadCapabilities() async {
        guard let api = api else { return }

        if let cached = robotManager.cachedCapabilities(for: robot.id) {
            applyCapabilities(cached)
            return
        }

        do {
            let capabilities = try await api.getCapabilities()
            robotManager.cacheCapabilities(capabilities, for: robot.id)
            applyCapabilities(capabilities)
        } catch {
            logger.error("Failed to load capabilities: \(error, privacy: .public)")
        }
    }

    private func applyCapabilities(_ capabilities: [String]) {
        hasManualControl = DebugConfig.showAllCapabilities || capabilities.contains("HighResolutionManualControlCapability")
        hasAutoEmptyTrigger = DebugConfig.showAllCapabilities || capabilities.contains("AutoEmptyDockManualTriggerCapability")
        hasMopDockClean = DebugConfig.showAllCapabilities || capabilities.contains("MopDockCleanManualTriggerCapability")
        hasMopDockDry = DebugConfig.showAllCapabilities || capabilities.contains("MopDockDryManualTriggerCapability")
        hasEvents = true // Events are always available (no capability gate in Valetudo)
        hasCleanRoute = DebugConfig.showAllCapabilities || capabilities.contains("CleanRouteControlCapability")
        hasObstacleImages = DebugConfig.showAllCapabilities || capabilities.contains("ObstacleImagesCapability")
    }

    private func loadFanSpeedPresets() async {
        guard let api = api else { return }
        do {
            fanSpeedPresets = try await api.getFanSpeedPresets()
        } catch {
            logger.debug("Fan speed not supported: \(error, privacy: .public)")
            if DebugConfig.showAllCapabilities && fanSpeedPresets.isEmpty {
                fanSpeedPresets = ["low", "medium", "high", "max"]
            }
        }

        do {
            waterUsagePresets = try await api.getWaterUsagePresets().filter { $0.lowercased() != "off" }
        } catch {
            logger.debug("Water usage not supported: \(error, privacy: .public)")
            if DebugConfig.showAllCapabilities && waterUsagePresets.isEmpty {
                waterUsagePresets = ["low", "medium", "high"]
            }
        }

        do {
            operationModePresets = try await api.getOperationModePresets()
        } catch {
            logger.debug("Operation mode not supported: \(error, privacy: .public)")
            if DebugConfig.showAllCapabilities && operationModePresets.isEmpty {
                operationModePresets = ["vacuum", "mop", "vacuum_and_mop"]
            }
        }
    }

    func loadLastCleaningStats() async {
        guard let api = api else { return }
        do {
            let stats = try await api.getCurrentStatistics()
            lastCleaningStats = stats
        } catch {
            // Silently fail - not all robots support this
        }
        do {
            let stats = try await api.getTotalStatistics()
            totalStats = stats
        } catch {
            // Silently fail - not all robots support this
        }
    }

    private func loadEvents() async {
        guard let api = api else { return }
        do {
            events = try await api.getEvents()
        } catch {
            logger.error("Failed to load events: \(error, privacy: .public)")
            if !DebugConfig.showAllCapabilities { hasEvents = false }
        }
    }

    private func loadCleanRoute() async {
        guard let api = api else { return }
        do {
            let state = try await api.getCleanRoute()
            currentCleanRoute = state.route
            cleanRoutePresets = try await api.getCleanRoutePresets()
        } catch {
            logger.debug("Clean route not supported: \(error, privacy: .public)")
            if !DebugConfig.showAllCapabilities { hasCleanRoute = false }
        }
    }

    private func loadObstacles() async {
        guard let api = api else { return }
        do {
            let mapData = try await api.getMap()
            obstacles = mapData.obstacles
        } catch {
            logger.debug("Failed to load obstacles from map: \(error, privacy: .public)")
        }
    }

    private func loadRobotProperties() async {
        guard let api = api else { return }
        do {
            robotProperties = try await api.getRobotProperties()
        } catch {
            logger.debug("Robot properties not available: \(error, privacy: .public)")
            // Non-fatal: section wird ausgeblendet wenn nil
        }
    }

    private func loadDeviceInfo() async {
        guard let api = api else { return }
        do {
            async let v = api.getValetudoVersion()
            async let h = api.getSystemHostInfo()
            valetudoVersion = try await v
            systemHostInfo = try await h
        } catch {
            logger.debug("Device info not available: \(error, privacy: .public)")
        }
    }

    private func setupUpdateService() {
        guard let api = api else { return }
        if updateService == nil {
            updateService = UpdateService(api: api, skipStore: SkippedUpdateStore(robotId: robot.id))
            updateService?.onRebootComplete = { [weak self] in
                guard let self = self else { return }
                self.robotManager.invalidateCapabilities(for: self.robot.id)
                self.logger.info("Capabilities cache invalidated after OTA reboot for robot \(self.robot.id, privacy: .public)")
                Task { @MainActor in
                    // After the OTA reboot reload update data, otherwise the banner keeps "update available".
                    self.updateService?.reset()
                    await self.updateService?.loadVersionInfo()
                    await self.updateService?.checkForUpdates()
                }
            }
        }
    }

    private func checkForUpdate() async {
        setupUpdateService()
        await updateService?.loadVersionInfo()
        await updateService?.checkForUpdates()
    }

    // MARK: - Stats Polling

    func startStatsPolling() {
        stopStatsPolling()
        statsPollingTask = Task {
            while !Task.isCancelled {
                await loadLastCleaningStats()
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    func stopStatsPolling() {
        statsPollingTask?.cancel()
        statsPollingTask = nil
    }

    // MARK: - Robot Actions

    func performAction(_ action: BasicAction) async {
        guard let api = api else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            try await api.basicControl(action: action)
            await robotManager.refreshRobot(robot.id)
        } catch {
            logger.error("Action failed: \(error, privacy: .public)")
            errorRouter?.show(error)
        }
    }

    func locate() async {
        guard let api = api else { return }
        do {
            try await api.locate()
        } catch {
            logger.error("locate failed: \(error, privacy: .public)")
            errorRouter?.show(error)
        }
    }

    func cleanSelectedRooms() async {
        guard let api = api, !selectedSegments.isEmpty else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            try await api.cleanSegments(ids: selectedSegments, iterations: selectedIterations, customOrder: selectedSegments.count > 1)
            NoticeHistoryStore(robotId: robot.id).noteRoomsStarted(segments.names(for: selectedSegments))
            selectedSegments.removeAll()
            selectedIterations = 1
            await robotManager.refreshRobot(robot.id)
        } catch {
            logger.error("Clean failed: \(error, privacy: .public)")
            errorRouter?.show(error)
        }
    }

    func toggleSegment(_ id: String) {
        if selectedSegments.contains(id) {
            selectedSegments.removeAll(where: { $0 == id })
        } else {
            selectedSegments.append(id)
        }
    }

    // MARK: - Intensity Settings

    func setFanSpeed(_ preset: String) async {
        guard let api = api else { return }
        do {
            try await api.setFanSpeed(preset: preset)
            await robotManager.refreshRobot(robot.id)
        } catch {
            logger.error("Failed to set fan speed: \(error, privacy: .public)")
            errorRouter?.show(error)
        }
    }

    func setWaterUsage(_ preset: String) async {
        guard let api = api else { return }
        do {
            try await api.setWaterUsage(preset: preset)
            await robotManager.refreshRobot(robot.id)
        } catch {
            logger.error("Failed to set water usage: \(error, privacy: .public)")
            errorRouter?.show(error)
        }
    }

    func setOperationMode(_ preset: String) async {
        guard let api = api else { return }
        do {
            try await api.setOperationMode(preset: preset)
            await robotManager.refreshRobot(robot.id)
        } catch {
            logger.error("Failed to set operation mode: \(error, privacy: .public)")
            errorRouter?.show(error)
        }
    }

    // MARK: - Dock Actions

    func triggerAutoEmpty() async {
        guard let api = api else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            try await api.triggerAutoEmptyDock()
        } catch {
            logger.error("Failed to trigger auto empty: \(error, privacy: .public)")
            errorRouter?.show(error)
        }
    }

    func triggerMopDockClean() async {
        guard let api = api else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            try await api.triggerMopDockClean()
        } catch {
            logger.error("Failed to trigger mop clean: \(error, privacy: .public)")
            errorRouter?.show(error)
        }
    }

    func triggerMopDockDry() async {
        guard let api = api else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            try await api.triggerMopDockDry()
        } catch {
            logger.error("Failed to trigger mop dry: \(error, privacy: .public)")
            errorRouter?.show(error)
        }
    }

    // MARK: - Consumable Reset

    func resetConsumable(_ consumable: Consumable) async {
        guard let api = api else { return }
        do {
            try await api.resetConsumable(type: consumable.type, subType: consumable.subType)
            await loadConsumables()
        } catch {
            logger.error("Failed to reset consumable: \(error, privacy: .public)")
            errorRouter?.show(error)
        }
    }

    // MARK: - Events

    func dismissEvent(_ event: ValetudoEvent) async {
        guard let api = api else { return }
        do {
            try await api.dismissEvent(id: event.id)
            events.removeAll { $0.id == event.id }
        } catch {
            logger.error("Failed to dismiss event: \(error, privacy: .public)")
            errorRouter?.show(error)
        }
    }

    // MARK: - Clean Route

    func setCleanRoute(_ route: String) async {
        guard let api = api else { return }
        do {
            try await api.setCleanRoute(route: route)
            currentCleanRoute = route
        } catch {
            logger.error("Failed to set clean route: \(error, privacy: .public)")
            errorRouter?.show(error)
        }
    }

    // MARK: - Update

    func skipUpdate(version: String) {
        updateService?.skip(version: version)
        robotManager.robotUpdateAvailable[robot.id] = false
    }

    func startUpdate() async {
        guard let svc = updateService else { return }
        if case .updateAvailable = svc.phase {
            await svc.startDownload()
            // Nach Download, wenn ready: Apply starten
            if case .readyToApply = svc.phase {
                await svc.startApply()
            }
        } else if case .readyToApply = svc.phase {
            await svc.startApply()
        }
    }
}
