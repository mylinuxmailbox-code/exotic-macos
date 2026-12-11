import ExoticCore
import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct GameDetailView: View {
    @Bindable var appState: AppState
    let game: Game

    @State private var isPickingExecutable = false
    @State private var isPickingArtwork = false

    private var currentGame: Game {
        appState.games.first(where: { $0.id == game.id }) ?? game
    }

    private var compatibilityReport: CompatibilityReport? {
        appState.compatibilityReports[currentGame.id]
    }

    private var gameEvents: [ActivityEvent] {
        appState.activities.filter { $0.gameID == currentGame.id }.prefix(12).map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack(alignment: .top, spacing: 20) {
                    ZStack {
                        if let artPath = currentGame.artworkPath, let nsImage = NSImage(contentsOfFile: artPath) {
                            Image(nsImage: nsImage)
                                .resizable()
                                .scaledToFill()
                        } else {
                            ExoticTheme.surfaceElevated
                            Image(systemName: "gamecontroller.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(ExoticTheme.textMuted)
                        }
                    }
                    .frame(width: 176, height: 116)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(ExoticTheme.hairline, lineWidth: 1)
                    )

                    VStack(alignment: .leading, spacing: 10) {
                        Text(currentGame.title)
                            .font(.system(size: 24, weight: .medium))
                            .foregroundStyle(ExoticTheme.textPrimary)

                        HStack(spacing: 14) {
                            StatusIndicator(
                                label: currentGame.executableExists ? "Executable verified" : "Executable missing",
                                color: currentGame.executableExists ? ExoticTheme.statusHealthy : ExoticTheme.statusError
                            )
                            Text("Source: \(currentGame.sourceStorefront)")
                                .font(.system(size: 12))
                                .foregroundStyle(ExoticTheme.textMuted)
                        }

                        HStack(spacing: 8) {
                            let running = appState.isGameRunning(currentGame.id)
                            Button {
                                Task {
                                    if running {
                                        await appState.stopGame(currentGame)
                                    } else {
                                        await appState.launchGame(currentGame)
                                    }
                                }
                            } label: {
                                Label(running ? "Stop game" : "Launch game", systemImage: running ? "stop.fill" : "play.fill")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(running ? ExoticTheme.statusError : ExoticTheme.accent)

                            Button {
                                Task { await appState.runCompatibilityCheck(for: currentGame) }
                            } label: {
                                Label(
                                    appState.isRunningCompatibilityCheck ? "Testing…" : "Test in macOS sandbox",
                                    systemImage: "checkmark.shield"
                                )
                            }
                            .buttonStyle(.bordered)
                            .disabled(appState.isRunningCompatibilityCheck)

                            Button {
                                Task { await appState.launchInWindowsBottle(currentGame) }
                            } label: {
                                Label("Windows Bottle", systemImage: "shippingbox")
                            }
                            .buttonStyle(.bordered)
                            .help("Open in an isolated Windows Bottle / VM for kernel anti-cheat games (CS2, Fortnite, etc.)")

                            Button("Executable…") {
                                isPickingExecutable = true
                            }
                            .buttonStyle(.bordered)

                            Button("Artwork…") {
                                isPickingArtwork = true
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    Spacer()
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(ExoticTheme.surfacePrimary)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(ExoticTheme.hairline, lineWidth: 1)
                )

                // Virtualized macOS Pre-Flight Compatibility Report
                if let report = compatibilityReport {
                    ProPanel(
                        "Virtualized macOS compatibility check — \(report.verdict.rawValue)",
                        subtitle: report.summary
                    ) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 16) {
                                Label(report.detectedArchitecture, systemImage: "cpu")
                                    .font(.system(size: 12))
                                    .foregroundStyle(ExoticTheme.textSecondary)
                                Text(report.sandboxVMStatus)
                                    .font(.system(size: 11))
                                    .foregroundStyle(ExoticTheme.textMuted)
                            }

                            Divider()

                            ForEach(report.checks) { item in
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: item.passed ? (item.isWarning ? "exclamationmark.triangle" : "checkmark.circle") : "xmark.circle")
                                        .font(.system(size: 13))
                                        .foregroundStyle(
                                            item.passed
                                                ? (item.isWarning ? ExoticTheme.statusWarning : ExoticTheme.statusHealthy)
                                                : ExoticTheme.statusError
                                        )
                                        .frame(width: 16)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.name)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(ExoticTheme.textPrimary)
                                        Text(item.detail)
                                            .font(.system(size: 12))
                                            .foregroundStyle(ExoticTheme.textSecondary)
                                    }
                                }
                            }

                            if report.requiresWindowsBottle {
                                Divider()
                                HStack {
                                    Text("Kernel anti-cheat detected — launch in an isolated Windows Bottle to play.")
                                        .font(.system(size: 12))
                                        .foregroundStyle(ExoticTheme.textSecondary)
                                    Spacer()
                                    Button("Open in Windows Bottle") {
                                        Task { await appState.launchInWindowsBottle(currentGame) }
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(ExoticTheme.accent)
                                    .controlSize(.small)
                                }
                            }
                        }
                    }
                }

                // MetalFX Upscaling, Frame Generation, Ray & Path Tracing
                ProPanel(
                    "MetalFX & ray tracing",
                    subtitle: "Hardware-accelerated scaling, frame interpolation, and ray/path tracing on Apple Silicon"
                ) {
                    let mfx = appState.hostSnapshot?.metalFX
                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
                        GridRow {
                            Text("MetalFX upscaling")
                                .font(.system(size: 13))
                                .foregroundStyle(ExoticTheme.textSecondary)
                            Picker("MetalFX upscaling", selection: Binding(
                                get: { currentGame.profile.metalFX.upscalingMode },
                                set: { mode in
                                    var copy = currentGame
                                    copy.profile.metalFX.upscalingMode = mode
                                    copy.profile.preset = .custom
                                    appState.updateGame(copy)
                                }
                            )) {
                                ForEach(MetalFXUpscalingMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(maxWidth: 340)
                        }

                        if currentGame.profile.metalFX.upscalingMode != .off {
                            GridRow {
                                Text("Upscaling quality")
                                    .font(.system(size: 13))
                                    .foregroundStyle(ExoticTheme.textSecondary)
                                Picker("Quality", selection: Binding(
                                    get: { currentGame.profile.metalFX.qualityPreset },
                                    set: { preset in
                                        var copy = currentGame
                                        copy.profile.metalFX.qualityPreset = preset
                                        copy.profile.preset = .custom
                                        appState.updateGame(copy)
                                    }
                                )) {
                                    ForEach(MetalFXQualityPreset.allCases) { item in
                                        Text(item.rawValue).tag(item)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .labelsHidden()
                                .frame(maxWidth: 280)
                            }
                        }

                        GridRow {
                            Text("Metal frame generation")
                                .font(.system(size: 13))
                                .foregroundStyle(ExoticTheme.textSecondary)
                            Toggle(
                                mfx?.supportsFrameGeneration == true
                                    ? "Enable MetalFX frame interpolation (where supported)"
                                    : "Requires Apple Silicon + Metal 3",
                                isOn: Binding(
                                    get: { currentGame.profile.metalFX.enableFrameGeneration },
                                    set: { val in
                                        var copy = currentGame
                                        copy.profile.metalFX.enableFrameGeneration = val
                                        copy.profile.preset = .custom
                                        appState.updateGame(copy)
                                    }
                                )
                            )
                            .disabled(mfx?.supportsFrameGeneration != true)
                        }

                        GridRow {
                            Text("Metal ray tracing")
                                .font(.system(size: 13))
                                .foregroundStyle(ExoticTheme.textSecondary)
                            Toggle(
                                mfx?.supportsHardwareRayTracing == true
                                    ? "Enable GPU hardware ray tracing"
                                    : "Host GPU does not report hardware ray tracing",
                                isOn: Binding(
                                    get: { currentGame.profile.metalFX.enableRayTracing },
                                    set: { val in
                                        var copy = currentGame
                                        copy.profile.metalFX.enableRayTracing = val
                                        if !val { copy.profile.metalFX.enablePathTracing = false }
                                        copy.profile.preset = .custom
                                        appState.updateGame(copy)
                                    }
                                )
                            )
                            .disabled(mfx?.supportsHardwareRayTracing != true)
                        }

                        GridRow {
                            Text("Metal path tracing")
                                .font(.system(size: 13))
                                .foregroundStyle(ExoticTheme.textSecondary)
                            Toggle(
                                mfx?.supportsPathTracingPipeline == true
                                    ? "Enable multi-bounce path tracing pipeline"
                                    : "Requires Metal 3 + hardware ray tracing",
                                isOn: Binding(
                                    get: { currentGame.profile.metalFX.enablePathTracing },
                                    set: { val in
                                        var copy = currentGame
                                        copy.profile.metalFX.enablePathTracing = val
                                        if val { copy.profile.metalFX.enableRayTracing = true }
                                        copy.profile.preset = .custom
                                        appState.updateGame(copy)
                                    }
                                )
                            )
                            .disabled(mfx?.supportsPathTracingPipeline != true)
                        }
                    }
                }

                // Runtime & Environment Configuration
                ProPanel("Runtime & environment") {
                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
                        GridRow {
                            Text("Environment")
                                .font(.system(size: 13))
                                .foregroundStyle(ExoticTheme.textSecondary)
                            Picker("Environment", selection: Binding<UUID?>(
                                get: { currentGame.environmentID },
                                set: { newID in
                                    var copy = currentGame
                                    copy.environmentID = newID
                                    appState.updateGame(copy)
                                }
                            )) {
                                Text("Unassigned").tag(UUID?.none)
                                ForEach(appState.environments) { env in
                                    Text("\(env.name) (\(env.architecture.rawValue))").tag(UUID?.some(env.id))
                                }
                            }
                            .labelsHidden()
                            .frame(maxWidth: 280)
                        }

                        GridRow {
                            Text("Optimization preset")
                                .font(.system(size: 13))
                                .foregroundStyle(ExoticTheme.textSecondary)
                            Picker("Preset", selection: Binding(
                                get: { currentGame.profile.preset },
                                set: { newPreset in
                                    var copy = currentGame
                                    copy.profile.apply(preset: newPreset)
                                    appState.updateGame(copy)
                                }
                            )) {
                                ForEach(OptimizationPreset.allCases) { preset in
                                    Text(preset.rawValue).tag(preset)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(maxWidth: 320)
                        }

                        GridRow {
                            Text("Graphics backend")
                                .font(.system(size: 13))
                                .foregroundStyle(ExoticTheme.textSecondary)
                            Picker("Graphics backend", selection: Binding(
                                get: { currentGame.profile.graphicsBackend },
                                set: { backend in
                                    var copy = currentGame
                                    copy.profile.graphicsBackend = backend
                                    copy.profile.preset = .custom
                                    appState.updateGame(copy)
                                }
                            )) {
                                ForEach(GraphicsBackend.allCases) { backend in
                                    Text(backend.rawValue).tag(backend)
                                }
                            }
                            .labelsHidden()
                            .frame(maxWidth: 280)
                        }

                        GridRow {
                            Text("Launch arguments")
                                .font(.system(size: 13))
                                .foregroundStyle(ExoticTheme.textSecondary)
                            TextField("-windowed -dx11", text: Binding(
                                get: { currentGame.profile.launchArguments },
                                set: { newArgs in
                                    var copy = currentGame
                                    copy.profile.launchArguments = newArgs
                                    appState.updateGame(copy)
                                }
                            ))
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 360)
                        }

                        GridRow {
                            Text("Executable path")
                                .font(.system(size: 13))
                                .foregroundStyle(ExoticTheme.textSecondary)
                            Text(currentGame.executablePath)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(ExoticTheme.textMuted)
                                .textSelection(.enabled)
                        }
                    }
                }

                // Diagnostic History
                ProPanel("Diagnostic history", subtitle: "Recent sandbox checks, launch events, and stderr output") {
                    if gameEvents.isEmpty {
                        Text("No diagnostic events recorded for this title yet.")
                            .font(.system(size: 12))
                            .foregroundStyle(ExoticTheme.textMuted)
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(gameEvents) { event in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(event.title)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(ExoticTheme.textPrimary)
                                        Spacer()
                                        Text(event.timestamp.formatted(date: .omitted, time: .standard))
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(ExoticTheme.textMuted)
                                    }
                                    Text(event.detail)
                                        .font(.system(size: 12))
                                        .foregroundStyle(ExoticTheme.textSecondary)
                                    if let tech = event.technicalOutput {
                                        Text(tech)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(ExoticTheme.textMuted)
                                            .padding(8)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .background(ExoticTheme.deepestSurface)
                                            .clipShape(RoundedRectangle(cornerRadius: 6))
                                    }
                                }
                                if event.id != gameEvents.last?.id {
                                    Divider()
                                }
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .navigationTitle(currentGame.title)
        .onAppear {
            appState.selectedGameID = currentGame.id
        }
        .fileImporter(
            isPresented: $isPickingExecutable,
            allowedContentTypes: [.exe, .data, .item]
        ) { result in
            if case .success(let url) = result {
                var copy = currentGame
                copy.executablePath = url.path
                copy.installDirectoryPath = url.deletingLastPathComponent().path
                appState.updateGame(copy)
            }
        }
        .fileImporter(
            isPresented: $isPickingArtwork,
            allowedContentTypes: [.image]
        ) { result in
            if case .success(let url) = result {
                var copy = currentGame
                copy.artworkPath = url.path
                appState.updateGame(copy)
            }
        }
    }
}
