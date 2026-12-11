import ExoticCore
import SwiftUI

struct RuntimeDownloadSheet: View {
    @Bindable var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                ExoticMarkView(size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Downloading Required Runtimes")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(ExoticTheme.textPrimary)
                    Text(appState.bulkInstallStatusText)
                        .font(.system(size: 12))
                        .foregroundStyle(ExoticTheme.textSecondary)
                }
                Spacer()
            }

            // Progress Bar
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: appState.bulkInstallProgress, total: 1.0)
                    .progressViewStyle(.linear)
                    .tint(ExoticTheme.accent)

                HStack {
                    Text("\(Int(appState.bulkInstallProgress * 100))%")
                        .font(.system(size: 12, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(ExoticTheme.textPrimary)
                    Spacer()
                    Text(appState.isBulkInstalling ? "In progress" : "Completed")
                        .font(.system(size: 12))
                        .foregroundStyle(ExoticTheme.textMuted)
                }
            }

            // Per-runtime status rows
            VStack(spacing: 8) {
                ForEach(appState.detectedRuntimes) { runtime in
                    let itemStatus = appState.bulkItemStates[runtime.id] ?? (runtime.isInstalled ? "Installed" : "Queued")
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(runtime.name)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(ExoticTheme.textPrimary)
                            Text(itemStatus)
                                .font(.system(size: 11))
                                .foregroundStyle(ExoticTheme.textMuted)
                        }
                        Spacer()
                        statusBadge(for: itemStatus)
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(ExoticTheme.surfaceElevated)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(ExoticTheme.hairline, lineWidth: 1)
                    )
                }
            }

            // Live installer log console
            if !appState.runtimeInstallLogs.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Installer output")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(ExoticTheme.textMuted)

                    ScrollView {
                        Text(appState.runtimeInstallLogs.joined(separator: "\n"))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(ExoticTheme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(height: 110)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(ExoticTheme.deepestSurface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(ExoticTheme.hairline, lineWidth: 1)
                    )
                }
            }

            Divider()

            HStack {
                if appState.isBulkInstalling {
                    Button("Cancel") {
                        Task { await appState.cancelRuntimeInstall() }
                    }
                    .buttonStyle(.bordered)
                }
                Spacer()
                Button(appState.isBulkInstalling ? "Hide" : "Done") {
                    appState.isShowingRuntimeDownloadSheet = false
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(ExoticTheme.accent)
            }
        }
        .padding(22)
        .frame(width: 520)
        .background(ExoticTheme.surfacePrimary)
    }

    @ViewBuilder
    private func statusBadge(for status: String) -> some View {
        let lower = status.lowercased()
        if lower.contains("installed") || lower.contains("complete") {
            StatusIndicator(label: "Ready", color: ExoticTheme.statusHealthy)
        } else if lower.contains("installing") || lower.contains("downloading") {
            ProgressView()
                .controlSize(.small)
        } else if lower.contains("portal") || lower.contains("manual") {
            StatusIndicator(label: "Portal opened", color: ExoticTheme.statusWarning)
        } else if lower.contains("fail") || lower.contains("error") {
            StatusIndicator(label: "Attention", color: ExoticTheme.statusError)
        } else {
            StatusIndicator(label: "Queued", color: ExoticTheme.textMuted)
        }
    }
}
