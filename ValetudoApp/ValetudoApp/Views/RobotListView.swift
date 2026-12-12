import SwiftUI

struct RobotListView: View {
    @Environment(RobotManager.self) var robotManager
    @Binding var selectedRobotId: UUID?
    @Binding var showAddRobot: Bool
    @State private var navigateToRobot: RobotConfig?

    var body: some View {
        List {
            if robotManager.robots.isEmpty {
                ContentUnavailableView(
                    String(localized: "robots.empty"),
                    systemImage: "house.fill",
                    description: Text("robots.add")
                )
            } else {
                ForEach(robotManager.robots) { robot in
                    Button {
                        selectedRobotId = robot.id
                        navigateToRobot = robot
                    } label: {
                        RobotRowView(
                            robot: robot,
                            status: robotManager.robotStates[robot.id],
                            error: robotManager.robotErrors[robot.id],
                            hasUpdate: robotManager.robotUpdateAvailable[robot.id] ?? false,
                            endpoint: robotManager.robotEndpoints[robot.id]
                        )
                    }
                    .buttonStyle(.plain)
                }
                .onDelete(perform: deleteRobots)
            }
        }
        .navigationDestination(item: $navigateToRobot) { robot in
            RobotDetailView(robot: robot, robotManager: robotManager)
        }
        .onChange(of: navigateToRobot) { oldValue, newValue in
            // Only clear selection when navigating BACK from detail view (not when switching tabs)
            if oldValue != nil && newValue == nil {
                selectedRobotId = nil
            }
        }
        .navigationTitle(String(localized: "robots.title"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showAddRobot = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddRobot) {
            AddRobotView()
        }
        .refreshable {
            await robotManager.refreshAllRobots()
        }
    }

    private func deleteRobots(at offsets: IndexSet) {
        for index in offsets {
            robotManager.removeRobot(robotManager.robots[index].id)
        }
    }
}

// MARK: - Endpoint Badge
struct EndpointBadge: View {
    let endpoint: EndpointSelector.Endpoint

    var body: some View {
        Image(systemName: endpoint == .home ? "house.fill" : "globe")
            .font(.caption)
            .foregroundStyle(.secondary)
            .accessibilityLabel(String(localized: endpoint == .home ? "robot.endpoint.home" : "robot.endpoint.remote"))
    }
}

// MARK: - Robot Row
struct RobotRowView: View {
    let robot: RobotConfig
    let status: RobotStatus?
    var error: RobotErrorInfo? = nil
    var hasUpdate: Bool = false
    var endpoint: EndpointSelector.Endpoint? = nil

    private var currentError: RobotErrorInfo? {
        guard status?.isOnline == true, status?.statusValue?.lowercased() == "error" else { return nil }
        return error ?? status?.robotError ?? RobotErrorInfo()
    }

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(status?.isOnline == true ? Color.green : Color.red)
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(robot.name)
                        .font(.headline)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    if hasUpdate {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }

                    if status?.isOnline == true, let endpoint {
                        EndpointBadge(endpoint: endpoint)
                    }
                }

                HStack(spacing: 8) {
                    if let model = status?.info?.modelName {
                        Text(model)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }

                    if let battery = status?.batteryLevel {
                        HStack(spacing: 3) {
                            Image(systemName: batteryIcon(level: battery, charging: status?.batteryStatus == "charging"))
                            Text("\(battery)%")
                                .lineLimit(1)
                        }
                        .font(.caption)
                        .foregroundStyle(batteryColor(level: battery))
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }

                if let currentError {
                    Label(currentError.explanation.title, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(RobotErrorCardView.color(for: currentError))
                        .lineLimit(2)
                }
            }

            Spacer()

            if status?.isOnline == true, let statusValue = status?.statusValue {
                StatusBadge(status: statusValue)
            } else {
                StatusBadge(status: "offline")
            }
        }
        .padding(.vertical, 4)
    }

    private func batteryIcon(level: Int, charging: Bool) -> String {
        if charging { return "battery.100.bolt" }
        switch level {
        case 0..<25: return "battery.25"
        case 25..<50: return "battery.50"
        case 50..<75: return "battery.75"
        default: return "battery.100"
        }
    }

    private func batteryColor(level: Int) -> Color {
        switch level {
        case 0..<20: return .red
        case 20..<50: return .orange
        default: return .green
        }
    }
}

// MARK: - Status Badge
struct StatusBadge: View {
    let status: String

    var body: some View {
        Text(localizedStatus)
            .font(.caption2)
            .fontWeight(.medium)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(statusColor.opacity(0.15))
            .foregroundStyle(statusColor)
            .clipShape(Capsule())
    }

    private var localizedStatus: String {
        switch status.lowercased() {
        case "idle": return String(localized: "status.idle")
        case "cleaning": return String(localized: "status.cleaning")
        case "paused": return String(localized: "status.paused")
        case "returning": return String(localized: "status.returning")
        case "moving": return String(localized: "status.moving")
        case "docked": return String(localized: "status.docked")
        case "charging": return String(localized: "status.charging")
        case "error": return String(localized: "status.error")
        case "offline": return String(localized: "robot.offline")
        default: return status
        }
    }

    private var statusColor: Color {
        switch status.lowercased() {
        case "cleaning", "moving": return .blue
        case "paused": return .orange
        case "returning": return .purple
        case "error", "offline": return .red
        default: return .green
        }
    }
}

#Preview {
    NavigationStack {
        RobotListView(selectedRobotId: .constant(nil), showAddRobot: .constant(false))
            .environment(RobotManager())
    }
}
