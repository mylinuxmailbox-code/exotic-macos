import Foundation

public struct ExoticPreferences: Codable, Sendable, Equatable {
    public var hasCompletedOnboarding: Bool
    public var defaultEnvironmentsDirectory: String
    public var defaultLibraryView: String
    public var telemetryIntervalSeconds: Double
    public var releaseChannel: String
    public var enableVerboseEngineLogs: Bool
    public var defaultOptimizationPreset: OptimizationPreset
    public var showMemoryGraph: Bool
    public var showCPUGraph: Bool
    public var showFrameTimeGraph: Bool

    public init(
        hasCompletedOnboarding: Bool = false,
        defaultEnvironmentsDirectory: String = PersistenceStore.defaultEnvironmentsPath,
        defaultLibraryView: String = "Grid",
        telemetryIntervalSeconds: Double = 1.5,
        releaseChannel: String = "Stable",
        enableVerboseEngineLogs: Bool = false,
        defaultOptimizationPreset: OptimizationPreset = .balanced,
        showMemoryGraph: Bool = true,
        showCPUGraph: Bool = true,
        showFrameTimeGraph: Bool = true
    ) {
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.defaultEnvironmentsDirectory = defaultEnvironmentsDirectory
        self.defaultLibraryView = defaultLibraryView
        self.telemetryIntervalSeconds = telemetryIntervalSeconds
        self.releaseChannel = releaseChannel
        self.enableVerboseEngineLogs = enableVerboseEngineLogs
        self.defaultOptimizationPreset = defaultOptimizationPreset
        self.showMemoryGraph = showMemoryGraph
        self.showCPUGraph = showCPUGraph
        self.showFrameTimeGraph = showFrameTimeGraph
    }
}

public struct PersistedWorkspace: Codable, Sendable {
    public var games: [Game]
    public var environments: [GameEnvironment]
    public var activities: [ActivityEvent]
    public var preferences: ExoticPreferences

    public init(
        games: [Game] = [],
        environments: [GameEnvironment] = [],
        activities: [ActivityEvent] = [],
        preferences: ExoticPreferences = ExoticPreferences()
    ) {
        self.games = games
        self.environments = environments
        self.activities = activities
        self.preferences = preferences
    }
}

public actor PersistenceStore {
    public static var defaultBaseDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return appSupport.appendingPathComponent("Exotic", isDirectory: true)
    }

    public static var defaultEnvironmentsPath: String {
        defaultBaseDirectory.appendingPathComponent("Environments", isDirectory: true).path
    }

    private let storeURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(baseDirectory: URL = PersistenceStore.defaultBaseDirectory) {
        self.storeURL = baseDirectory.appendingPathComponent("workspace.json")
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public func load() throws -> PersistedWorkspace {
        let fm = FileManager.default
        if !fm.fileExists(atPath: storeURL.path) {
            return PersistedWorkspace()
        }
        let data = try Data(contentsOf: storeURL)
        return try decoder.decode(PersistedWorkspace.self, from: data)
    }

    public func save(_ workspace: PersistedWorkspace) throws {
        let fm = FileManager.default
        let dir = storeURL.deletingLastPathComponent()
        if !fm.fileExists(atPath: dir.path) {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        let data = try encoder.encode(workspace)
        try data.write(to: storeURL, options: .atomic)
    }

    public func reset() throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: storeURL.path) {
            try fm.removeItem(at: storeURL)
        }
    }

    public func exportDiagnostics(activities: [ActivityEvent], system: HostSystemSnapshot) throws -> Data {
        struct DiagnosticsBundle: Codable {
            let exportedAt: Date
            let macOSVersion: String
            let architecture: String
            let cpuBrand: String
            let gpuName: String
            let memoryGB: Double
            let events: [ActivityEvent]
        }

        let bundle = DiagnosticsBundle(
            exportedAt: Date(),
            macOSVersion: system.macOSVersion,
            architecture: system.architecture,
            cpuBrand: system.cpuBrand,
            gpuName: system.gpuName,
            memoryGB: system.totalMemoryGB,
            events: activities
        )
        return try encoder.encode(bundle)
    }
}
