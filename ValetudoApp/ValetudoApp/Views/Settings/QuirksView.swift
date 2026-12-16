import SwiftUI
import os

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.valetudio", category: "QuirksView")

// MARK: - Quirks View
struct QuirksView: View {
    let robot: RobotConfig
    @Environment(RobotManager.self) var robotManager

    @State private var quirks: [Quirk] = []
    @State private var isLoading = false

    private var api: ValetudoAPI? {
        robotManager.getAPI(for: robot.id)
    }

    var body: some View {
        List {
            if quirks.isEmpty && !isLoading {
                Text(String(localized: "settings.no_quirks"))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(quirks) { quirk in
                    Section {
                        Picker(selection: Binding(
                            get: { quirk.value },
                            set: { newValue in
                                Task { await setQuirk(id: quirk.id, value: newValue) }
                            }
                        )) {
                            ForEach(quirk.options, id: \.self) { option in
                                Text(option.capitalized.replacingOccurrences(of: "_", with: " "))
                                    .tag(option)
                            }
                        } label: {
                            Text(quirk.title)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        .pickerStyle(.menu)
                    } footer: {
                        Text(quirk.description)
                            .lineLimit(2)
                    }
                }
            }
        }
        .navigationTitle(String(localized: "settings.quirks"))
        .task {
            await loadQuirks()
        }
        .refreshable {
            await loadQuirks()
        }
        .overlay {
            if isLoading && quirks.isEmpty {
                ProgressView()
            }
        }
    }

    private func loadQuirks() async {
        // In DEBUG mode, always show debug quirks
        if DebugConfig.showAllCapabilities {
            quirks = debugQuirks
            return
        }

        guard let api = api else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            quirks = try await api.getQuirks()
        } catch {
            logger.error("Failed to load quirks: \(error, privacy: .public)")
        }
    }

    private var debugQuirks: [Quirk] {
        [
            Quirk(id: "sampleSwitch", options: ["on", "off"], title: "Sample Switch", description: "Sample setting with two values.", value: "on"),
            Quirk(id: "sampleLevel", options: ["low", "medium", "high"], title: "Sample Level", description: "Sample setting with three values.", value: "medium"),
            Quirk(id: "sampleTrigger", options: ["select_to_trigger", "trigger"], title: "Sample Trigger", description: "Sample setting that starts an action.", value: "select_to_trigger")
        ]
    }

    private func setQuirk(id: String, value: String) async {
        guard let api = api else { return }

        do {
            try await api.setQuirk(id: id, value: value)
            await loadQuirks()
        } catch {
            logger.error("Failed to set quirk: \(error, privacy: .public)")
        }
    }
}
