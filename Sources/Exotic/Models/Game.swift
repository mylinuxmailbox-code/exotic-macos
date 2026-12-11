import Foundation

public enum OptimizationPreset: String, Codable, Sendable, CaseIterable, Identifiable {
    case balanced = "Balanced"
    case performance = "Performance"
    case custom = "Custom"

    public var id: String { rawValue }

    public var summary: String {
        switch self {
        case .balanced:
            return "Prioritizes runtime stability, standard synchronization, and predictable compatibility."
        case .performance:
            return "Enables supported synchronization (ESYNC/MSYNC), persistent shader caching, and MetalFX upscaling where supported."
        case .custom:
            return "Gives manual control over graphics translation, MetalFX, ray tracing, synchronization, and environment variables."
        }
    }
}

public enum GraphicsBackend: String, Codable, Sendable, CaseIterable, Identifiable {
    case auto = "Automatic"
    case d3dMetal = "D3DMetal (Apple GPTK)"
    case dxvk = "DXVK (Vulkan → MoltenVK)"
    case wineD3D = "WineD3D (OpenGL fallback)"

    public var id: String { rawValue }

    public var supportedAPIs: String {
        switch self {
        case .auto:
            return "Selects best available installed backend"
        case .d3dMetal:
            return "DirectX 11, DirectX 12 → Metal (requires Game Porting Toolkit)"
        case .dxvk:
            return "DirectX 9, 10, 11 → Vulkan → Metal via MoltenVK"
        case .wineD3D:
            return "DirectX 9–11 fallback (broad compatibility, higher overhead)"
        }
    }
}

public enum MetalFXUpscalingMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case off = "Off"
    case spatial = "MetalFX Spatial"
    case temporal = "MetalFX Temporal"

    public var id: String { rawValue }
}

public enum MetalFXQualityPreset: String, Codable, Sendable, CaseIterable, Identifiable {
    case quality = "Quality"
    case balanced = "Balanced"
    case performance = "Performance"

    public var id: String { rawValue }
}

public struct MetalFXConfiguration: Codable, Sendable, Hashable {
    public var upscalingMode: MetalFXUpscalingMode
    public var qualityPreset: MetalFXQualityPreset
    public var enableFrameGeneration: Bool
    public var enableRayTracing: Bool
    public var enablePathTracing: Bool

    public init(
        upscalingMode: MetalFXUpscalingMode = .off,
        qualityPreset: MetalFXQualityPreset = .quality,
        enableFrameGeneration: Bool = false,
        enableRayTracing: Bool = false,
        enablePathTracing: Bool = false
    ) {
        self.upscalingMode = upscalingMode
        self.qualityPreset = qualityPreset
        self.enableFrameGeneration = enableFrameGeneration
        self.enableRayTracing = enableRayTracing
        self.enablePathTracing = enablePathTracing
    }
}

public struct GameProfile: Codable, Sendable, Hashable {
    public var preset: OptimizationPreset
    public var graphicsBackend: GraphicsBackend
    public var metalFX: MetalFXConfiguration
    public var launchArguments: String
    public var environmentVariables: [String: String]
    public var enableShaderCache: Bool
    public var enableEsync: Bool
    public var enableMsync: Bool
    public var enableMetalHUD: Bool
    public var resolutionOverride: String
    public var enableVerboseLogging: Bool

    public init(
        preset: OptimizationPreset = .balanced,
        graphicsBackend: GraphicsBackend = .auto,
        metalFX: MetalFXConfiguration = MetalFXConfiguration(),
        launchArguments: String = "",
        environmentVariables: [String: String] = [:],
        enableShaderCache: Bool = true,
        enableEsync: Bool = true,
        enableMsync: Bool = false,
        enableMetalHUD: Bool = false,
        resolutionOverride: String = "Native",
        enableVerboseLogging: Bool = false
    ) {
        self.preset = preset
        self.graphicsBackend = graphicsBackend
        self.metalFX = metalFX
        self.launchArguments = launchArguments
        self.environmentVariables = environmentVariables
        self.enableShaderCache = enableShaderCache
        self.enableEsync = enableEsync
        self.enableMsync = enableMsync
        self.enableMetalHUD = enableMetalHUD
        self.resolutionOverride = resolutionOverride
        self.enableVerboseLogging = enableVerboseLogging
    }

    public mutating func apply(preset: OptimizationPreset) {
        self.preset = preset
        switch preset {
        case .balanced:
            self.enableShaderCache = true
            self.enableEsync = true
            self.enableMsync = false
            self.enableMetalHUD = false
            self.metalFX.upscalingMode = .off
            self.metalFX.enableFrameGeneration = false
        case .performance:
            self.enableShaderCache = true
            self.enableEsync = true
            self.enableMsync = true
            self.metalFX.upscalingMode = .temporal
            self.metalFX.qualityPreset = .balanced
        case .custom:
            break
        }
    }
}

public enum GameLaunchKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case executable = "Executable (.exe)"
    case steam = "Steam"
    case epic = "Epic Games"

    public var id: String { rawValue }
}

public struct Game: Codable, Sendable, Identifiable, Hashable {
    public let id: UUID
    public var title: String
    public var launchKind: GameLaunchKind
    public var executablePath: String
    public var storefrontAppID: String?
    public var installDirectoryPath: String
    public var environmentID: UUID?
    public var artworkPath: String?
    public var isFavorite: Bool
    public var lastPlayed: Date?
    public var totalPlaytimeSeconds: TimeInterval
    public var sourceStorefront: String
    public var profile: GameProfile
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        launchKind: GameLaunchKind = .executable,
        executablePath: String = "",
        storefrontAppID: String? = nil,
        installDirectoryPath: String = "",
        environmentID: UUID? = nil,
        artworkPath: String? = nil,
        isFavorite: Bool = false,
        lastPlayed: Date? = nil,
        totalPlaytimeSeconds: TimeInterval = 0,
        sourceStorefront: String = "Manual",
        profile: GameProfile = GameProfile(),
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.launchKind = launchKind
        self.executablePath = executablePath
        self.storefrontAppID = storefrontAppID
        self.installDirectoryPath = installDirectoryPath
        self.environmentID = environmentID
        self.artworkPath = artworkPath
        self.isFavorite = isFavorite
        self.lastPlayed = lastPlayed
        self.totalPlaytimeSeconds = totalPlaytimeSeconds
        self.sourceStorefront = sourceStorefront
        self.profile = profile
        self.createdAt = createdAt
    }

    public var executableExists: Bool {
        switch launchKind {
        case .executable:
            return !executablePath.isEmpty && FileManager.default.fileExists(atPath: executablePath)
        case .steam, .epic:
            return !(storefrontAppID?.isEmpty ?? true)
        }
    }
}
