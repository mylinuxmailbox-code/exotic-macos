import ExoticCore
import SwiftUI

struct HomeView: View {
    @Bindable var appState: AppState

    private var recentGames: [Game] {
        appState.games
            .sorted { ($0.lastPlayed ?? $0.createdAt) > ($1.lastPlayed ?? $1.createdAt) }
            .prefix(4)
            .map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 4) {
                    Text("Welcome to Exotic.")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(ExoticTheme.textPrimary)
                    Text("Your games. Your environment. Your performance.")
                        .font(.subheadline)
                        .foregroundStyle(ExoticTheme.textSecondary)
                }

                // Engine Overview Strip
                ProPanel("Engine Overview", subtitle: "Live status of the Exotic Engine and active execution environment") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 12)], spacing: 12) {
                        MetricTile(
                            label: "Engine Status",
                            value: appState.engineHealth.isHealthy ? "Ready" : "Setup Needed",
                            detail: appState.engineHealth.label,
                            systemImage: "cpu"
                        )
                        MetricTile(
                            label: "Engine Version",
                            value: EngineManager.engineVersion,
                            detail: "Swift 6 Native Core",
                            systemImage: "number"
                        )
                        MetricTile(
                            label: "Environments",
                            value: "\(appState.environments.count)",
                            detail: appState.environments.first?.name ?? "None created yet",
                            systemImage: "shippingbox"
                        )
                        MetricTile(
                            label: "Active Game",
                            value: appState.activeSessions.first?.gameTitle ?? "Idle",
                            detail: appState.activeSessions.first.map { "PID \($0.pid)" } ?? "No running process",
                            systemImage: "play.circle"
                        )
                    }
                }

                // Quick Actions
                ProPanel("Quick Actions") {
                    HStack(spacing: 10) {
                        Button {
                            appState.isShowingAddGameSheet = true
                        } label: {
                            Label("Add a Game", systemImage: "plus.app")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(ExoticTheme.accent)

                        Button {
                            appState.isShowingCreateEnvironmentSheet = true
                        } label: {
                            Label("Create Environment", systemImage: "shippingbox.fill")
                        }
                        .buttonStyle(.bordered)

                        Button {
                            appState.selectedSection = .library
                        } label: {
                            Label("Open Library", systemImage: "square.grid.2x2")
                        }
                        .buttonStyle(.bordered)

                        Button {
                            appState.selectedSection = .engine
                        } label: {
                            Label("Configure Engine", systemImage: "slider.horizontal.3")
                        }
                        .buttonStyle(.bordered)
                    }
                }

                // Recently Played
                ProPanel("Recently Played", subtitle: "Quickly resume configured Windows titles on macOS") {
                    if recentGames.isEmpty {
                        ContentUnavailableView {
                            Label("No Games Added Yet", systemImage: "gamecontroller")
                        } description: {
                            Text("Import a Windows executable (.exe) or game folder to get started.")
                        } actions: {
                            Button("Add Game…") {
                                appState.isShowingAddGameSheet = true
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(ExoticTheme.accent)
                        }
                        .frame(minHeight: 160)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                            ForEach(recentGames) { game in
                                RecentGameCard(
                                    game: game,
                                    isRunning: appState.isGameRunning(game.id),
                                    onSelect: {
                                        appState.selectedGameID = game.id
                                        appState.selectedSection = .library
                                    },
                                    onLaunch: {
                                        Task { await appState.launchGame(game) }
                                    },
                                    onStop: {
                                        Task { await appState.stopGame(game) }
                                    }
                                )
                            }
                        }
                    }
                }

                // Real Host System Information
                ProPanel("System Information", subtitle: "Measured directly from macOS host APIs") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 12)], spacing: 12) {
                        MetricTile(
                            label: "CPU Utilization",
                            value: appState.latestTelemetry.map { String(format: "%.1f%%", $0.cpuUsagePercent) } ?? "—",
                            detail: appState.hostSnapshot?.cpuBrand ?? "Reading host CPU",
                            systemImage: "cpu.fill"
                        )
                        MetricTile(
                            label: "Memory Usage",
                            value: appState.latestTelemetry.map { String(format: "%.1f GB", $0.memoryUsedGB) } ?? "—",
                            detail: appState.hostSnapshot.map { String(format: "of %.0f GB Unified/RAM", $0.totalMemoryGB) } ?? "Measuring RAM",
                            systemImage: "memorychip"
                        )
                        MetricTile(
                            label: "GPU",
                            value: appState.hostSnapshot?.gpuName ?? "—",
                            detail: (appState.hostSnapshot?.supportsMetal3 == true) ? "Metal 3 Supported" : "Metal Device",
                            systemImage: "display"
                        )
                        MetricTile(
                            label: "Available Storage",
                            value: appState.hostSnapshot.map { String(format: "%.1f GB", $0.availableDiskGB) } ?? "—",
                            detail: appState.hostSnapshot?.macOSVersion ?? "macOS",
                            systemImage: "internaldrive"
                        )
                    }
                }
            }
            .padding(24)
        }
        .navigationTitle("Home")
    }
}

private struct RecentGameCard: View {
    let game: Game
    let isRunning: Bool
    let onSelect: () -> Void
    let onLaunch: () -> Void
    let onStop: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.title)
                        .font(.headline)
                        .foregroundStyle(ExoticTheme.textPrimary)
                        .lineLimit(1)
                    Text(game.lastPlayed.map { "Played \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "Not launched yet")
                        .font(.caption)
                        .foregroundStyle(ExoticTheme.textMuted)
                }
                Spacer()
                if game.isFavorite {
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(ExoticTheme.accentHighlight)
                }
            }

            HStack(spacing: 8) {
                Button(isRunning ? "Stop" : "Launch") {
                    isRunning ? onStop() : onLaunch()
                }
                .buttonStyle(.borderedProminent)
                .tint(isRunning ? ExoticTheme.statusError : ExoticTheme.accent)
                .controlSize(.small)

                Button("Details") {
                    onSelect()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(ExoticTheme.surfaceElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(ExoticTheme.hairline, lineWidth: 1)
        )
    }
}
