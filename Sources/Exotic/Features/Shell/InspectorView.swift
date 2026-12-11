import ExoticCore
import SwiftUI

/// Keynote / Pages / Numbers / Logic Pro inspired trailing Inspector pane.
struct InspectorView: View {
    @Bindable var appState: AppState
    @State private var activeTab: InspectorTab = .context

    enum InspectorTab: String, CaseIterable, Identifiable {
        case context = "Inspector"
        case engine = "Engine"

        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Inspector mode", selection: $activeTab) {
                ForEach(InspectorTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch activeTab {
                    case .context:
                        contextInspector
                    case .engine:
                        engineQuickInspector
                    }
                }
                .padding(14)
            }
        }
        .background(ExoticTheme.surfacePrimary)
        .controlSize(.small)
    }

    @ViewBuilder
    private var contextInspector: some View {
        if let game = appState.selectedGame {
            gameInspector(game)
        } else if let env = appState.selectedEnvironment {
            environmentInspector(env)
        } else {
            systemSummaryInspector
        }
    }

    private func gameInspector(_ game: Game) -> some View {
        let mfx = appState.hostSnapshot?.metalFX
        return VStack(alignment: .leading, spacing: 12) {
            Text("Game profile")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(ExoticTheme.textSecondary)

            Text(game.title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(ExoticTheme.textPrimary)

            Button {
                Task { await appState.runCompatibilityCheck(for: game) }
            } label: {
                Label(
                    appState.isRunningCompatibilityCheck ? "Testing sandbox…" : "Test in macOS sandbox",
                    systemImage: "checkmark.shield"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(appState.isRunningCompatibilityCheck)

            if let report = appState.compatibilityReports[game.id] {
                StatusIndicator(
                    label: report.verdict.rawValue,
                    color: report.verdict == .runnable
                        ? ExoticTheme.statusHealthy
                        : (report.verdict == .runnableWithCaveats ? ExoticTheme.statusWarning : ExoticTheme.statusError)
                )
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                LabeledContent("Preset") {
                    Picker("Preset", selection: Binding(
                        get: { game.profile.preset },
                        set: { newPreset in
                            var copy = game
                            copy.profile.apply(preset: newPreset)
                            appState.updateGame(copy)
                        }
                    )) {
                        ForEach(OptimizationPreset.allCases) { preset in
                            Text(preset.rawValue).tag(preset)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 120)
                }

                LabeledContent("MetalFX") {
                    Picker("MetalFX", selection: Binding(
                        get: { game.profile.metalFX.upscalingMode },
                        set: { mode in
                            var copy = game
                            copy.profile.metalFX.upscalingMode = mode
                            copy.profile.preset = .custom
                            appState.updateGame(copy)
                        }
                    )) {
                        ForEach(MetalFXUpscalingMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 132)
                }

                Toggle("Frame generation", isOn: Binding(
                    get: { game.profile.metalFX.enableFrameGeneration },
                    set: { val in
                        var copy = game
                        copy.profile.metalFX.enableFrameGeneration = val
                        copy.profile.preset = .custom
                        appState.updateGame(copy)
                    }
                ))
                .disabled(mfx?.supportsFrameGeneration != true)

                Toggle("Metal ray tracing", isOn: Binding(
                    get: { game.profile.metalFX.enableRayTracing },
                    set: { val in
                        var copy = game
                        copy.profile.metalFX.enableRayTracing = val
                        if !val { copy.profile.metalFX.enablePathTracing = false }
                        copy.profile.preset = .custom
                        appState.updateGame(copy)
                    }
                ))
                .disabled(mfx?.supportsHardwareRayTracing != true)

                Toggle("Metal path tracing", isOn: Binding(
                    get: { game.profile.metalFX.enablePathTracing },
                    set: { val in
                        var copy = game
                        copy.profile.metalFX.enablePathTracing = val
                        if val { copy.profile.metalFX.enableRayTracing = true }
                        copy.profile.preset = .custom
                        appState.updateGame(copy)
                    }
                ))
                .disabled(mfx?.supportsPathTracingPipeline != true)

                Divider()

                Toggle("Persistent shader cache", isOn: Binding(
                    get: { game.profile.enableShaderCache },
                    set: { val in
                        var copy = game
                        copy.profile.enableShaderCache = val
                        copy.profile.preset = .custom
                        appState.updateGame(copy)
                    }
                ))

                Toggle("Apple Metal HUD", isOn: Binding(
                    get: { game.profile.enableMetalHUD },
                    set: { val in
                        var copy = game
                        copy.profile.enableMetalHUD = val
                        appState.updateGame(copy)
                    }
                ))
            }
        }
    }

    private func environmentInspector(_ env: GameEnvironment) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Environment")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(ExoticTheme.textSecondary)

            Text(env.name)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(ExoticTheme.textPrimary)

            Divider()

            LabeledContent("Architecture", value: env.architecture.displayName)
            LabeledContent("Runtime", value: env.runtimeIdentifier)
            LabeledContent("Graphics", value: env.defaultGraphicsBackend.rawValue)
            LabeledContent("Status", value: env.directoryExists ? "Present on disk" : "Missing")

            Divider()

            Text(env.path)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(ExoticTheme.textMuted)
                .textSelection(.enabled)
        }
    }

    private var systemSummaryInspector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Host hardware")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(ExoticTheme.textSecondary)

            if let host = appState.hostSnapshot {
                LabeledContent("System", value: host.macOSVersion)
                LabeledContent("CPU", value: host.cpuBrand)
                LabeledContent("Memory", value: String(format: "%.0f GB", host.totalMemoryGB))
                LabeledContent("GPU", value: host.gpuName)
                LabeledContent("MetalFX", value: host.metalFX.supportsTemporalUpscaling ? "Spatial + Temporal" : "Limited")
                LabeledContent("Ray tracing", value: host.metalFX.supportsHardwareRayTracing ? "Hardware" : "Unavailable")
                LabeledContent("Sandbox VM", value: host.supportsVirtualization ? "Supported" : "Unavailable")
                LabeledContent("Free disk", value: String(format: "%.1f GB", host.availableDiskGB))
            } else {
                Text("Reading macOS hardware profile…")
                    .font(.system(size: 12))
                    .foregroundStyle(ExoticTheme.textMuted)
            }
        }
    }

    private var engineQuickInspector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Exotic Engine")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(ExoticTheme.textSecondary)

            LabeledContent("Version", value: EngineManager.engineVersion)
            LabeledContent("Status", value: appState.engineHealth.label)
            LabeledContent("Active sessions", value: "\(appState.activeSessions.count)")

            Divider()

            Text("Runtimes")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(ExoticTheme.textSecondary)

            ForEach(appState.detectedRuntimes) { rt in
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(rt.name)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(ExoticTheme.textPrimary)
                            .lineLimit(1)
                        Text(rt.isInstalled ? (rt.version ?? "Installed") : "Missing")
                            .font(.system(size: 11))
                            .foregroundStyle(ExoticTheme.textMuted)
                    }
                    Spacer()
                    if !rt.isInstalled {
                        Button("Install") {
                            Task { await appState.installRuntime(rt.id) }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(ExoticTheme.accent)
                        .controlSize(.mini)
                    } else {
                        Circle()
                            .fill(ExoticTheme.statusHealthy)
                            .frame(width: 6, height: 6)
                    }
                }
                .padding(.vertical, 2)
            }

            Button("Re-scan runtimes") {
                Task { await appState.refreshEngine() }
            }
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity)
        }
    }
}
