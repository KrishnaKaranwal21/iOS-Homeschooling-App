import Foundation

// Compiled into both the app and the widget extension (the `Shared` folder belongs to both targets).

/// What the Home Screen and Lock Screen widgets show: each child's tasks for the current week, written by the app
/// into the shared App Group whenever plans change. Small on purpose: titles, subjects and minutes only.
nonisolated struct WidgetSnapshot: Codable, Equatable {
    nonisolated struct Task: Codable, Equatable, Identifiable {
        var id: UUID
        var title: String
        var subject: String
        /// SF Symbol for the subject, chosen by the app so the widget looks the same.
        var symbol: String
        var minutes: Int
        var isDone: Bool
        var isRevision: Bool
    }

    nonisolated struct Child: Codable, Equatable, Identifiable {
        var id: UUID
        var name: String
        var examDate: Date?
        /// Days the family took off, as `dayKey` strings.
        var daysOff: [String]
        /// Tasks by day (`dayKey`), in the order Home shows them.
        var days: [String: [Task]]

        func tasks(on date: Date, calendar: Calendar = .current) -> [Task] {
            days[WidgetSnapshot.dayKey(date, calendar: calendar)] ?? []
        }

        func isDayOff(_ date: Date, calendar: Calendar = .current) -> Bool {
            daysOff.contains(WidgetSnapshot.dayKey(date, calendar: calendar))
        }

        func daysUntilExam(from date: Date, calendar: Calendar = .current) -> Int? {
            guard let examDate else { return nil }
            return calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                           to: calendar.startOfDay(for: examDate)).day
        }
    }

    var children: [Child]
    /// The child open in the app, used when a widget has no child chosen.
    var selectedChildID: UUID?

    func child(_ id: UUID?) -> Child? {
        children.first { $0.id == id } ?? children.first { $0.id == selectedChildID } ?? children.first
    }

    /// "2026-12-18" in the given calendar.
    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

/// A task ticked (or unticked) in a widget, waiting for the app to apply it the usual way, so it is logged as the
/// family's and counts for Progress and Smart planning like a tick in the app.
nonisolated struct WidgetTick: Codable, Equatable {
    var childID: UUID
    var taskID: UUID
    var isDone: Bool
    var at: Date
}

/// The App Group store shared by the app and the widgets.
nonisolated enum WidgetStore {
    static let appGroup = "group.KK.Homeschool"
    private static let snapshotKey = "widget.snapshot"
    private static let ticksKey = "widget.ticks"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    static func loadSnapshot() -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    /// Saves the snapshot and says whether it changed, so widgets are only reloaded when needed.
    @discardableResult
    static func save(_ snapshot: WidgetSnapshot) -> Bool {
        guard let defaults, let data = try? JSONEncoder().encode(snapshot) else { return false }
        guard defaults.data(forKey: snapshotKey) != data else { return false }
        defaults.set(data, forKey: snapshotKey)
        return true
    }

    static func pendingTicks() -> [WidgetTick] {
        guard let data = defaults?.data(forKey: ticksKey) else { return [] }
        return (try? JSONDecoder().decode([WidgetTick].self, from: data)) ?? []
    }

    /// Called by the widget: flips the task in the snapshot at once (so the widget shows it) and queues the tick.
    static func toggle(taskID: UUID, childID: UUID, at date: Date = .now) {
        guard var snapshot = loadSnapshot(),
              let childIndex = snapshot.children.firstIndex(where: { $0.id == childID }) else { return }
        var isDone = false
        for (key, tasks) in snapshot.children[childIndex].days {
            guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { continue }
            snapshot.children[childIndex].days[key]?[index].isDone.toggle()
            isDone = snapshot.children[childIndex].days[key]?[index].isDone ?? false
        }
        save(snapshot)
        var ticks = pendingTicks()
        // Only the latest state of a task matters.
        ticks.removeAll { $0.taskID == taskID }
        ticks.append(WidgetTick(childID: childID, taskID: taskID, isDone: isDone, at: date))
        defaults?.set(try? JSONEncoder().encode(ticks), forKey: ticksKey)
    }

    /// Called by the app once it has applied `applied`; a tick made in the widget meanwhile stays queued.
    static func clearTicks(_ applied: [WidgetTick]) {
        let left = pendingTicks().filter { !applied.contains($0) }
        if left.isEmpty { defaults?.removeObject(forKey: ticksKey) }
        else { defaults?.set(try? JSONEncoder().encode(left), forKey: ticksKey) }
    }
}
