import ExoticCore
import SwiftUI

struct EngineView: View {
    @Bindable var appState: AppState
    @State private var isRefreshing = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Exotic Engine")
                            .font(.system(size: 24, weight: .medium))
                            .foregroundStyle(ExoticTheme.textPrimary)
                        Text("Runtime orchestration, MetalFX hardware capabilities, and virtualized compatibility verification")
                            .font(.system(size: 13))
                            .foregroundStyle(ExoticTheme.textSecondary)
                    }
                    Spacer()
                    HStack(spacing: 8) {
                        if appState.detectedRuntimes.contains(where: { !$0.isInstalled }) {
                            Button {
                                Task { await appState.downloadAllMissingRuntimes() }
                            } label: {
                                Label("Download All Runtimes", systemImage: "arrow.down.circle.fill")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(ExoticTheme.accent)
                            .disabled(appState.isBulkInstalling)
                        }

                        Button {
                            isRefreshing = true
                            Task {
                                await appState.refreshEngine()
                                isRefreshing = false
                            }
                        } label: {
                            Label(isRefreshing ? "Scanning…" : "Re-scan", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isRefreshing)
                    }
                }

                // Engine Core Overview
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 12)], spacing: 12) {
                    MetricTile(
                        label: "Engine status",
                        value: appState.engineHealth.isHealthy ? "Ready" : "Runtime needed",
                        detail: appState.engineHealth.label,
                        systemImage: "cpu"
                    )
                    MetricTile(
                        label: "Installed runtimes",
                        value: "\(appState.detectedRuntimes.filter(\.isInstalled).count) / \(appState.detectedRuntimes.count)",
                        detail: "Verified on host filesystem",
                        systemImage: "terminal"
                    )
                    MetricTile(
                        label: "Virtualized sandbox",
                        value: (appState.hostSnapshot?.supportsVirtualization == true) ? "Supported" : "Unavailable",
                        detail: "Apple Virtualization.framework",
                        systemImage: "shippingbox"
                    )
                }

                // Compatibility Runtimes with real Install buttons
                ProPanel(
                    "Compatibility runtimes",
                    subtitle: "Install missing runtimes directly or open official vendor distribution portals"
                ) {
                    VStack(spacing: 12) {
                        ForEach(appState.detectedRuntimes) { runtime in
                            runtimeRow(runtime)
                        }

                        // Live install feedback / log output
                        installStatusBanner
                    }
                }

                // Real MetalFX, Frame Generation, Ray Tracing & Path Tracing Capabilities
                ProPanel(
                    "MetalFX & Metal graphics pipeline",
                    subtitle: "Queried directly from your Mac's Metal GPU (\(appState.hostSnapshot?.gpuName ?? "Detecting…"))"
                ) {
                    if let mfx = appState.hostSnapshot?.metalFX {
                        VStack(spacing: 0) {
                            metalCapabilityRow(
                                name: "MetalFX Spatial Upscaling",
                                detail: "Single-frame spatial upscaling via MTLFXSpatialScaler",
                                supported: mfx.supportsSpatialUpscaling
                            )
                            Divider()
                            metalCapabilityRow(
                                name: "MetalFX Temporal Upscaling",
                                detail: "Motion-vector temporal reconstruction via MTLFXTemporalScaler",
                                supported: mfx.supportsTemporalUpscaling
                            )
                            Divider()
                            metalCapabilityRow(
                                name: "MetalFX Frame Generation",
                                detail: "Optical-flow frame interpolation on Apple Silicon Metal 3 GPUs",
                                supported: mfx.supportsFrameGeneration
                            )
                            Divider()
                            metalCapabilityRow(
                                name: "Metal Hardware Ray Tracing",
                                detail: "GPU-accelerated BVH intersection (MTLDevice.supportsRaytracing)",
                                supported: mfx.supportsHardwareRayTracing
                            )
                            Divider()
                            metalCapabilityRow(
                                name: "Metal Path Tracing Pipeline",
                                detail: "Multi-bounce ray/path tracing on Metal 3 + hardware ray tracing GPUs",
                                supported: mfx.supportsPathTracingPipeline
                            )
                        }
                    } else {
                        Text("Inspecting Metal GPU capabilities…")
                            .font(.system(size: 12))
                            .foregroundStyle(ExoticTheme.textMuted)
                    }
                }

                // Storefront Local Discovery
                ProPanel(
                    "Local storefront folders",
                    subtitle: "Detects existing local installations without fake account logins"
                ) {
                    VStack(spacing: 0) {
                        ForEach(appState.storefronts) { sf in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sf.storefrontName)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(ExoticTheme.textPrimary)
                                    Text(sf.detectedPath ?? sf.statusNote)
                                        .font(.system(size: 12))
                                        .foregroundStyle(ExoticTheme.textMuted)
                                }
                                Spacer()
                                StatusIndicator(
                                    label: sf.isAvailable ? "Folder found" : "Not found",
                                    color: sf.isAvailable ? ExoticTheme.statusHealthy : ExoticTheme.textMuted
                                )
                            }
                            .padding(.vertical, 8)
                            if sf.id != appState.storefronts.last?.id {
                                Divider()
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .navigationTitle("Exotic Engine")
    }

    private func runtimeRow(_ runtime: DetectedRuntime) -> some View {
        let isInstallingThis: Bool = {
            if case .installing(let id, _) = appState.runtimeInstallState {
                return id == runtime.id
            }
            return false
        }()

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(runtime.name)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(ExoticTheme.textPrimary)
                    Text(runtime.executablePath ?? "Not installed on this Mac")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(ExoticTheme.textMuted)
                }

                Spacer()

                if runtime.isInstalled {
                    StatusIndicator(
                        label: runtime.version ?? "Installed",
                        color: ExoticTheme.statusHealthy
                    )
                } else if isInstallingThis {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Button("Cancel") {
                            Task { await appState.cancelRuntimeInstall() }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                } else {
                    Button(runtime.id == "gptk" ? "Get GPTK…" : "Install") {
                        Task { await appState.installRuntime(runtime.id) }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ExoticTheme.accent)
                    .controlSize(.small)
                }
            }

            HStack(spacing: 6) {
                capabilityTag("DX9", supported: runtime.capabilities.supportsDX9)
                capabilityTag("DX10", supported: runtime.capabilities.supportsDX10)
                capabilityTag("DX11", supported: runtime.capabilities.supportsDX11)
                capabilityTag("DX12", supported: runtime.capabilities.supportsDX12)
                capabilityTag("Vulkan", supported: runtime.capabilities.supportsVulkan)
                capabilityTag("Metal", supported: runtime.capabilities.supportsMetalTranslation)
            }

            Text(runtime.licensingNote)
                .font(.system(size: 11))
                .foregroundStyle(ExoticTheme.textMuted)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(ExoticTheme.surfaceElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(ExoticTheme.hairline, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var installStatusBanner: some View {
        switch appState.runtimeInstallState {
        case .idle:
            EmptyView()
        case .installing(_, let status):
            VStack(alignment: .leading, spacing: 6) {
                Text(status)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(ExoticTheme.textPrimary)
                if !appState.runtimeInstallLogs.isEmpty {
                    Text(appState.runtimeInstallLogs.suffix(6).joined(separator: "\n"))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(ExoticTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 8).fill(ExoticTheme.deepestSurface))
        case .succeeded(let id):
            StatusIndicator(label: "Installed \(id) and refreshed runtimes", color: ExoticTheme.statusHealthy)
        case .openedExternalPortal(_, let msg):
            Text(msg)
                .font(.system(size: 12))
                .foregroundStyle(ExoticTheme.textSecondary)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 8).fill(ExoticTheme.deepestSurface))
        case .failed(_, let reason):
            Text(reason)
                .font(.system(size: 12))
                .foregroundStyle(ExoticTheme.statusWarning)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 8).fill(ExoticTheme.deepestSurface))
        }
    }

    private func metalCapabilityRow(name: String, detail: String, supported: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(ExoticTheme.textPrimary)
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(ExoticTheme.textMuted)
            }
            Spacer()
            StatusIndicator(
                label: supported ? "Supported" : "Unavailable",
                color: supported ? ExoticTheme.statusHealthy : ExoticTheme.textMuted
            )
        }
        .padding(.vertical, 8)
    }

    private func capabilityTag(_ label: String, supported: Bool) -> some View {
        Text(label)
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(supported ? ExoticTheme.accent.opacity(0.22) : ExoticTheme.surfacePrimary)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(supported ? ExoticTheme.accent.opacity(0.45) : ExoticTheme.hairline, lineWidth: 1)
            )
            .foregroundStyle(supported ? ExoticTheme.accentHighlight : ExoticTheme.textMuted)
    }
}
