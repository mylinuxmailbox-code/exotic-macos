import Foundation

public struct RuntimeCapabilities: Sendable, Equatable, Codable {
    public let supportsDX9: Bool
    public let supportsDX10: Bool
    public let supportsDX11: Bool
    public let supportsDX12: Bool
    public let supportsVulkan: Bool
    public let supportsMetalTranslation: Bool

    public init(
        supportsDX9: Bool,
        supportsDX10: Bool,
        supportsDX11: Bool,
        supportsDX12: Bool,
        supportsVulkan: Bool,
        supportsMetalTranslation: Bool
    ) {
        self.supportsDX9 = supportsDX9
        self.supportsDX10 = supportsDX10
        self.supportsDX11 = supportsDX11
        self.supportsDX12 = supportsDX12
        self.supportsVulkan = supportsVulkan
        self.supportsMetalTranslation = supportsMetalTranslation
    }
}

public struct DetectedRuntime: Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let executablePath: String?
    public let version: String?
    public let isInstalled: Bool
    public let licensingNote: String
    public let capabilities: RuntimeCapabilities

    public init(
        id: String,
        name: String,
        executablePath: String?,
        version: String?,
        isInstalled: Bool,
        licensingNote: String,
        capabilities: RuntimeCapabilities
    ) {
        self.id = id
        self.name = name
        self.executablePath = executablePath
        self.version = version
        self.isInstalled = isInstalled
        self.licensingNote = licensingNote
        self.capabilities = capabilities
    }
}

public protocol RuntimeAdapter: Sendable {
    var identifier: String { get }
    var displayName: String { get }
    var licensingNote: String { get }
    var capabilities: RuntimeCapabilities { get }
    func detect() async -> DetectedRuntime
}

public struct WineRuntimeAdapter: RuntimeAdapter {
    public let identifier = "wine"
    public let displayName = "Wine (External Runtime)"
    public let licensingNote = "LGPL-2.1+. Installed externally via Homebrew or user-supplied Wine distribution; Exotic does not bundle proprietary components."
    public let capabilities = RuntimeCapabilities(
        supportsDX9: true,
        supportsDX10: true,
        supportsDX11: true,
        supportsDX12: false,
        supportsVulkan: true,
        supportsMetalTranslation: false
    )

    private let candidatePaths: [String] = [
        "/opt/homebrew/bin/wine64",
        "/opt/homebrew/bin/wine",
        "/usr/local/bin/wine64",
        "/usr/local/bin/wine",
        "/Applications/Wine Stable.app/Contents/Resources/wine/bin/wine64",
        "/Applications/Wine Staging.app/Contents/Resources/wine/bin/wine64"
    ]

    public init() {}

    public func detect() async -> DetectedRuntime {
        let fm = FileManager.default
        if let found = candidatePaths.first(where: { fm.isExecutableFile(atPath: $0) }) {
            let version = Self.probeVersion(at: found)
            return DetectedRuntime(
                id: identifier,
                name: displayName,
                executablePath: found,
                version: version,
                isInstalled: true,
                licensingNote: licensingNote,
                capabilities: capabilities
            )
        }
        return DetectedRuntime(
            id: identifier,
            name: displayName,
            executablePath: nil,
            version: nil,
            isInstalled: false,
            licensingNote: licensingNote,
            capabilities: capabilities
        )
    }

    private static func probeVersion(at path: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = ["--version"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let out = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return out?.isEmpty == false ? out : nil
        } catch {
            return nil
        }
    }
}

public struct GamePortingToolkitAdapter: RuntimeAdapter {
    public let identifier = "gptk"
    public let displayName = "Apple Game Porting Toolkit (D3DMetal)"
    public let licensingNote = "Subject to Apple Developer license terms. Not redistributed by Exotic; detected only when installed locally by the user."
    public let capabilities = RuntimeCapabilities(
        supportsDX9: false,
        supportsDX10: true,
        supportsDX11: true,
        supportsDX12: true,
        supportsVulkan: false,
        supportsMetalTranslation: true
    )

    private let candidatePaths: [String] = [
        "/opt/homebrew/bin/gameportingtoolkit",
        "/usr/local/bin/gameportingtoolkit",
        "/usr/local/opt/game-porting-toolkit/bin/wine64"
    ]

    public init() {}

    public func detect() async -> DetectedRuntime {
        let fm = FileManager.default
        if let found = candidatePaths.first(where: { fm.isExecutableFile(atPath: $0) }) {
            return DetectedRuntime(
                id: identifier,
                name: displayName,
                executablePath: found,
                version: "Local User Installation",
                isInstalled: true,
                licensingNote: licensingNote,
                capabilities: capabilities
            )
        }
        return DetectedRuntime(
            id: identifier,
            name: displayName,
            executablePath: nil,
            version: nil,
            isInstalled: false,
            licensingNote: licensingNote,
            capabilities: capabilities
        )
    }
}

public struct StorefrontDiscovery: Sendable, Identifiable, Equatable {
    public let id: String
    public let storefrontName: String
    public let detectedPath: String?
    public let isAvailable: Bool
    public let statusNote: String
}

public struct StorefrontScanner: Sendable {
    public init() {}

    public func scanLocalInstallations() -> [StorefrontDiscovery] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path

        let candidates: [(String, String, [String])] = [
            (
                "steam",
                "Steam (Local Library Folders)",
                [
                    "\(home)/Library/Application Support/Steam/steamapps/common",
                    "\(home)/Games/Steam"
                ]
            ),
            (
                "epic",
                "Epic Games (Local Installations)",
                [
                    "\(home)/Games/Heroic",
                    "\(home)/Games/Epic"
                ]
            ),
            (
                "gog",
                "GOG (Local Installations)",
                [
                    "\(home)/Games/GOG",
                    "\(home)/Applications/GOG"
                ]
            )
        ]

        return candidates.map { id, name, paths in
            if let existing = paths.first(where: { fm.fileExists(atPath: $0) }) {
                return StorefrontDiscovery(
                    id: id,
                    storefrontName: name,
                    detectedPath: existing,
                    isAvailable: true,
                    statusNote: "Local folder detected. Import supported Windows executables directly."
                )
            }
            return StorefrontDiscovery(
                id: id,
                storefrontName: name,
                detectedPath: nil,
                isAvailable: false,
                statusNote: "No local installation directory detected. Manual import always available."
            )
        }
    }
}
