import ExoticCore
import SwiftUI
import AppKit

struct EnvironmentsView: View {
    @Bindable var appState: AppState
    @State private var renamingEnv: GameEnvironment?
    @State private var renameDraft = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Environments")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(ExoticTheme.textPrimary)
                        Text("Isolated Windows-compatible prefixes managed on your Mac.")
                            .font(.subheadline)
                            .foregroundStyle(ExoticTheme.textSecondary)
                    }
                    Spacer()
                    Button {
                        appState.isShowingCreateEnvironmentSheet = true
                    } label: {
                        Label("New Environment", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ExoticTheme.accent)
                }

                if appState.environments.isEmpty {
                    ProPanel {
                        ContentUnavailableView {
                            Label("No Environments Created", systemImage: "shippingbox")
                        } description: {
                            Text("Create an isolated Windows environment to configure Wine/GPTK runtimes and assign games.")
                        } actions: {
                            Button("Create Environment…") {
                                appState.isShowingCreateEnvironmentSheet = true
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(ExoticTheme.accent)
                        }
                        .frame(minHeight: 180)
                    }
                } else {
                    VStack(spacing: 12) {
                        ForEach(appState.environments) { env in
                            let associatedCount = appState.games.filter { $0.environmentID == env.id }.count
                            let isSelected = appState.selectedEnvironmentID == env.id

                            ProPanel {
                                HStack(alignment: .top, spacing: 14) {
                                    Image(systemName: "shippingbox.fill")
                                        .font(.title2)
                                        .foregroundStyle(ExoticTheme.accentHighlight)
                                        .frame(width: 32)

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 8) {
                                            Text(env.name)
                                                .font(.headline)
                                                .foregroundStyle(ExoticTheme.textPrimary)
                                            Text(env.architecture.displayName)
                                                .font(.caption2.monospaced())
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Capsule().fill(ExoticTheme.surfaceElevated))
                                                .foregroundStyle(ExoticTheme.textSecondary)
                                        }
                                        Text(env.path)
                                            .font(.caption2.monospaced())
                                            .foregroundStyle(ExoticTheme.textMuted)
                                            .lineLimit(1)

                                        HStack(spacing: 14) {
                                            StatusIndicator(
                                                label: env.directoryExists ? "Ready on Disk" : "Directory Missing",
                                                color: env.directoryExists ? ExoticTheme.statusHealthy : ExoticTheme.statusError
                                            )
                                            Text("Graphics: \(env.defaultGraphicsBackend.rawValue)")
                                                .font(.caption)
                                                .foregroundStyle(ExoticTheme.textSecondary)
                                            Text("\(associatedCount) \(associatedCount == 1 ? "game" : "games")")
                                                .font(.caption)
                                                .foregroundStyle(ExoticTheme.textSecondary)
                                        }
                                        .padding(.top, 4)
                                    }

                                    Spacer()

                                    HStack(spacing: 8) {
                                        Button("Reveal") {
                                            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: env.path)])
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)

                                        Button("Rename") {
                                            renamingEnv = env
                                            renameDraft = env.name
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)

                                        Button("Delete", role: .destructive) {
                                            Task { await appState.deleteEnvironment(env) }
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                    }
                                }
                            }
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(isSelected ? ExoticTheme.accent : Color.clear, lineWidth: 1.5)
                            )
                            .onTapGesture {
                                appState.selectedEnvironmentID = env.id
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .navigationTitle("Environments")
        .alert("Rename Environment", isPresented: Binding(
            get: { renamingEnv != nil },
            set: { if !$0 { renamingEnv = nil } }
        )) {
            TextField("Environment Name", text: $renameDraft)
            Button("Save") {
                if let env = renamingEnv {
                    appState.renameEnvironment(env, to: renameDraft)
                }
                renamingEnv = nil
            }
            Button("Cancel", role: .cancel) {
                renamingEnv = nil
            }
        }
    }
}
