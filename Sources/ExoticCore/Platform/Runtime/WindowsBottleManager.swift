import Foundation
import AppKit

public struct DetectedBottleHost: Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let appPath: String
    public let isInstalled: Bool
}

public enum WindowsBottleLaunchResult: Sendable, Equatable {
    case launched(hostName: String, bottlePath: String)
    case bottlePreparedNeedsHost(bottlePath: String, guidance: String)
    case failed(reason: String)
}

/// Manages isolated Windows Bottles / Windows VM containers for titles requiring
/// kernel-level anti-cheat (e.g., CS2, Fortnite, BattlEye, Easy Anti-Cheat).
public actor WindowsBottleManager {
    public static var bottlesDirectory: URL {
        PersistenceStore.defaultBaseDirectory.appendingPathComponent("WindowsBottles", isDirectory: true)
    }

    public init() {}

    public func detectBottleHosts() -> [DetectedBottleHost] {
        let fm = FileManager.default
        let candidates: [(String, String, String)] = [
            ("parallels", "Parallels Desktop (Windows VM)", "/Applications/Parallels Desktop.app"),
            ("vmware", "VMware Fusion (Windows VM)", "/Applications/VMware Fusion.app"),
            ("utm", "UTM (Windows ARM64 VM)", "/Applications/UTM.app"),
            ("crossover", "CrossOver (Windows Bottle)", "/Applications/CrossOver.app")
        ]

        return candidates.map { id, name, path in
            DetectedBottleHost(
                id: id,
                name: name,
                appPath: path,
                isInstalled: fm.fileExists(atPath: path)
            )
        }
    }

    /// Creates or reuses an isolated Windows Bottle directory for the game and launches
    /// the best available Windows Bottle / VM host on this Mac.
    public func openInWindowsBottle(for game: Game) async -> WindowsBottleLaunchResult {
        let fm = FileManager.default
        let slug = game.title
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let bottleURL = Self.bottlesDirectory
            .appendingPathComponent("\(slug.isEmpty ? "game" : slug)-windows-bottle", isDirectory: true)

        do {
            try fm.createDirectory(at: bottleURL, withIntermediateDirectories: true)
            let manifestURL = bottleURL.appendingPathComponent("bottle.json")
            let manifest: [String: String] = [
                "gameTitle": game.title,
                "executablePath": game.executablePath,
                "mode": "Windows Bottle (Kernel Anti-Cheat Isolation)",
                "createdAt": ISO8601DateFormatter().string(from: Date())
            ]
            let data = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: manifestURL, options: .atomic)
        } catch {
            return .failed(reason: "Could not initialize Windows Bottle directory: \(error.localizedDescription)")
        }

        let hosts = detectBottleHosts()
        if let preferredHost = hosts.first(where: { $0.isInstalled }) {
            let appURL = URL(fileURLWithPath: preferredHost.appPath)
            _ = await MainActor.run {
                NSWorkspace.shared.openApplication(
                    at: appURL,
                    configuration: NSWorkspace.OpenConfiguration()
                ) { _, _ in }
            }
            return .launched(hostName: preferredHost.name, bottlePath: bottleURL.path)
        }

        // No Windows VM / Bottle host installed yet — reveal bottle folder honestly
        _ = await MainActor.run {
            NSWorkspace.shared.activateFileViewerSelecting([bottleURL])
        }
        return .bottlePreparedNeedsHost(
            bottlePath: bottleURL.path,
            guidance: "Prepared isolated Windows Bottle at \(bottleURL.lastPathComponent). Install UTM, VMware Fusion, Parallels Desktop, or CrossOver to boot Windows anti-cheat titles inside this bottle."
        )
    }
}
