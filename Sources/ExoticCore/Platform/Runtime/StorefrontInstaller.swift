import Foundation
import AppKit

public struct DiscoveredSteamApp: Sendable, Identifiable, Equatable {
    public let id: String
    public let appID: String
    public let name: String
    public let installDir: String
}

public enum StorefrontActionResult: Sendable, Equatable {
    case succeeded(message: String)
    case failed(reason: String)
}

/// Handles Steam & Epic Games installation, local manifest scanning, and Legendary CLI setup
/// so users can install and launch storefront games that do not expose a standalone `.exe`.
public actor StorefrontInstaller {
    private let steamSetupURL = URL(string: "https://cdn.akamai.steamstatic.com/client/installer/SteamSetup.exe")!
    private let epicPortalURL = URL(string: "https://store.epicgames.com/download")!

    public init() {}

    public func legendaryPath() -> String? {
        let candidates = ["/opt/homebrew/bin/legendary", "/usr/local/bin/legendary"]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    public func steamExecutablePath(in environment: GameEnvironment) -> String? {
        let candidates = [
            "\(environment.path)/drive_c/Program Files (x86)/Steam/steam.exe",
            "\(environment.path)/drive_c/Program Files/Steam/steam.exe"
        ]
        return candidates.first { FileManager.default.fileExists(atPath: $0) }
    }

    /// Scans a Steam `steamapps` directory for `appmanifest_*.acf` files and extracts AppID + Title.
    public func scanSteamManifests(in directory: URL) -> [DiscoveredSteamApp] {
        let fm = FileManager.default
        let steamappsDir: URL
        if directory.lastPathComponent.lowercased() == "steamapps" {
            steamappsDir = directory
        } else if fm.fileExists(atPath: directory.appendingPathComponent("steamapps").path) {
            steamappsDir = directory.appendingPathComponent("steamapps")
        } else {
            steamappsDir = directory
        }

        guard let files = try? fm.contentsOfDirectory(at: steamappsDir, includingPropertiesForKeys: nil) else {
            return []
        }

        var apps: [DiscoveredSteamApp] = []
        for file in files where file.lastPathComponent.hasPrefix("appmanifest_") && file.pathExtension == "acf" {
            guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
            guard let appID = Self.extractACFValue(key: "appid", from: text),
                  let name = Self.extractACFValue(key: "name", from: text) else {
                continue
            }
            let installDirName = Self.extractACFValue(key: "installdir", from: text) ?? name
            let fullInstallDir = steamappsDir
                .appendingPathComponent("common", isDirectory: true)
                .appendingPathComponent(installDirName, isDirectory: true)
                .path
            apps.append(DiscoveredSteamApp(id: appID, appID: appID, name: name, installDir: fullInstallDir))
        }
        return apps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Downloads the official Windows Steam installer into an Exotic environment and runs it via the active runtime.
    public func installSteam(
        into environment: GameEnvironment,
        runtimeExecutablePath: String?
    ) async -> StorefrontActionResult {
        let installersDir = URL(fileURLWithPath: environment.path, isDirectory: true)
            .appendingPathComponent("drive_c/ExoticInstallers", isDirectory: true)
        let destination = installersDir.appendingPathComponent("SteamSetup.exe")

        do {
            try FileManager.default.createDirectory(at: installersDir, withIntermediateDirectories: true)
            let (tempURL, response) = try await URLSession.shared.download(from: steamSetupURL)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return .failed(reason: "Steam installer download failed (HTTP \(http.statusCode)).")
            }
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.moveItem(at: tempURL, to: destination)
        } catch {
            return .failed(reason: "Could not download SteamSetup.exe: \(error.localizedDescription)")
        }

        guard let runtimePath = runtimeExecutablePath else {
            _ = await MainActor.run {
                NSWorkspace.shared.activateFileViewerSelecting([destination])
            }
            return .succeeded(message: "Downloaded SteamSetup.exe to \(environment.name). Install a compatibility runtime in Exotic Engine to run the installer.")
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: runtimePath)
        process.arguments = [destination.path]
        var env = ProcessInfo.processInfo.environment
        env["WINEPREFIX"] = environment.path
        env["WINEARCH"] = environment.architecture.rawValue
        process.environment = env

        do {
            try process.run()
            return .succeeded(message: "Launched SteamSetup.exe inside \"\(environment.name)\". Complete setup in the Steam window.")
        } catch {
            return .failed(reason: "Downloaded SteamSetup.exe, but failed to launch: \(error.localizedDescription)")
        }
    }

    /// Installs the open-source `legendary` Epic Games CLI via Homebrew.
    public func installLegendaryCLI() async -> StorefrontActionResult {
        let brewCandidates = ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]
        guard let brew = brewCandidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return .failed(reason: "Homebrew is required to install Legendary CLI. Install Homebrew from brew.sh first.")
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: brew)
        process.arguments = ["install", "legendary"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
            let status: Int32 = await withCheckedContinuation { continuation in
                process.terminationHandler = { terminated in
                    continuation.resume(returning: terminated.terminationStatus)
                }
            }
            if status == 0 {
                return .succeeded(message: "Installed Legendary CLI for Epic Games.")
            }
            return .failed(reason: "Homebrew exited with status \(status) while installing legendary.")
        } catch {
            return .failed(reason: error.localizedDescription)
        }
    }

    /// Opens the official Epic Games Store download page for users who prefer the native Windows Epic launcher.
    public func openEpicDownloadPortal() async {
        _ = await MainActor.run {
            NSWorkspace.shared.open(epicPortalURL)
        }
    }

    private static func extractACFValue(key: String, from content: String) -> String? {
        let pattern = "\"\(key)\"\\s+\"([^\"]+)\""
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else {
            return nil
        }
        let range = NSRange(content.startIndex..., in: content)
        guard let match = regex.firstMatch(in: content, options: [], range: range),
              let valueRange = Range(match.range(at: 1), in: content) else {
            return nil
        }
        return String(content[valueRange])
    }
}
