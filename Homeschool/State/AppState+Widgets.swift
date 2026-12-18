import WidgetKit

/// Home Screen and Lock Screen widgets: the app writes each child's week to the shared App Group, and applies ticks
/// made in a widget the same way as ticks in the app.
extension AppState {
    /// Writes the widget snapshot and reloads the widgets when it changed.
    func syncWidgets() {
        let snapshot = WidgetSnapshot.make(children: children, plans: weeklyPlans, selectedChildID: selectedChildID)
        if WidgetStore.save(snapshot) { WidgetCenter.shared.reloadAllTimelines() }
    }

    /// Applies ticks queued by the widgets (logged as the family's), then refreshes the widgets.
    func applyWidgetTicks() {
        let ticks = WidgetStore.pendingTicks()
        guard !ticks.isEmpty else { return }
        for tick in ticks where children.contains(where: { $0.id == tick.childID }) {
            setLearningActivity(tick.taskID, done: tick.isDone, at: tick.at, for: tick.childID)
        }
        WidgetStore.clearTicks(ticks)
        syncWidgets()
    }
}
