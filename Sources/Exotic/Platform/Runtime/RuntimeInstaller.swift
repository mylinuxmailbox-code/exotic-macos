import Foundation
import AppKit

public enum RuntimeInstallState: Sendable, Equatable {
    case idle
    case installing(runtimeID: String, status: String)
    case succeeded(runtimeID: String)
    case openedExternalPortal(runtimeID: String, message: String)
    case failed(runtimeID: String, reason: String)
}

public actor RuntimeInstaller {
    private var activeProcess: Process?

    public init() {}

    public func homebrewPath() -> String? {
        let candidates = ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    public func cancelActiveInstall() {
        if let proc = activeProcess, proc.isRunning {
            proc.terminate()
        }
        activeProcess = nil
    }

    /// Installs supported open-source runtimes via Homebrew (user-initiated) or opens
    /// official Apple Developer distribution portal for license-restricted components.
    public func install(
        runtimeID: String,
        onLog: @escaping @Sendable (String) -> Void
    ) async -> RuntimeInstallState {
        switch runtimeID {
        case "gptk":
            if let url = URL(string: "https://developer.apple.com/games/game-porting-toolkit/") {
                _ = await MainActor.run {
                    NSWorkspace.shared.open(url)
                }
            }
            return .openedExternalPortal(
                runtimeID: runtimeID,
                message: "Opened Apple Developer Game Porting Toolkit portal. Download & install per Apple Developer license, then click Re-Scan."
            )

        case "wine":
            guard let brew = homebrewPath() else {
                if let url = URL(string: "https://brew.sh") {
                    _ = await MainActor.run {
                        NSWorkspace.shared.open(url)
                    }
                }
                return .failed(
                    runtimeID: runtimeID,
                    reason: "Homebrew is not installed. Opened brew.sh — install Homebrew first, then click Install Wine."
                )
            }

            onLog("Running: \(brew) install --cask --no-quarantine wine-stable")
            let process = Process()
            process.executableURL = URL(fileURLWithPath: brew)
            process.arguments = ["install", "--cask", "--no-quarantine", "wine-stable"]

            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            activeProcess = process

            pipe.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                guard !data.isEmpty, let line = String(data: data, encoding: .utf8) else { return }
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    onLog(trimmed)
                }
            }

            do {
                try process.run()
                let status: Int32 = await withCheckedContinuation { continuation in
                    process.terminationHandler = { terminated in
                        pipe.fileHandleForReading.readabilityHandler = nil
                        continuation.resume(returning: terminated.terminationStatus)
                    }
                }
                activeProcess = nil
                if status == 0 {
                    return .succeeded(runtimeID: runtimeID)
                }
                return .failed(runtimeID: runtimeID, reason: "Homebrew exited with status \(status). Check Activity logs for output.")
            } catch {
                activeProcess = nil
                pipe.fileHandleForReading.readabilityHandler = nil
                return .failed(runtimeID: runtimeID, reason: error.localizedDescription)
            }

        default:
            return .failed(runtimeID: runtimeID, reason: "No automated installer registered for runtime \(runtimeID).")
        }
    }
}
