import ExoticCore
import SwiftUI
import Observation

public enum NavigationSection: String, CaseIterable, Identifiable, Hashable, Sendable {
    case home = "Home"
    case library = "Library"
    case environments = "Environments"
    case engine = "Exotic Engine"
    case performance = "Performance"
    case activity = "Activity"
    case settings = "Settings"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .home: return "house"
        case .library: return "square.grid.2x2"
        case .environments: return "shippingbox"
        case .engine: return "cpu"
        case .performance: return "gauge.with.dots.needle.67percent"
        case .activity: return "list.bullet.rectangle"
        case .settings: return "gearshape"
        }
    }
}

@MainActor
@Observable
public final class AppState {
    public let engine: EngineManager
    public let store: PersistenceStore

    public var selectedSection: NavigationSection = .home
    public var selectedGameID: UUID?
    public var selectedEnvironmentID: UUID?
    public var isInspectorPresented: Bool = true

    public var games: [Game] = []
    public var environments: [GameEnvironment] = []
    public var activities: [ActivityEvent] = []
    public var preferences: ExoticPreferences = ExoticPreferences()

    public var engineHealth: EngineHealthState = .uninitialized
    public var detectedRuntimes: [DetectedRuntime] = []
    public var storefronts: [StorefrontDiscovery] = []
    public var hostSnapshot: HostSystemSnapshot?
    public var telemetryHistory: [SystemTelemetrySample] = []
    public var activeSessions: [RunningSession] = []

    public var isShowingAddGameSheet = false
    public var isShowingCreateEnvironmentSheet = false
    public var isShowingOnboarding = false
    public var lastErrorMessage: String?

    public var runtimeInstallState: RuntimeInstallState = .idle
    public var runtimeInstallLogs: [String] = []
    public var isShowingRuntimeDownloadSheet = false
    public var isBulkInstalling = false
    public var bulkInstallProgress: Double = 0.0
    public var bulkInstallStatusText: String = "Ready to download missing runtimes"
    public var bulkItemStates: [String: String] = [:]
    public var compatibilityReports: [UUID: CompatibilityReport] = [:]
    public var isRunningCompatibilityCheck = false

    private var eventStreamTask: Task<Void, Never>?
    private var telemetryTask: Task<Void, Never>?
    private let maxTelemetryPoints = 60

    public init(
        engine: EngineManager = EngineManager(),
        store: PersistenceStore = PersistenceStore()
    ) {
        self.engine = engine
        self.store = store
    }

    public var selectedGame: Game? {
        guard let selectedGameID else { return nil }
        return games.first { $0.id == selectedGameID }
    }

    public var selectedEnvironment: GameEnvironment? {
        guard let selectedEnvironmentID else { return nil }
        return environments.first { $0.id == selectedEnvironmentID }
    }

    public var latestTelemetry: SystemTelemetrySample? {
        telemetryHistory.last
    }

    public func bootstrap() async {
        do {
            let loaded = try await store.load()
            self.games = loaded.games
            self.environments = loaded.environments
            self.activities = loaded.activities
            self.preferences = loaded.preferences
            if !preferences.hasCompletedOnboarding {
                isShowingOnboarding = true
            }
        } catch {
            lastErrorMessage = error.localizedDescription
        }

        startEventStream()
        self.hostSnapshot = await engine.hostSnapshot()
        self.storefronts = await engine.scanStorefronts()
        await refreshEngine()
        startTelemetryPolling()
    }

    public func refreshEngine() async {
        let (health, runtimes) = await engine.initialize()
        self.engineHealth = health
        self.detectedRuntimes = runtimes
        self.activeSessions = await engine.activeSessions()
    }

    private func startEventStream() {
        eventStreamTask?.cancel()
        eventStreamTask = Task {
            let stream = await engine.events()
            for await event in stream {
                if Task.isCancelled { break }
                self.activities.insert(event, at: 0)
                if self.activities.count > 400 {
                    self.activities.removeLast(self.activities.count - 400)
                }
                self.activeSessions = await engine.activeSessions()
                await persist()
            }
        }
    }

    private func startTelemetryPolling() {
        telemetryTask?.cancel()
        telemetryTask = Task {
            while !Task.isCancelled {
                let sample = await engine.sampleHostTelemetry()
                self.telemetryHistory.append(sample)
                if self.telemetryHistory.count > maxTelemetryPoints {
                    self.telemetryHistory.removeFirst(self.telemetryHistory.count - maxTelemetryPoints)
                }
                let interval = max(0.75, min(10.0, preferences.telemetryIntervalSeconds))
                try? await Task.sleep(for: .seconds(interval))
            }
        }
    }

