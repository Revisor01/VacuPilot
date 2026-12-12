import StoreKit
import SwiftUI

struct ContentView: View {
    @Environment(RobotManager.self) var robotManager
    @Environment(ErrorRouter.self) var errorRouter
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    @State private var selectedTab = 0
    @State private var selectedRobotId: UUID?
    @State private var showAddRobot = false
    @State private var showSupportAsk = false
    @State private var wasAway = false
    private let supportManager = SupportManager.shared

    /// Only on the robot list, never during map editing, manual control or adding a robot.
    private var askNow: FeedbackAsks.Ask? {
        guard selectedTab == 0, selectedRobotId == nil, !showAddRobot else { return nil }
        return supportManager.pendingAsk
    }

    private var selectedRobot: RobotConfig? {
        guard let id = selectedRobotId else { return nil }
        return robotManager.robots.first { $0.id == id }
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                RobotListView(selectedRobotId: $selectedRobotId, showAddRobot: $showAddRobot)
            }
            .tabItem {
                Label(String(localized: "tab.robots"), systemImage: "house.fill")
            }
            .tag(0)

            // Map Tab - only shows when a robot is selected
            if let robot = selectedRobot {
                MapTabView(robot: robot)
                    .id("map-\(robot.id)") // Force complete refresh when robot changes
                    .tabItem {
                        Label(String(localized: "tab.map"), systemImage: "map.fill")
                    }
                    .tag(1)
            }

            SettingsView()
                .tabItem {
                    Label(String(localized: "tab.settings"), systemImage: "gearshape.fill")
                }
                .tag(2)
        }
        .onAppear { supportManager.appLaunched() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                wasAway = true
            } else if phase == .active, wasAway {
                wasAway = false
                supportManager.appOpened()
            }
        }
        .onChange(of: askNow, initial: true) { _, ask in
            guard let ask else { return }
            supportManager.asked(ask)
            switch ask {
            case .review: requestReview()
            case .support: showSupportAsk = true
            }
        }
        .sheet(isPresented: $showSupportAsk) {
            SupportView(asking: true)
        }
        .onChange(of: selectedRobotId) { _, newId in
            robotManager.activeRobotId = newId
            // When robot is deselected and we're on map tab, switch to robots tab
            if newId == nil && selectedTab == 1 {
                selectedTab = 0
            }
        }
    }
}

#Preview {
    ContentView()
        .environment(RobotManager())
        .environment(ErrorRouter())
}
