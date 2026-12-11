import ExoticCore
import SwiftUI

struct SettingsView: View {
    @Bindable var appState: AppState
    @State private var confirmReset = false

    var body: some View {
        TabView {
            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }

            engineTab
                .tabItem { Label("Engine", systemImage: "cpu") }

            performanceTab
                .tabItem { Label("Performance", systemImage: "gauge.with.dots.needle.67percent") }

            environmentsTab
                .tabItem { Label("Environments", systemImage: "shippingbox") }

            diagnosticsTab
                .tabItem { Label("Diagnostics", systemImage: "wrench.and.screwdriver") }
        }
        .padding(20)
        .navigationTitle("Settings")
        .confirmationDialog(
            "Reset Exotic Configuration?",
            isPresented: $confirmReset,
            titleVisibility: .visible
        ) {
            Button("Reset Workspace", role: .destructive) {
                Task { await appState.resetConfiguration() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This clears your saved game library metadata and preferences. Game files on disk are not deleted.")
        }
    }

    private var generalTab: some View {
        Form {
            Section("Interface") {
                Picker("Default Library View", selection: $appState.preferences.defaultLibraryView) {
                    Text("Grid").tag("Grid")
                    Text("List").tag("List")
                }
                .onChange(of: appState.preferences.defaultLibraryView) { _, _ in
                    Task { await appState.persist() }
                }
            }

            Section("Updates & Release Channel") {
                Picker("Release Channel", selection: $appState.preferences.releaseChannel) {
                    Text("Stable").tag("Stable")
                    Text("Beta").tag("Beta")
                }
                .onChange(of: appState.preferences.releaseChannel) { _, _ in
                    Task { await appState.persist() }
                }
                LabeledContent("Application Version", value: "0.9.0-alpha")
                LabeledContent("Exotic Engine Version", value: EngineManager.engineVersion)
            }
        }
        .formStyle(.grouped)
    }

    private var engineTab: some View {
        Form {
            Section("Optimization Defaults") {
                Picker("Default Game Preset", selection: $appState.preferences.defaultOptimizationPreset) {
                    ForEach(OptimizationPreset.allCases) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }
                .onChange(of: appState.preferences.defaultOptimizationPreset) { _, _ in
                    Task { await appState.persist() }
                }

                Toggle("Verbose Engine Logging", isOn: $appState.preferences.enableVerboseEngineLogs)
                    .onChange(of: appState.preferences.enableVerboseEngineLogs) { _, _ in
                        Task { await appState.persist() }
                    }
            }

            Section("Runtime Verification") {
                LabeledContent("Current Status", value: appState.engineHealth.label)
                Button("Re-Initialize Exotic Engine") {
                    Task { await appState.refreshEngine() }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var performanceTab: some View {
        Form {
            Section("Telemetry Sampling") {
                Slider(
                    value: Binding(
                        get: { appState.preferences.telemetryIntervalSeconds },
                        set: { appState.updateTelemetryInterval($0) }
                    ),
                    in: 1.0...5.0,
                    step: 0.5
                ) {
                    Text("Monitoring Interval: \(String(format: "%.1fs", appState.preferences.telemetryIntervalSeconds))")
                }
                Text("Longer intervals reduce background polling overhead while gaming.")
                    .font(.caption)
                    .foregroundStyle(ExoticTheme.textMuted)
            }

            Section("Visible Performance Graphs") {
                Toggle("CPU Utilization", isOn: $appState.preferences.showCPUGraph)
                Toggle("Memory Usage", isOn: $appState.preferences.showMemoryGraph)
                Toggle("Frame Preservation Panel", isOn: $appState.preferences.showFrameTimeGraph)
            }
        }
        .formStyle(.grouped)
    }

    private var environmentsTab: some View {
        Form {
            Section("Storage Location") {
                TextField("Default Environments Path", text: $appState.preferences.defaultEnvironmentsDirectory)
                    .font(.caption.monospaced())
                    .onSubmit {
                        Task { await appState.persist() }
                    }
                LabeledContent("Managed Environments", value: "\(appState.environments.count)")
            }
        }
        .formStyle(.grouped)
    }

    private var diagnosticsTab: some View {
        Form {
            Section("Onboarding & Troubleshooting") {
                Button("Run First-Launch Setup Again") {
                    appState.isShowingOnboarding = true
                }

                Button("Reset Exotic Configuration…", role: .destructive) {
                    confirmReset = true
                }
            }
        }
        .formStyle(.grouped)
    }
}
