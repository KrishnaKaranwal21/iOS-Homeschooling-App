import Foundation

/// Gather events: the list, hosting new ones, saved events and reminders.
extension AppState {
    // MARK: - The list of events

    /// Loads this account's events, or the sample ones the first time.
    func restoreEvents() {
        eventsAccountKey = AccountStore.contentKey(for: account)
        let samples = MockData.eventsByDate
        let saved = LocalArchive.load([Event].self, category: "events", account: eventsAccountKey) ?? samples
        let moved = Self.movingPastSamples(saved, catalogue: samples)
        replaceEvents(with: moved.map { Self.withNewCover($0, samples: samples) })
        notifications = MockData.notifications.map(pointingToSavedEvent)
    }

    /// The event as it is now. A page keeps the copy it was opened with, which doesn't change with the list.
    func latest(_ event: Event) -> Event {
        events.first { $0.id == event.id } ?? event
    }

    /// Replaces the whole list and saves it once, instead of after every change.
    func replaceEvents(with newEvents: [Event]) {
        isReplacingEvents = true
        events = newEvents
        isReplacingEvents = false
        saveEvents()
    }

    func saveEvents() {
        LocalArchive.save(events, category: "events", account: eventsAccountKey)
    }

    /// Saved copies of sample gatherings from before they moved (`MockData.sampleMoveDays`) take the new dates.
    /// Gatherings the family hosted are never changed.
    static func movingPastSamples(_ saved: [Event], catalogue: [Event]) -> [Event] {
        saved.map { event in
            guard !event.isHostedByMe, let key = MockData.movedSampleKeys[event.storageKey],
                  let moved = catalogue.first(where: { $0.storageKey == key }) else { return event }
            var updated = event
            updated.start = moved.start
            updated.end = moved.end
            return updated
        }
    }

    /// One sample gathering got a different cover after the first version of the app.
    private static func withNewCover(_ event: Event, samples: [Event]) -> Event {
        guard event.title == "Pond Life Walk",
              let sample = samples.first(where: { $0.storageKey == event.storageKey }) else { return event }
        var updated = event
        updated.coverName = sample.coverName
        return updated
    }

    /// The sample notifications name events by id, and saved events keep the id from the launch that saved them.
    private func pointingToSavedEvent(_ notification: AppNotification) -> AppNotification {
        var updated = notification
        switch notification.action {
        case .openEvent(let id): updated.action = .openEvent(savedID(ofSample: id))
        case .openEventQuestions(let id): updated.action = .openEventQuestions(savedID(ofSample: id))
        default: break
        }
        return updated
    }

    private func savedID(ofSample id: Event.ID) -> Event.ID {
        guard let sample = MockData.events.first(where: { $0.id == id }),
              let saved = events.first(where: { $0.storageKey == sample.storageKey }) else { return id }
        return saved.id
    }

    // MARK: - Hosting

    /// Adds an event to Gather, in date order. An event this parent hosts also goes to the server.
    func add(_ event: Event) {
        events = (events + [event]).sorted { $0.start < $1.start }
        guard event.isHostedByMe else { return }
        if let me = AuthService.currentUserID {
            publish(event, host: me)
        } else {
            simulateIncomingQuestion(for: event.id)
        }
    }

    private func publish(_ event: Event, host: UUID) {
        let row = Self.row(from: event, host: host)
        let cover = event.coverImage?.data
        Task {
            do {
                try await GatherService.host(row)
                if let cover { try await GatherService.uploadCover(cover, for: row.id) }
            } catch {
                AppLog.failed("Hosting", error, in: .gather)
            }
        }
    }

    // MARK: - Saved events and reminders

    var savedEvents: [Event] {
        events.filter { isBookmarked($0) }
    }

    func isBookmarked(_ event: Event) -> Bool {
        bookmarkedKeys.contains(event.storageKey)
    }

    func toggleBookmark(_ event: Event) {
        if isBookmarked(event) {
            bookmarkedKeys.remove(event.storageKey)
        } else {
            bookmarkedKeys.insert(event.storageKey)
        }
        storedBookmarks = Self.encode(bookmarkedKeys.sorted())
    }

    /// Reads saved bookmarks. The ones from before the sample gatherings moved get the new keys.
    static func bookmarks(from data: Data) -> Set<String> {
        movingSampleKeys(Set(decode([String].self, from: data) ?? []))
    }

    static func movingSampleKeys(_ keys: Set<String>) -> Set<String> {
        Set(keys.map { MockData.movedSampleKeys[$0] ?? $0 })
    }

    /// Schedules reminders again for the events the family booked or saved.
    func syncGatheringReminders() {
        GatheringReminders.sync(events: events.filter { $0.isRegistered || isBookmarked($0) },
                                enabled: preferences.notifyGatherings && stage == .main)
    }
}
