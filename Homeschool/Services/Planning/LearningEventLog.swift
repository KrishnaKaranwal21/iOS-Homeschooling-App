import Foundation

/// Each child's learning events, kept on the device in one append-only file per child. Nothing leaves the phone.
@MainActor
final class LearningEventLog {
    private var cache: [UUID: [LearningEvent]] = [:]
    /// Tests turn this off so nothing is written to disk.
    private let persists: Bool

    init(persists: Bool = true) {
        self.persists = persists
    }

    func events(for childID: UUID) -> [LearningEvent] {
        if let cached = cache[childID] { return cached }
        var events: [LearningEvent] = []
        if persists {
            events = LocalArchive.load([LearningEvent].self, category: Self.category(childID), account: Self.account,
                                       decoder: Self.decoder) ?? []
        }
        cache[childID] = events
        return events
    }

    /// Appends events in order. A task planned again right after the family removed it was put back (undo), so it
    /// is logged as restored.
    func record(_ newEvents: [LearningEvent], for childID: UUID) {
        guard !newEvents.isEmpty else { return }
        var events = events(for: childID)
        var lastKind: [UUID: LearningEvent.Kind] = [:]
        for event in events { lastKind[event.taskID] = event.kind }
        for var event in newEvents {
            if event.kind == .planned, lastKind[event.taskID] == .removed { event.kind = .restored }
            lastKind[event.taskID] = event.kind
            events.append(event)
        }
        save(events, for: childID)
    }

    /// Adds a child's saved log from the cloud copy, in time order. Events already on the phone stay as they are.
    func merge(_ saved: [LearningEvent], for childID: UUID) {
        var seen: Set<LearningEvent.ID> = []
        let events = (events(for: childID) + saved)
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.occurredAt < $1.occurredAt }
        save(events, for: childID)
    }

    /// Deletes everything logged for a child, used when the child's profile is removed.
    func removeAll(for childID: UUID) {
        cache[childID] = []
        if persists { LocalArchive.remove(Self.category(childID), account: Self.account) }
    }

    // MARK: - Storage

    private static let account = "local"
    private static func category(_ childID: UUID) -> String { "learningEvents-\(childID.uuidString)" }

    private func save(_ events: [LearningEvent], for childID: UUID) {
        cache[childID] = events
        if persists {
            LocalArchive.save(events, category: Self.category(childID), account: Self.account, encoder: Self.encoder)
        }
    }

    static let encoder = makeEncoder()

    /// RFC 3339 with the device's own offset ("+05:30"), not UTC, so the hour a child learns keeps its local meaning.
    static func makeEncoder() -> JSONEncoder {
        let style = Date.ISO8601FormatStyle(timeZoneSeparator: .colon, timeZone: .current)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.formatted(style))
        }
        return encoder
    }

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
