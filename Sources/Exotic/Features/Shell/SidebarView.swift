import ExoticCore
import SwiftUI

struct SidebarView: View {
    @Bindable var appState: AppState

    var body: some View {
        List(selection: Binding<NavigationSection?>(
            get: { appState.selectedSection },
            set: { if let section = $0 { appState.selectedSection = section } }
        )) {
            Section {
                ForEach(NavigationSection.allCases) { section in
                    Label(section.rawValue, systemImage: section.systemImage)
                        .tag(section)
                }
            } header: {
                HStack(spacing: 8) {
                    ExoticMarkView(size: 18)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Exotic")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(ExoticTheme.textPrimary)
                        Text("Engine \(EngineManager.engineVersion)")
                            .font(.caption2)
                            .foregroundStyle(ExoticTheme.textMuted)
                    }
                }
                .padding(.bottom, 8)
                .textCase(nil)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 8) {
                Divider()
                HStack {
                    StatusIndicator(
                        label: appState.engineHealth.label,
                        color: statusColor
                    )
                    Spacer()
                }
                if let active = appState.activeSessions.first {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                            .font(.caption2)
                            .foregroundStyle(ExoticTheme.accentHighlight)
                        Text(active.gameTitle)
                            .font(.caption)
                            .foregroundStyle(ExoticTheme.textPrimary)
                            .lineLimit(1)
                    }
                } else {
                    Text(runtimeSummary)
                        .font(.caption2)
                        .foregroundStyle(ExoticTheme.textMuted)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
        .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 270)
    }

    private var statusColor: Color {
        switch appState.engineHealth {
        case .ready: return ExoticTheme.statusHealthy
        case .runtimeRequired, .initializing: return ExoticTheme.statusWarning
        case .error: return ExoticTheme.statusError
        case .uninitialized: return ExoticTheme.textMuted
        }
    }

    private var runtimeSummary: String {
        if let installed = appState.detectedRuntimes.first(where: { $0.isInstalled }) {
            return installed.version ?? installed.name
        }
        return "No local runtime detected"
    }
}
