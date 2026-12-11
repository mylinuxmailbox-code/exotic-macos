import Foundation

public enum WindowsArchitecture: String, Codable, Sendable, CaseIterable, Identifiable {
    case win64 = "win64"
    case win32 = "win32"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .win64: return "64-bit (win64)"
        case .win32: return "32-bit (win32)"
        }
    }
}

public struct GameEnvironment: Codable, Sendable, Identifiable, Hashable {
    public let id: UUID
    public var name: String
    public var path: String
    public var architecture: WindowsArchitecture
    public var runtimeIdentifier: String
    public var wineVersion: String
    public var defaultGraphicsBackend: GraphicsBackend
    public var installedDependencies: [String]
    public var createdAt: Date
    public var notes: String

    public init(
        id: UUID = UUID(),
        name: String,
        path: String,
        architecture: WindowsArchitecture = .win64,
        runtimeIdentifier: String = "wine",
        wineVersion: String = "System / External",
        defaultGraphicsBackend: GraphicsBackend = .auto,
        installedDependencies: [String] = [],
        createdAt: Date = Date(),
        notes: String = ""
    ) {
        self.id = id
        self.name = name
        self.path = path
        self.architecture = architecture
        self.runtimeIdentifier = runtimeIdentifier
        self.wineVersion = wineVersion
        self.defaultGraphicsBackend = defaultGraphicsBackend
        self.installedDependencies = installedDependencies
        self.createdAt = createdAt
        self.notes = notes
    }

    public var directoryExists: Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
    }
}
