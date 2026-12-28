import Foundation

/// A reminder one hour before each gathering the family booked or saved.
@MainActor enum GatheringReminders {
    private static let prefix = "gathering-"
    private static var job: Task<Void, Never>?

    /// Replaces all gathering reminders, or only takes them back when `enabled` is false.
    /// A new change stops the job before it and starts once that one has ended.
    static func sync(events: [Event], enabled: Bool) {
        let previous = job
        previous?.cancel()
        job = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            await replaceAll(with: enabled ? events : [])
        }
    }

    private static func replaceAll(with events: [Event]) async {
        let room = await AppNotifications.removeAll(withPrefix: prefix)
        guard await AppNotifications.isAllowed() else { return }
        var seen: Set<String> = []
        let upcoming = events
            .filter { seen.insert($0.storageKey).inserted && reminderTime(for: $0) > .now }
            .sorted { $0.start < $1.start }
        for event in upcoming.prefix(room) {
            guard !Task.isCancelled else { return }
            await AppNotifications.schedule(
                id: prefix + event.id.uuidString,
                title: "Coming up: \(event.title)",
                body: "Starts in one hour · \(event.mode == .online ? "Online" : event.locality)",
                at: reminderTime(for: event))
        }
    }

    private static func reminderTime(for event: Event) -> Date { event.start.addingTimeInterval(-3600) }
}
