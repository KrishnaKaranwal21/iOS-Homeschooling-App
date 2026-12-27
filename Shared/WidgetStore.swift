import Foundation

/// A task ticked or unticked in a widget. The app applies it later like a tick of its own, so it goes into the learning
/// log and counts for Progress and Smart planning.
nonisolated struct WidgetTick: Codable, Equatable {
    var childID: UUID
    var taskID: UUID
    var isDone: Bool
    var at: Date
}

/// The storage that the app and the widgets share (an App Group).
nonisolated enum WidgetStore {
    static let appGroup = "group.KK.Homeschool"
    private static let snapshotKey = "widget.snapshot"
    private static let ticksKey = "widget.ticks"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    // MARK: - Snapshot

    static func loadSnapshot() -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    /// Saves the snapshot. Returns whether it changed, so the widgets only reload when they need to.
    @discardableResult
    static func save(_ snapshot: WidgetSnapshot) -> Bool {
        guard let defaults, let data = try? JSONEncoder().encode(snapshot),
              defaults.data(forKey: snapshotKey) != data else { return false }
        defaults.set(data, forKey: snapshotKey)
        return true
    }

    // MARK: - Ticks made in a widget

    static func pendingTicks() -> [WidgetTick] {
        guard let data = defaults?.data(forKey: ticksKey) else { return [] }
        return (try? JSONDecoder().decode([WidgetTick].self, from: data)) ?? []
    }

    /// Called by the widget. The snapshot changes at once, so the widget shows the tick, and the app gets it the next time
    /// it opens.
    static func toggle(taskID: UUID, childID: UUID, at date: Date = .now) {
        guard var snapshot = loadSnapshot(),
              let child = snapshot.children.firstIndex(where: { $0.id == childID }) else { return }
        var isDone = false
        for (day, tasks) in snapshot.children[child].days {
            guard let task = tasks.firstIndex(where: { $0.id == taskID }) else { continue }
            isDone = !tasks[task].isDone
            snapshot.children[child].days[day]?[task].isDone = isDone
        }
        save(snapshot)
        // Only the latest tick of a task matters.
        let otherTicks = pendingTicks().filter { $0.taskID != taskID }
        save(otherTicks + [WidgetTick(childID: childID, taskID: taskID, isDone: isDone, at: date)])
    }

    /// Called by the app once it has applied these ticks. One made in the widget meanwhile stays.
    static func clearTicks(_ applied: [WidgetTick]) {
        save(pendingTicks().filter { !applied.contains($0) })
    }

    private static func save(_ ticks: [WidgetTick]) {
        let data = ticks.isEmpty ? nil : (try? JSONEncoder().encode(ticks))
        defaults?.set(data, forKey: ticksKey)
    }
}
