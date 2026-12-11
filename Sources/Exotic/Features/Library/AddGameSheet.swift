import ExoticCore
import SwiftUI
import UniformTypeIdentifiers

struct AddGameSheet: View {
    @Bindable var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var launchKind: GameLaunchKind = .executable
    @State private var title = ""
    @State private var selectedExecutableURL: URL?
    @State private var storefrontAppID = ""
    @State private var installDirPath = ""
    @State private var selectedEnvironmentID: UUID?

    @State private var isPickingFile = false
    @State private var isPickingSteamFolder = false
    @State private var discoveredSteamApps: [DiscoveredSteamApp] = []
    @State private var legendaryInstalled = false
    @State private var isInstallingHelper = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add Game to Exotic")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(ExoticTheme.textPrimary)

            Picker("Source", selection: $launchKind) {
                ForEach(GameLaunchKind.allCases) { kind in
                    Text(kind.rawValue).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Form {
                switch launchKind {
                case .executable:
                    executableFields
                case .steam:
                    steamFields
                case .epic:
                    epicFields
                }

                Picker("Environment", selection: $selectedEnvironmentID) {
                    Text("Unassigned").tag(UUID?.none)
                    ForEach(appState.environments) { env in
                        Text("\(env.name) (\(env.architecture.rawValue))").tag(UUID?.some(env.id))
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Add to Library") {
                    submitGame()
                }
                .buttonStyle(.borderedProminent)
                .tint(ExoticTheme.accent)
                .disabled(!canSubmit)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 520)
        .task {
            selectedEnvironmentID = appState.environments.first?.id
            legendaryInstalled = await appState.engine.isLegendaryInstalled()
        }
        .fileImporter(
            isPresented: $isPickingFile,
            allowedContentTypes: [.exe, .item]
        ) { result in
            if case .success(let url) = result {
                selectedExecutableURL = url
                if title.isEmpty {
                    title = url.deletingPathExtension().lastPathComponent
                }
            }
        }
        .fileImporter(
            isPresented: $isPickingSteamFolder,
            allowedContentTypes: [.folder]
        ) { result in
            if case .success(let folderURL) = result {
                Task {
                    discoveredSteamApps = await appState.engine.scanSteamManifests(in: folderURL)
                }
            }
        }
    }

    @ViewBuilder
    private var executableFields: some View {
        TextField("Game Title", text: $title, prompt: Text("e.g. Hades II"))
        LabeledContent("Executable (.exe)") {
            HStack {
                Text(selectedExecutableURL?.lastPathComponent ?? "Not selected")
                    .foregroundStyle(selectedExecutableURL == nil ? ExoticTheme.textMuted : ExoticTheme.textPrimary)
                    .lineLimit(1)
                Button("Choose…") {
                    isPickingFile = true
                }
            }
        }
    }

    @ViewBuilder
    private var steamFields: some View {
        TextField("Game Title", text: $title, prompt: Text("e.g. Counter-Strike 2"))
        TextField("Steam App ID", text: $storefrontAppID, prompt: Text("e.g. 730 (no .exe needed)"))

        HStack(spacing: 8) {
            Button("Scan steamapps folder…") {
                isPickingSteamFolder = true
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            if let envID = selectedEnvironmentID,
               let env = appState.environments.first(where: { $0.id == envID }) {
                Button(isInstallingHelper ? "Downloading Steam…" : "Install Steam in Environment") {
                    isInstallingHelper = true
                    Task {
                        await appState.installSteam(into: env)
                        isInstallingHelper = false
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(isInstallingHelper)
            }
        }

        if !discoveredSteamApps.isEmpty {
            Section("Detected Steam Manifests (click to fill)") {
                ForEach(discoveredSteamApps.prefix(6)) { app in
                    Button {
                        title = app.name
                        storefrontAppID = app.appID
                        installDirPath = app.installDir
                    } label: {
                        HStack {
                            Text(app.name)
                            Spacer()
                            Text("AppID \(app.appID)")
                                .font(.caption.monospaced())
                                .foregroundStyle(ExoticTheme.textMuted)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var epicFields: some View {
        TextField("Game Title", text: $title, prompt: Text("e.g. Rocket League or Fortnite"))
        TextField("Epic App Name / ID", text: $storefrontAppID, prompt: Text("e.g. Fortnite or Legendary app name"))

        HStack(spacing: 8) {
            if legendaryInstalled {
                StatusIndicator(label: "Legendary CLI installed", color: ExoticTheme.statusHealthy)
            } else {
                Button(isInstallingHelper ? "Installing Legendary…" : "Install Legendary CLI") {
                    isInstallingHelper = true
                    Task {
                        legendaryInstalled = await appState.installLegendaryCLI()
                        isInstallingHelper = false
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(ExoticTheme.accent)
                .controlSize(.small)
                .disabled(isInstallingHelper)
            }

            Button("Get Epic Launcher…") {
                Task { await appState.engine.openEpicDownloadPortal() }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    private var canSubmit: Bool {
        switch launchKind {
        case .executable:
            return selectedExecutableURL != nil
        case .steam, .epic:
            return !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !storefrontAppID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private func submitGame() {
        switch launchKind {
        case .executable:
            guard let url = selectedExecutableURL else { return }
            let finalTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? url.deletingPathExtension().lastPathComponent
                : title
            appState.addGame(
                title: finalTitle,
                executableURL: url,
                environmentID: selectedEnvironmentID
            )
        case .steam, .epic:
            appState.addStorefrontGame(
                title: title,
                kind: launchKind,
                appID: storefrontAppID,
                installDirectory: installDirPath,
                environmentID: selectedEnvironmentID
            )
        }
        dismiss()
    }
}
