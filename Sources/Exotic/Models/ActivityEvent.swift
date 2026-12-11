import Foundation

public enum EventSeverity: String, Codable, Sendable, CaseIterable, Identifiable {
    case info = "Info"
    case warning = "Warning"
    case error = "Error"

    public var id: String { rawValue }
}

public enum EventCategory: String, Codable, Sendable, CaseIterable, Identifiable {
    case engine = "Engine"
    case runtime = "Runtime"
    case game = "Game"
    case environment = "Environment"
    case system = "System"

    public var id: String { rawValue }
}

public struct ActivityEvent: Codable, Sendable, Identifiable, Hashable {
    public let id: UUID
    public let timestamp: Date
    public let severity: EventSeverity
    public let category: EventCategory
    public let title: String
    public let detail: String
    public let technicalOutput: String?
    public let gameID: UUID?

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        severity: EventSeverity,
        category: EventCategory,
        title: String,
        detail: String,
        technicalOutput: String? = nil,
        gameID: UUID? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.severity = severity
        self.category = category
        self.title = title
        self.detail = detail
        self.technicalOutput = technicalOutput
        self.gameID = gameID
    }
}
