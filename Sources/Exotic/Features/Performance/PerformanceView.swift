import ExoticCore
import SwiftUI
import Charts

struct PerformanceView: View {
    @Bindable var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Performance")
                            .font(.system(size: 24, weight: .medium))
                            .foregroundStyle(ExoticTheme.textPrimary)
                        Text("Live host telemetry and MetalFX frame-preservation instrumentation")
                            .font(.system(size: 13))
                            .foregroundStyle(ExoticTheme.textSecondary)
                    }
                    Spacer()
                    StatusIndicator(
                        label: appState.activeSessions.isEmpty ? "Host telemetry live" : "Game session active",
                        color: ExoticTheme.statusHealthy
                    )
                }

                // Unslopped asymmetric layout: wide primary CPU chart (2/3) + compact stat column (1/3)
                HStack(alignment: .top, spacing: 16) {
                    if appState.preferences.showCPUGraph {
                        ProPanel(
                            "CPU utilization",
                            subtitle: "Measured host CPU load (%) every \(String(format: "%.1fs", appState.preferences.telemetryIntervalSeconds))"
                        ) {
                            Chart(appState.telemetryHistory) { sample in
                                AreaMark(
                                    x: .value("Time", sample.timestamp),
                                    y: .value("CPU %", sample.cpuUsagePercent)
                                )
                                .foregroundStyle(ExoticTheme.accent.opacity(0.14))
                                .interpolationMethod(.monotone)

                                LineMark(
                                    x: .value("Time", sample.timestamp),
                                    y: .value("CPU %", sample.cpuUsagePercent)
                                )
                                .foregroundStyle(ExoticTheme.accentHighlight)
                                .lineStyle(StrokeStyle(lineWidth: 1.75))
                                .interpolationMethod(.monotone)
                            }
                            .chartYScale(domain: 0...100)
                            .chartYAxis {
                                AxisMarks(position: .leading)
                            }
                            .frame(height: 220)
                        }
                        .frame(maxWidth: .infinity)
                    }

                    VStack(spacing: 12) {
                        MetricTile(
                            label: "Host CPU",
                            value: appState.latestTelemetry.map { String(format: "%.1f%%", $0.cpuUsagePercent) } ?? "—",
                            detail: appState.hostSnapshot?.cpuBrand ?? "host_processor_info",
                            systemImage: "cpu"
                        )
                        MetricTile(
                            label: "Memory used",
                            value: appState.latestTelemetry.map { String(format: "%.1f GB", $0.memoryUsedGB) } ?? "—",
                            detail: appState.latestTelemetry.map { String(format: "%.0f%% of %.0f GB", $0.memoryUsagePercent, $0.memoryTotalGB) } ?? "host_statistics64",
                            systemImage: "memorychip"
                        )
                        MetricTile(
                            label: "Measured FPS",
                            value: appState.latestTelemetry?.measuredFPS.map { String(format: "%.0f", $0) } ?? "Idle",
                            detail: "Requires active Metal HUD session",
                            systemImage: "speedometer"
                        )
                    }
                    .frame(width: 240)
                }

                // Memory History + Metric Controls
                if appState.preferences.showMemoryGraph {
                    ProPanel("Memory usage history", subtitle: "Active, wired, and compressed macOS memory (GB)") {
                        Chart(appState.telemetryHistory) { sample in
                            LineMark(
                                x: .value("Time", sample.timestamp),
                                y: .value("Memory GB", sample.memoryUsedGB)
                            )
                            .foregroundStyle(ExoticTheme.statusHealthy)
                            .lineStyle(StrokeStyle(lineWidth: 1.75))
                            .interpolationMethod(.monotone)
                        }
                        .chartYScale(domain: 0...(appState.hostSnapshot?.totalMemoryGB ?? 16))
                        .chartYAxis {
                            AxisMarks(position: .leading)
                        }
                        .frame(height: 160)
                    }
                }

                if appState.preferences.showFrameTimeGraph {
                    ProPanel(
                        "Frame preservation & MetalFX pipeline",
                        subtitle: "Distinguishes measured frame delivery from estimates"
                    ) {
                        HStack(spacing: 14) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Awaiting instrumented game session")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(ExoticTheme.textPrimary)
                                Text("Exotic never fabricates FPS numbers. Enable Apple Metal HUD, MetalFX upscaling, or MetalFX frame generation in a game's profile to measure live frame pacing on your Mac.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(ExoticTheme.textSecondary)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .padding(24)
        }
        .navigationTitle("Performance")
    }
}
