import Foundation

public enum EngineError: LocalizedError, Sendable, Equatable {
    case engineNotInitialized
    case executableNotFound(path: String)
    case environmentMissing(name: String)
    case runtimeBinaryNotFound(runtimeName: String)
    case processAlreadyRunning(gameTitle: String)
    case launchFailed(reason: String)
    case environmentCreationFailed(reason: String)
    case persistenceFailed(reason: String)

    public var errorDescription: String? {
        switch self {
        case .engineNotInitialized:
            return "Exotic Engine has not completed initialization."
        case .executableNotFound(let path):
            return "Windows executable not found at path: \(path)"
        case .environmentMissing(let name):
            return "Assigned environment \"\(name)\" could not be located on disk."
        case .runtimeBinaryNotFound(let runtimeName):
            return "Required runtime \"\(runtimeName)\" is not installed on this Mac."
        case .processAlreadyRunning(let gameTitle):
            return "\"\(gameTitle)\" is already running."
        case .launchFailed(let reason):
            return "Failed to launch game process: \(reason)"
        case .environmentCreationFailed(let reason):
            return "Could not create environment: \(reason)"
        case .persistenceFailed(let reason):
            return "Could not save workspace data: \(reason)"
        }
    }

    public var recoverySuggestion: String? {
        switch self {
        case .engineNotInitialized:
            return "Initialize the Exotic Engine from the Engine tab or restart onboarding."
        case .executableNotFound:
            return "Update the executable location in the game's detail inspector."
        case .environmentMissing:
            return "Assign an existing environment or create a new one in Environments."
        case .runtimeBinaryNotFound:
            return "Install Wine (e.g. via Homebrew) or Apple Game Porting Toolkit, then re-scan runtimes in Exotic Engine."
        case .processAlreadyRunning:
            return "Stop the active session before launching another instance."
        case .launchFailed, .environmentCreationFailed, .persistenceFailed:
            return "Review the Activity diagnostics log for stderr output and file permissions."
        }
    }
}
