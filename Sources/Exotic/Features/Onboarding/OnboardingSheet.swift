import ExoticCore
import SwiftUI

struct OnboardingSheet: View {
    @Bindable var appState: AppState
    @State private var step = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                ExoticMarkView(size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Welcome to Exotic")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(ExoticTheme.textPrimary)
                    Text("Step \(step + 1) of 3")
                        .font(.system(size: 12))
                        .foregroundStyle(ExoticTheme.textMuted)
                }
                Spacer()
            }

            Divider()

            Group {
                switch step {
                case 0:
                    welcomeStep
                case 1:
                    systemCheckStep
                default:
                    runtimeInitStep
                }
            }
            .frame(maxWidth: .infinity, minHeight: 240, alignment: .topLeading)

            Divider()

            HStack {
                if step > 0 {
                    Button("Back") {
                        step -= 1
                    }
                }
                Spacer()
                if step < 2 {
                    Button("Continue") {
                        step += 1
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ExoticTheme.accent)
                } else {
                    Button("Finish setup") {
                        appState.completeOnboarding()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ExoticTheme.accent)
                }
            }
        }
        .padding(24)
        .frame(width: 560)
    }

    private var welcomeStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Windows gaming on macOS, engineered properly")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(ExoticTheme.textPrimary)
            Text("Exotic manages isolated Windows environments, tests compatibility with pre-flight sandbox checks, exposes MetalFX upscaling and ray tracing on Apple Silicon, and monitors real macOS telemetry.")
                .font(.system(size: 13))
                .foregroundStyle(ExoticTheme.textSecondary)
            Text("Nothing is downloaded silently. Missing runtimes can be installed explicitly on step 3.")
                .font(.system(size: 12))
                .foregroundStyle(ExoticTheme.textMuted)
        }
    }

    private var systemCheckStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Hardware & MetalFX verification")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(ExoticTheme.textPrimary)

            if let host = appState.hostSnapshot {
                LabeledContent("macOS", value: host.macOSVersion)
                LabeledContent("Architecture", value: host.architecture)
                LabeledContent("GPU", value: host.gpuName)
                LabeledContent("MetalFX", value: host.metalFX.supportsTemporalUpscaling ? "Spatial + Temporal" : "Limited")
                LabeledContent("Ray tracing", value: host.metalFX.supportsHardwareRayTracing ? "Hardware supported" : "Unavailable")
                LabeledContent("Virtualized sandbox", value: host.supportsVirtualization ? "Virtualization.framework ready" : "Unavailable")
                LabeledContent("Free storage", value: String(format: "%.1f GB", host.availableDiskGB))
            } else {
                ProgressView("Inspecting macOS hardware…")
            }
        }
    }

    private var runtimeInitStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Compatibility runtimes")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(ExoticTheme.textPrimary)

            ForEach(appState.detectedRuntimes) { rt in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(rt.name)
                            .font(.system(size: 13, weight: .medium))
                        Text(rt.executablePath ?? "Not installed on this Mac")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(ExoticTheme.textMuted)
                    }
                    Spacer()
                    if rt.isInstalled {
                        StatusIndicator(label: "Detected", color: ExoticTheme.statusHealthy)
                    } else {
                        Button(rt.id == "gptk" ? "Get GPTK…" : "Install") {
                            Task { await appState.installRuntime(rt.id) }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(ExoticTheme.accent)
                        .controlSize(.small)
                    }
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(ExoticTheme.surfaceElevated)
                )
            }

            HStack(spacing: 8) {
                if appState.detectedRuntimes.contains(where: { !$0.isInstalled }) {
                    Button {
                        Task { await appState.downloadAllMissingRuntimes() }
                    } label: {
                        Label("Download All Runtimes", systemImage: "arrow.down.circle")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ExoticTheme.accent)
                    .controlSize(.small)
                }

                Button("Re-scan runtimes") {
                    Task { await appState.refreshEngine() }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }
}
