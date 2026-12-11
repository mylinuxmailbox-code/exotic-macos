import Foundation

public enum EngineHealthState: Sendable, Equatable {
    case uninitialized
    case initializing
    case ready(runtimeName: String)
    case runtimeRequired
    case error(String)

    public var label: String {
        switch self {
        case .uninitialized: return "Not Initialized"
        case .initializing: return "Initializing"
        case .ready(let name): return "Ready · \(name)"
        case .runtimeRequired: return "Runtime Required"
        case .error: return "Attention Needed"
        }
    }

    public var isHealthy: Bool {
        if case .ready = self { return true }
        return false
    }
}

public actor EngineManager {
    public static let engineVersion = "0.9.0-alpha"

    private let adapters: [any RuntimeAdapter]
    private let processRunner: ProcessRunner
    private let planner: OptimizationPlanner
    private let systemInfo: SystemInfoProvider
    private let storefrontScanner: StorefrontScanner
    private let runtimeInstaller: RuntimeInstaller
    private let compatibilitySandbox: CompatibilitySandbox
    private let windowsBottleManager: WindowsBottleManager
    private let storefrontInstaller: StorefrontInstaller

    private var health: EngineHealthState = .uninitialized
    private var detectedRuntimes: [DetectedRuntime] = []
    private var eventContinuations: [UUID: AsyncStream<ActivityEvent>.Continuation] = [:]

    public init(
        adapters: [any RuntimeAdapter] = [GamePortingToolkitAdapter(), WineRuntimeAdapter()],
        processRunner: ProcessRunner = ProcessRunner(),
        planner: OptimizationPlanner = OptimizationPlanner(),
        systemInfo: SystemInfoProvider = SystemInfoProvider(),
        storefrontScanner: StorefrontScanner = StorefrontScanner(),
        runtimeInstaller: RuntimeInstaller = RuntimeInstaller(),
        compatibilitySandbox: CompatibilitySandbox = CompatibilitySandbox(),
        windowsBottleManager: WindowsBottleManager = WindowsBottleManager(),
        storefrontInstaller: StorefrontInstaller = StorefrontInstaller()
    ) {
        self.adapters = adapters
        self.processRunner = processRunner
        self.planner = planner
        self.systemInfo = systemInfo
        self.storefrontScanner = storefrontScanner
        self.runtimeInstaller = runtimeInstaller
        self.compatibilitySandbox = compatibilitySandbox
        self.windowsBottleManager = windowsBottleManager
        self.storefrontInstaller = storefrontInstaller
    }

    public func events() -> AsyncStream<ActivityEvent> {
        let id = UUID()
        return AsyncStream { continuation in
            eventContinuations[id] = continuation
            continuation.onTermination = { @Sendable _ in
                Task { await self.removeContinuation(id) }
            }
        }
    }

    private func removeContinuation(_ id: UUID) {
        eventContinuations.removeValue(forKey: id)
    }

    private func emit(_ event: ActivityEvent) {
        for continuation in eventContinuations.values {
            continuation.yield(event)
        }
    }

    public func currentHealth() -> EngineHealthState {
        health
    }

    public func runtimes() -> [DetectedRuntime] {
        detectedRuntimes
    }

    public func hostSnapshot() async -> HostSystemSnapshot {
        await systemInfo.readHostSnapshot()
    }

    public func sampleHostTelemetry() async -> SystemTelemetrySample {
        await systemInfo.sampleTelemetry()
    }

    public func scanStorefronts() -> [StorefrontDiscovery] {
        storefrontScanner.scanLocalInstallations()
    }

    public func activeSessions() async -> [RunningSession] {
        await processRunner.activeSessions()
    }

    /// Initializes the Exotic Engine by probing actual installed macOS compatibility runtimes.
    /// Never simulates a successful runtime when none is installed.
    public func initialize() async -> (EngineHealthState, [DetectedRuntime]) {
        health = .initializing
        emit(
            ActivityEvent(
                severity: .info,
                category: .engine,
                title: "Engine Initialization Started",
                detail: "Scanning macOS environment for supported compatibility runtimes."
            )
        )

        var results: [DetectedRuntime] = []
        for adapter in adapters {
            let detected = await adapter.detect()
            results.append(detected)
        }
        detectedRuntimes = results

        if let preferred = results.first(where: { $0.isInstalled }) {
            health = .ready(runtimeName: preferred.name)
            emit(
                ActivityEvent(
                    severity: .info,
                    category: .runtime,
                    title: "Runtime Verified",
                    detail: "Detected \(preferred.name) at \(preferred.executablePath ?? "unknown path")."
                )
            )
        } else {
            health = .runtimeRequired
            emit(
                ActivityEvent(
                    severity: .warning,
                    category: .runtime,
                    title: "No Compatibility Runtime Installed",
                    detail: "Neither Apple Game Porting Toolkit nor Wine was found on this Mac. Install a supported runtime to launch Windows executables."
                )
            )
        }

        return (health, detectedRuntimes)
    }

    public func createEnvironmentDirectory(
        name: String,
        baseDirectory: String,
        architecture: WindowsArchitecture,
        backend: GraphicsBackend
    ) throws -> GameEnvironment {
        let sanitized = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sanitized.isEmpty else {
            throw EngineError.environmentCreationFailed(reason: "Environment name cannot be empty.")
        }

        let slug = sanitized
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let envID = UUID()
        let folderName = "\(slug.isEmpty ? "env" : slug)-\(envID.uuidString.prefix(6))"
        let envURL = URL(fileURLWithPath: baseDirectory, isDirectory: true)
            .appendingPathComponent(folderName, isDirectory: true)

        do {
            try FileManager.default.createDirectory(at: envURL, withIntermediateDirectories: true)
            let driveC = envURL.appendingPathComponent("drive_c", isDirectory: true)
            try FileManager.default.createDirectory(at: driveC, withIntermediateDirectories: true)
        } catch {
            throw EngineError.environmentCreationFailed(reason: error.localizedDescription)
        }

        let runtimeID = detectedRuntimes.first(where: { $0.isInstalled })?.id ?? "wine"
        let wineVer = detectedRuntimes.first(where: { $0.isInstalled })?.version ?? "External / Not Installed"

        let created = GameEnvironment(
            id: envID,
            name: sanitized,
            path: envURL.path,
            architecture: architecture,
            runtimeIdentifier: runtimeID,
            wineVersion: wineVer,
            defaultGraphicsBackend: backend
        )

        emit(
            ActivityEvent(
                severity: .info,
                category: .environment,
                title: "Environment Created",
                detail: "Created isolated environment \"\(created.name)\" (\(architecture.rawValue)) at \(created.path)."
            )
        )
        return created
    }

    public func deleteEnvironmentDirectory(_ environment: GameEnvironment) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: environment.path) {
            try fm.removeItem(atPath: environment.path)
        }
        emit(
            ActivityEvent(
                severity: .info,
                category: .environment,
                title: "Environment Removed",
                detail: "Safely deleted environment \"\(environment.name)\"."
            )
        )
    }

    public func launchGame(_ game: Game, in environment: GameEnvironment) async throws -> RunningSession {
        if game.launchKind == .executable {
            guard FileManager.default.fileExists(atPath: game.executablePath) else {
                let err = EngineError.executableNotFound(path: game.executablePath)
                emit(
                    ActivityEvent(
                        severity: .error,
                        category: .game,
                        title: "Launch Failed — Missing Executable",
                        detail: err.localizedDescription,
                        gameID: game.id
                    )
                )
                throw err
            }
        } else if game.storefrontAppID?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true {
            let err = EngineError.launchFailed(reason: "Missing \(game.launchKind.rawValue) App ID.")
            emit(
                ActivityEvent(
                    severity: .error,
                    category: .game,
                    title: "Launch Failed — Missing App ID",
                    detail: err.localizedDescription,
                    gameID: game.id
                )
            )
            throw err
        }

        guard environment.directoryExists else {
            let err = EngineError.environmentMissing(name: environment.name)
            emit(
                ActivityEvent(
                    severity: .error,
                    category: .environment,
                    title: "Launch Failed — Missing Environment",
                    detail: err.localizedDescription,
                    gameID: game.id
                )
            )
            throw err
        }

        let matchedRuntime = detectedRuntimes.first(where: { $0.id == environment.runtimeIdentifier && $0.isInstalled })
            ?? detectedRuntimes.first(where: { $0.isInstalled })

        guard let runtimePath = matchedRuntime?.executablePath else {
            let err = EngineError.runtimeBinaryNotFound(runtimeName: environment.runtimeIdentifier)
            emit(
                ActivityEvent(
                    severity: .error,
                    category: .runtime,
                    title: "Launch Blocked — Runtime Not Installed",
                    detail: "\(err.localizedDescription) \(err.recoverySuggestion ?? "")",
                    gameID: game.id
                )
            )
            throw err
        }

        let plan = planner.buildLaunchPlan(
            game: game,
            environment: environment,
            runtimeExecutablePath: runtimePath
        )

        let session = try await processRunner.launch(game: game, plan: plan) { [weak self] exitedGameID, status, output in
            Task {
                await self?.emit(
                    ActivityEvent(
                        severity: status == 0 ? .info : .warning,
                        category: .game,
                        title: status == 0 ? "\(game.title) Exited" : "\(game.title) Exited (Code \(status))",
                        detail: "Process terminated with exit code \(status).",
                        technicalOutput: output.isEmpty ? nil : output,
                        gameID: exitedGameID
                    )
                )
            }
        }

        emit(
            ActivityEvent(
                severity: .info,
                category: .game,
                title: "Launched \(game.title)",
                detail: "Started PID \(session.pid) via \(matchedRuntime?.name ?? "Runtime") in environment \"\(environment.name)\".",
                technicalOutput: plan.appliedOptimizations.joined(separator: "\n"),
                gameID: game.id
            )
        )

        return session
    }

    public func stopGame(_ gameID: UUID, title: String) async {
        await processRunner.terminate(gameID: gameID)
        emit(
            ActivityEvent(
                severity: .info,
                category: .game,
                title: "Stopped \(title)",
                detail: "Sent termination signal to active game process.",
                gameID: gameID
            )
        )
    }

    public func installRuntime(
        id runtimeID: String,
        onLog: @escaping @Sendable (String) -> Void
    ) async -> RuntimeInstallState {
        emit(
            ActivityEvent(
                severity: .info,
                category: .runtime,
                title: "Installing Runtime (\(runtimeID))",
                detail: "User initiated runtime installation."
            )
        )
        let result = await runtimeInstaller.install(runtimeID: runtimeID, onLog: onLog)
        switch result {
        case .succeeded:
            emit(
                ActivityEvent(
                    severity: .info,
                    category: .runtime,
                    title: "Runtime Installed",
                    detail: "Successfully installed \(runtimeID). Re-scanning runtimes."
                )
            )
            _ = await initialize()
        case .openedExternalPortal(_, let msg):
            emit(
                ActivityEvent(
                    severity: .info,
                    category: .runtime,
                    title: "External Installer Portal Opened",
                    detail: msg
                )
            )
        case .failed(_, let reason):
            emit(
                ActivityEvent(
                    severity: .warning,
                    category: .runtime,
                    title: "Runtime Installation Incomplete",
                    detail: reason
                )
            )
        case .idle, .installing:
            break
        }
        return result
    }

    public func cancelRuntimeInstall() async {
        await runtimeInstaller.cancelActiveInstall()
    }

    public func runCompatibilityCheck(
        for game: Game,
        environment: GameEnvironment?
    ) async -> CompatibilityReport {
        let host = await systemInfo.readHostSnapshot()
        let report = await compatibilitySandbox.evaluate(
            game: game,
            environment: environment,
            runtimes: detectedRuntimes,
            host: host
        )
        emit(
            ActivityEvent(
                severity: report.verdict == .blocked ? .warning : .info,
                category: .game,
                title: "Sandbox Check: \(game.title) — \(report.verdict.rawValue)",
                detail: report.summary,
                technicalOutput: "Arch: \(report.detectedArchitecture)\nAPIs: \(report.detectedGraphicsAPIs.joined(separator: ", "))\nVM: \(report.sandboxVMStatus)",
                gameID: game.id
            )
        )
        return report
    }

    public func openInWindowsBottle(for game: Game) async -> WindowsBottleLaunchResult {
        let result = await windowsBottleManager.openInWindowsBottle(for: game)
        switch result {
        case .launched(let hostName, let bottlePath):
            emit(
                ActivityEvent(
                    severity: .info,
                    category: .game,
                    title: "Opened \(game.title) in Windows Bottle",
                    detail: "Launched \(hostName) with isolated bottle at \(bottlePath).",
                    gameID: game.id
                )
            )
        case .bottlePreparedNeedsHost(let bottlePath, let guidance):
            emit(
                ActivityEvent(
                    severity: .warning,
                    category: .environment,
                    title: "Windows Bottle Prepared for \(game.title)",
                    detail: guidance,
                    technicalOutput: bottlePath,
                    gameID: game.id
                )
            )
        case .failed(let reason):
            emit(
                ActivityEvent(
                    severity: .error,
                    category: .environment,
                    title: "Windows Bottle Failed",
                    detail: reason,
                    gameID: game.id
                )
            )
        }
        return result
    }

    public func isLegendaryInstalled() async -> Bool {
        await storefrontInstaller.legendaryPath() != nil
    }

    public func scanSteamManifests(in directory: URL) async -> [DiscoveredSteamApp] {
        await storefrontInstaller.scanSteamManifests(in: directory)
    }

    public func installSteam(into environment: GameEnvironment) async -> StorefrontActionResult {
        let runtimePath = detectedRuntimes.first(where: { $0.isInstalled })?.executablePath
        let result = await storefrontInstaller.installSteam(into: environment, runtimeExecutablePath: runtimePath)
        switch result {
        case .succeeded(let msg):
            emit(ActivityEvent(severity: .info, category: .runtime, title: "Steam Setup", detail: msg))
        case .failed(let reason):
            emit(ActivityEvent(severity: .error, category: .runtime, title: "Steam Setup Failed", detail: reason))
        }
        return result
    }

    public func installLegendaryCLI() async -> StorefrontActionResult {
        let result = await storefrontInstaller.installLegendaryCLI()
        switch result {
        case .succeeded(let msg):
            emit(ActivityEvent(severity: .info, category: .runtime, title: "Legendary CLI Installed", detail: msg))
        case .failed(let reason):
            emit(ActivityEvent(severity: .warning, category: .runtime, title: "Legendary CLI Setup", detail: reason))
        }
        return result
    }

    public func openEpicDownloadPortal() async {
        await storefrontInstaller.openEpicDownloadPortal()
    }

    public func shutdown() async {
        await processRunner.terminateAll()
        emit(
            ActivityEvent(
                severity: .info,
                category: .engine,
                title: "Engine Shut Down",
                detail: "All active processes terminated cleanly."
            )
        )
    }
}