    public func updateTelemetryInterval(_ seconds: Double) {
        preferences.telemetryIntervalSeconds = seconds
        startTelemetryPolling()
        Task { await persist() }
    }

    public func addStorefrontGame(
        title: String,
        kind: GameLaunchKind,
        appID: String,
        installDirectory: String = "",
        environmentID: UUID?
    ) {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedID = appID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty, !trimmedID.isEmpty else { return }

        let newGame = Game(
            title: trimmedTitle,
            launchKind: kind,
            executablePath: "",
            storefrontAppID: trimmedID,
            installDirectoryPath: installDirectory,
            environmentID: environmentID ?? environments.first?.id,
            sourceStorefront: kind.rawValue,
            profile: GameProfile(preset: preferences.defaultOptimizationPreset)
        )
        games.insert(newGame, at: 0)
        selectedGameID = newGame.id
        activities.insert(
            ActivityEvent(
                severity: .info,
                category: .game,
                title: "Added \(newGame.title) (\(kind.rawValue))",
                detail: "Registered \(kind.rawValue) App ID \(trimmedID).",
                gameID: newGame.id
            ),
            at: 0
        )
        Task { await persist() }
    }

    public func installSteam(into environment: GameEnvironment) async {
        let result = await engine.installSteam(into: environment)
        switch result {
        case .succeeded(let msg): lastErrorMessage = msg
        case .failed(let reason): lastErrorMessage = reason
        }
    }

    public func installLegendaryCLI() async -> Bool {
        let result = await engine.installLegendaryCLI()
        switch result {
        case .succeeded(let msg):
            lastErrorMessage = msg
            return true
        case .failed(let reason):
            lastErrorMessage = reason
            return false
        }
    }

    public func addGame(
        title: String,
        executableURL: URL,
        environmentID: UUID?,
        storefront: String = "Manual"
    ) {
        let installDir = executableURL.deletingLastPathComponent().path
        let newGame = Game(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            executablePath: executableURL.path,
            installDirectoryPath: installDir,
            environmentID: environmentID ?? environments.first?.id,
            sourceStorefront: storefront,
            profile: GameProfile(preset: preferences.defaultOptimizationPreset)
        )
        games.insert(newGame, at: 0)
        selectedGameID = newGame.id
        activities.insert(
            ActivityEvent(
                severity: .info,
                category: .game,
                title: "Added \(newGame.title)",
                detail: "Registered executable at \(newGame.executablePath).",
                gameID: newGame.id
            ),
            at: 0
        )
        Task { await persist() }
    }

    public func updateGame(_ updated: Game) {
        guard let idx = games.firstIndex(where: { $0.id == updated.id }) else { return }
        games[idx] = updated
        Task { await persist() }
    }

    public func deleteGame(_ game: Game) {
        games.removeAll { $0.id == game.id }
        if selectedGameID == game.id {
            selectedGameID = nil
        }
        Task { await persist() }
    }

