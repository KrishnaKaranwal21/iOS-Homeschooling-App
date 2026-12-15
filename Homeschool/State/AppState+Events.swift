import SwiftUI

/// Gather events: the catalogue, registrations, bookings and bookmarks.
extension AppState {
    func restoreEvents() {
        restoringEvents = true
        eventArchiveAccount = account.map { AccountStore.normalized($0.email) } ?? "local-family"
        events = (LocalArchive.load([Event].self, category: "events", account: eventArchiveAccount) ?? [])
            .filter { !LegacyFixtures.isFixture($0) }
        restoringEvents = false
        notifications = []
    }

    /// Reschedules reminders for the events the family registered for or saved.
    func syncGatheringReminders() {
        gatheringReminders.sync(events: events.filter { $0.isRegistered || bookmarkedKeys.contains($0.storageKey) },
                                enabled: preferences.notifyGatherings && stage == .main)
    }

    /// Creates a local event booking, updates its attending flag, and persists registrant and booking data; no
    /// payment gateway is called.
    func register(_ event: Event, as registrant: Registrant, accompanying: Bool = true, places: Int = 1) {
        guard let index = events.firstIndex(where: { $0.id == event.id }) else { return }
        guard registrations[event.id] == nil else { return }
        events[index].updateRegistration(true)
        registrations[event.id] = Registration(eventID: event.id, registrant: registrant,
                                               registeredAt: .now,
                                               amountPaid: event.price.map { $0 * places },
                                               accompanying: accompanying, places: places)

        savedRegistrant = registrant
        storedRegistrant = Self.encode(registrant)
        saveBookings()
    }

    /// Free registrations can be cancelled at any time. Paid ones cannot, and are not refunded.
    func canCancel(_ event: Event) -> Bool {
        guard event.isRegistered else { return false }
        return !(registrations[event.id]?.isPaid ?? !event.isFree)
    }

    /// Removes an eligible free booking, updates the event count, and saves the changed booking collection.
    @discardableResult
    func cancelRegistration(for event: Event) -> Bool {
        guard canCancel(event),
              let index = events.firstIndex(where: { $0.id == event.id }), events[index].isRegistered else { return false }
        events[index].updateRegistration(false)
        registrations[event.id] = nil
        saveBookings()
        return true
    }

    /// Derives the account namespace used to separate locally stored event bookings.
    var bookingAccountKey: String {
        account.map { AccountStore.normalized($0.email) } ?? "local-family"
    }

    /// Exposes the encoded account-to-event booking map through a typed computed property.
    var bookingsByAccount: [String: [String: Registration]] {
        get { Self.decode([String: [String: Registration]].self, from: storedBookings) ?? [:] }
        set { storedBookings = Self.encode(newValue) }
    }

    /// Stores current event bookings under stable event keys and the active account while retaining out-of-
    /// catalogue bookings.
    func saveBookings() {
        // Retain bookings for events outside the current catalog as well.
        var saved = bookingsByAccount[bookingAccountKey] ?? [:]
        for event in events {
            // Stores or removes the event booking using its stable title-and-start key rather than its regenerated
            // UUID.
            saved[event.storageKey] = registrations[event.id]
        }
        bookingsByAccount[bookingAccountKey] = saved
    }

    func restoreBookings() {
        registrations = [:]

        let saved = bookingsByAccount[bookingAccountKey] ?? [:]

        for index in events.indices {
            let event = events[index]
            if var booking = saved[event.storageKey] {
                booking = booking.forEvent(event.id)
                registrations[event.id] = booking
                events[index].updateRegistration(true)
            } else {
                events[index].updateRegistration(false)
            }
        }
        saveBookings()
    }

    /// Adds a hosted or supplied event to the local Gather catalogue and preserves chronological ordering.
    func add(_ event: Event) {
        events.append(event)
        events.sort { $0.start < $1.start }
    }

    /// Derives the saved-event list from the current catalogue and bookmark set instead of storing duplicate event
    /// objects.
    var savedEvents: [Event] {
        events.filter { isBookmarked($0) }
    }

    /// Checks a stable event key against the shared saved-event set.
    func isBookmarked(_ event: Event) -> Bool {
        bookmarkedKeys.contains(event.storageKey)
    }

    /// Clears both the observable bookmark set and its locally encoded storage.
    func clearSavedEvents() {
        bookmarkedKeys = []
        storedBookmarks = Self.encode([String]())
    }

    /// Adds or removes the stable event key and saves the sorted bookmark keys for future launches.
    func toggleBookmark(_ event: Event) {
        if !bookmarkedKeys.insert(event.storageKey).inserted {
            bookmarkedKeys.remove(event.storageKey)
        }
        storedBookmarks = Self.encode(bookmarkedKeys.sorted())
    }
}
