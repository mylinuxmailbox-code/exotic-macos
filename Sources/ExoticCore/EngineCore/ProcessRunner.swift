import Foundation

public struct RunningSession: Sendable, Identifiable, Equatable {
    public let id: UUID
    public let gameID: UUID
    public let gameTitle: String
    public let pid: Int32
    public let startedAt: Date
    public let runtimePath: String
}

public actor ProcessRunner {
    private var processes: [UUID: Process] = [:]
    private var sessions: [UUID: RunningSession] = [:]

    public init() {}

    public func activeSessions() -> [RunningSession] {
        Array(sessions.values)
    }

    public func isGameRunning(_ gameID: UUID) -> Bool {
        sessions.values.contains { $0.gameID == gameID }
    }

    public func launch(
        game: Game,
        plan: LaunchPlan,
        onExit: @escaping @Sendable (UUID, Int32, String) -> Void
    ) throws -> RunningSession {
        guard !isGameRunning(game.id) else {
            throw EngineError.processAlreadyRunning(gameTitle: game.title)
        }

        let process = Process()
        process.executableURL = plan.runtimeExecutableURL
        process.arguments = plan.arguments
        process.environment = plan.environment
        if FileManager.default.fileExists(atPath: plan.workingDirectoryURL.path) {
            process.currentDirectoryURL = plan.workingDirectoryURL
        }

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        let sessionID = UUID()

        process.terminationHandler = { [weak self] terminated in
            let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            let stdout = String(data: outData, encoding: .utf8) ?? ""
            let stderr = String(data: errData, encoding: .utf8) ?? ""
            let combined = [stdout, stderr]
                .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                .joined(separator: "\n")
            let status = terminated.terminationStatus

            Task {
                await self?.clearSession(sessionID)
                onExit(game.id, status, combined)
            }
        }

        do {
            try process.run()
        } catch {
            throw EngineError.launchFailed(reason: error.localizedDescription)
        }

        let session = RunningSession(
            id: sessionID,
            gameID: game.id,
            gameTitle: game.title,
            pid: process.processIdentifier,
            startedAt: Date(),
            runtimePath: plan.runtimeExecutableURL.path
        )
        processes[sessionID] = process
        sessions[sessionID] = session
        return session
    }

    public func terminate(gameID: UUID) {
        guard let session = sessions.values.first(where: { $0.gameID == gameID }) else { return }
        if let proc = processes[session.id], proc.isRunning {
            proc.terminate()
        }
        clearSession(session.id)
    }

    public func terminateAll() {
        for (_, proc) in processes where proc.isRunning {
            proc.terminate()
        }
        processes.removeAll()
        sessions.removeAll()
    }

    private func clearSession(_ sessionID: UUID) {
        processes.removeValue(forKey: sessionID)
        sessions.removeValue(forKey: sessionID)
    }
}