    public func createEnvironment(
        name: String,
        architecture: WindowsArchitecture,
        backend: GraphicsBackend
    ) async {
        do {
            let env = try await engine.createEnvironmentDirectory(
                name: name,
                baseDirectory: preferences.defaultEnvironmentsDirectory,
                architecture: architecture,
                backend: backend
            )
            environments.append(env)
            selectedEnvironmentID = env.id
            await persist()
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    public func renameEnvironment(_ environment: GameEnvironment, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = environments.firstIndex(where: { $0.id == environment.id }) else { return }
        environments[idx].name = trimmed
        Task { await persist() }
    }

    public func deleteEnvironment(_ environment: GameEnvironment) async {
        do {
            try await engine.deleteEnvironmentDirectory(environment)
            environments.removeAll { $0.id == environment.id }
            for idx in games.indices where games[idx].environmentID == environment.id {
                games[idx].environmentID = nil
            }
            if selectedEnvironmentID == environment.id {
                selectedEnvironmentID = nil
            }
            await persist()
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    public func launchGame(_ game: Game) async {
        guard let envID = game.environmentID,
              let env = environments.first(where: { $0.id == envID }) else {
            lastErrorMessage = "Assign an environment to \"\(game.title)\" before launching."
            return
        }

        do {
            _ = try await engine.launchGame(game, in: env)
            if let idx = games.firstIndex(where: { $0.id == game.id }) {
                games[idx].lastPlayed = Date()
            }
            activeSessions = await engine.activeSessions()
            await persist()
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    public func stopGame(_ game: Game) async {
        await engine.stopGame(game.id, title: game.title)
        activeSessions = await engine.activeSessions()
    }

    public func isGameRunning(_ gameID: UUID) -> Bool {
        activeSessions.contains { $0.gameID == gameID }
    }

    public func installRuntime(_ runtimeID: String) async {
        runtimeInstallLogs = []
        runtimeInstallState = .installing(runtimeID: runtimeID, status: "Starting installation…")
        let result = await engine.installRuntime(id: runtimeID) { [weak self] line in
            Task { @MainActor in
                self?.runtimeInstallLogs.append(line)
                if let count = self?.runtimeInstallLogs.count, count > 80 {
                    self?.runtimeInstallLogs.removeFirst(count - 80)
                }
            }
        }
        runtimeInstallState = result
        await refreshEngine()
    }

    public func cancelRuntimeInstall() async {
        await engine.cancelRuntimeInstall()
        runtimeInstallState = .idle
        isBulkInstalling = false
        bulkInstallStatusText = "Installation cancelled"
    }

    public func downloadAllMissingRuntimes() async {
        let missing = detectedRuntimes.filter { !$0.isInstalled }
        isShowingRuntimeDownloadSheet = true
        runtimeInstallLogs = []
        bulkItemStates = [:]

        for rt in detectedRuntimes {
            bulkItemStates[rt.id] = rt.isInstalled ? "Already installed" : "Queued"
        }

        guard !missing.isEmpty else {
            bulkInstallProgress = 1.0
            bulkInstallStatusText = "All supported runtimes are already installed."
            isBulkInstalling = false
            return
        }

        isBulkInstalling = true
        bulkInstallProgress = 0.08
        let total = Double(missing.count)

        for (index, runtime) in missing.enumerated() {
            if !isBulkInstalling { break }
            bulkItemStates[runtime.id] = "Downloading / installing…"
            bulkInstallStatusText = "Installing \(runtime.name) (\(index + 1) of \(missing.count))…"
            bulkInstallProgress = (Double(index) + 0.25) / total

            let result = await engine.installRuntime(id: runtime.id) { [weak self] line in
                Task { @MainActor in
                    self?.runtimeInstallLogs.append(line)
                    if let count = self?.runtimeInstallLogs.count, count > 120 {
                        self?.runtimeInstallLogs.removeFirst(count - 120)
                    }
                }
            }

            switch result {
            case .succeeded:
                bulkItemStates[runtime.id] = "Installed"
            case .openedExternalPortal(_, let msg):
                bulkItemStates[runtime.id] = "Apple Developer portal opened (manual download required by license)"
                runtimeInstallLogs.append(msg)
            case .failed(_, let reason):
                bulkItemStates[runtime.id] = "Failed: \(reason)"
                runtimeInstallLogs.append(reason)
            case .idle, .installing:
                break
            }
            bulkInstallProgress = Double(index + 1) / total
        }

        await refreshEngine()
        isBulkInstalling = false
        bulkInstallProgress = 1.0
        bulkInstallStatusText = "Runtime check complete."
    }

    public func runCompatibilityCheck(for game: Game) async {
        isRunningCompatibilityCheck = true
        let env = game.environmentID.flatMap { id in environments.first { $0.id == id } }
        let report = await engine.runCompatibilityCheck(for: game, environment: env)
        compatibilityReports[game.id] = report
        isRunningCompatibilityCheck = false
    }

    public func launchInWindowsBottle(_ game: Game) async {
        let result = await engine.openInWindowsBottle(for: game)
        switch result {
        case .launched:
            if let idx = games.firstIndex(where: { $0.id == game.id }) {
                games[idx].lastPlayed = Date()
            }
            await persist()
        case .bottlePreparedNeedsHost(_, let guidance):
            lastErrorMessage = guidance
        case .failed(let reason):
            lastErrorMessage = reason
        }
    }

    public func completeOnboarding() {
        preferences.hasCompletedOnboarding = true
        isShowingOnboarding = false
        Task { await persist() }
    }

    public func resetConfiguration() async {
        try? await store.reset()
        games = []
        environments = []
        activities = []
        preferences = ExoticPreferences()
        selectedGameID = nil
        selectedEnvironmentID = nil
        isShowingOnboarding = true
    }

    public func persist() async {
        let snapshot = PersistedWorkspace(
            games: games,
            environments: environments,
            activities: activities,
            preferences: preferences
        )
        do {
            try await store.save(snapshot)
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }
}
