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

    private static func category(_ childID: UUID) -> String { "learningEvents-\(childID.uuidString)" }
    private static let account = "local"

    /// RFC 3339 with the device's own offset ("+05:30"), not UTC, so the hour a child learns keeps its local meaning.
    static let encoder: JSONEncoder = {
        let style = Date.ISO8601FormatStyle(timeZoneSeparator: .colon, timeZone: .current)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.formatted(style))
        }
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    func events(for childID: UUID) -> [LearningEvent] {
        if let cached = cache[childID] { return cached }
        let loaded = persists
            ? LocalArchive.load([LearningEvent].self, category: Self.category(childID), account: Self.account,
                                decoder: Self.decoder) ?? []
            : []
        cache[childID] = loaded
        return loaded
    }

    /// Appends events in order. A task planned again right after the family removed it was put back (undo), so it
    /// is logged as restored.
    func record(_ new: [LearningEvent], for childID: UUID) {
        guard !new.isEmpty else { return }
        var all = events(for: childID)
        var lastKind: [UUID: LearningEvent.Kind] = [:]
        for event in all { lastKind[event.taskID] = event.kind }
        for var event in new {
            if event.kind == .planned, lastKind[event.taskID] == .removed { event.kind = .restored }
            lastKind[event.taskID] = event.kind
            all.append(event)
        }
        cache[childID] = all
        if persists {
            LocalArchive.save(all, category: Self.category(childID), account: Self.account, encoder: Self.encoder)
        }
    }

    /// Puts back a child's log exactly as it was saved (restoring from the cloud copy).
    func replace(with saved: [LearningEvent], for childID: UUID) {
        let merged = Dictionary((events(for: childID) + saved).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            .values.sorted { $0.occurredAt < $1.occurredAt }
        cache[childID] = merged
        if persists {
            LocalArchive.save(merged, category: Self.category(childID), account: Self.account, encoder: Self.encoder)
        }
    }

    /// Deletes everything logged for a child, used when the child's profile is removed.
    func removeAll(for childID: UUID) {
        cache[childID] = []
        if persists { LocalArchive.remove(Self.category(childID), account: Self.account) }
    }
}
