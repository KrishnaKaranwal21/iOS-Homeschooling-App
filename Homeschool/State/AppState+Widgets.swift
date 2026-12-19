import WidgetKit

/// Home Screen and Lock Screen widgets: the app writes each child's week to the shared App Group, and applies ticks
/// made in a widget the same way as ticks in the app.
extension AppState {
    /// Writes the widget snapshot and reloads the widgets when it changed.
    func syncWidgets() {
        var snapshot = WidgetSnapshot.make(children: children, plans: weeklyPlans, selectedChildID: selectedChildID)
        snapshot.events = WidgetSnapshot.events(events, saved: bookmarkedKeys, registered: Set(registrations.keys))
        snapshot.chats = WidgetSnapshot.chats(chats.sortedThreads)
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

    /// Opens what a widget was tapped on: `learnook://today?child=…`, `learnook://event/<key>`, `learnook://chat/<id>`.
    func openWidgetLink(_ url: URL, openTab: (AppTab) -> Void) {
        guard url.scheme == WidgetLink.scheme else { return }
        let value = url.pathComponents.dropFirst().first ?? ""
        switch url.host {
        case "today":
            if let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
                .first(where: { $0.name == "child" })?.value.flatMap(UUID.init(uuidString:)),
               children.contains(where: { $0.id == id }) {
                selectedChildID = id
            }
            openTab(.home)
        case "event":
            // Widgets link by the saved key; push notifications by the server id (with ?questions=1 for Q&A).
            let questions = url.query?.contains("questions=1") == true
            if let event = events.first(where: { $0.storageKey == value || $0.id.uuidString.lowercased() == value.lowercased() }) {
                showEvent(event.id, questions: questions, openTab: openTab)
            } else {
                openTab(.gather)
            }
        case "chat":
            if let id = UUID(uuidString: value),
               let thread = chats.threads.first(where: { $0.id == id || $0.remoteID == id }) {
                chats.pendingOpenID = thread.id
            }
            openTab(.chats)
        case "community":
            openTab(.community)
        default:
            break
        }
    }
}
