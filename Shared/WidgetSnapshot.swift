import Foundation

/// What the Home Screen and Lock Screen widgets show. The app writes it for them whenever something changes. It holds only
/// what a widget needs, such as titles, subjects and minutes.
///
/// Everything in the `Shared` folder belongs to both the app and the widgets.
nonisolated struct WidgetSnapshot: Codable, Equatable {
    var children: [Child]
    /// The child open in the app, used when a widget has no child chosen.
    var selectedChildID: UUID?
    /// Upcoming gatherings: the family's own first (going, hosting, saved), then others. Nil in older snapshots.
    var events: [Event]? = nil
    /// Recent chats as the chat list orders them, without locked or blocked chats. Nil in older snapshots.
    var chats: [Chat]? = nil

    /// The child with this id, otherwise the one open in the app, otherwise the first.
    func child(_ id: UUID?) -> Child? {
        children.first { $0.id == id } ?? children.first { $0.id == selectedChildID } ?? children.first
    }

    // MARK: - Children and tasks

    nonisolated struct Child: Codable, Equatable, Identifiable {
        var id: UUID
        var name: String
        var examDate: Date?
        /// Days the family took off, as `Date.dayKey()`.
        var daysOff: [String]
        /// The tasks of the current week by day (`Date.dayKey()`), in the order Home shows them.
        var days: [String: [Task]]

        func tasks(on date: Date) -> [Task] { days[date.dayKey()] ?? [] }

        func isDayOff(_ date: Date) -> Bool { daysOff.contains(date.dayKey()) }

        func daysUntilExam(from date: Date) -> Int? {
            guard let examDate else { return nil }
            let calendar = Calendar.current
            return calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                           to: calendar.startOfDay(for: examDate)).day
        }
    }

    nonisolated struct Task: Codable, Equatable, Identifiable {
        var id: UUID
        var title: String
        var subject: String
        /// SF Symbol for the subject, chosen by the app so the widget looks the same.
        var symbol: String
        var minutes: Int
        var isDone: Bool
        var isRevision: Bool
        /// Which of the app's four subject colours (`SubjectCardPalette.all`) Home uses for this subject.
        var tint: Int
    }

    // MARK: - Gatherings

    nonisolated struct Event: Codable, Equatable, Identifiable {
        /// `Event.storageKey` in the app, because event ids change between launches.
        var id: String
        var title: String
        var start: Date
        var end: Date
        /// "Potheri" or "Online".
        var place: String
        var symbol: String
        var isGoing: Bool
        var isSaved: Bool
        var isHosting: Bool
    }

    // MARK: - Chats

    nonisolated struct Chat: Codable, Equatable, Identifiable {
        var id: UUID
        var title: String
        var initials: String
        var isGroup: Bool
        /// The last message as the chat list shows it ("You: …", "Asha: …").
        var preview: String
        var lastDate: Date?
        var unread: Int
        var isMuted: Bool
        var isPinned: Bool
    }
}
