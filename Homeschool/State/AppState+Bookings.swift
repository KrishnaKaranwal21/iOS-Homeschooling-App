import Foundation

/// Booking places at events. Bookings are kept on this device for each account, and also go to the server when the
/// parent is signed in there.
extension AppState {
    // MARK: - Booking and cancelling

    /// Books places at an event. Nothing is charged: payment isn't built yet.
    func register(_ event: Event, as registrant: Registrant, accompanying: Bool = true, places: Int = 1) {
        guard let index = events.firstIndex(where: { $0.id == event.id }), registrations[event.id] == nil else { return }
        let amountPaid = event.price.map { $0 * places }
        events[index].updateRegistration(true)
        registrations[event.id] = Registration(eventID: event.id, registrant: registrant, registeredAt: .now,
                                               amountPaid: amountPaid, accompanying: accompanying, places: places)
        savedRegistrant = registrant
        storedRegistrant = Self.encode(registrant)
        saveBookings()

        guard let me = AuthService.currentUserID else { return }
        let booking = GatherService.BookingRow(id: UUID(), eventID: event.id, parentID: me, registrant: registrant,
                                               places: places, accompanying: accompanying, amountPaid: amountPaid,
                                               createdAt: nil)
        Task {
            do { try await GatherService.book(booking) } catch { AppLog.failed("Booking", error, in: .gather) }
        }
    }

    /// Free registrations can be cancelled at any time. Paid ones cannot, and are not refunded.
    func canCancel(_ event: Event) -> Bool {
        guard event.isRegistered else { return false }
        let isPaid = registrations[event.id]?.isPaid ?? !event.isFree
        return !isPaid
    }

    /// Cancels a free booking. Returns false when it can't be cancelled.
    @discardableResult
    func cancelRegistration(for event: Event) -> Bool {
        guard canCancel(event), let index = events.firstIndex(where: { $0.id == event.id }),
              events[index].isRegistered else { return false }
        events[index].updateRegistration(false)
        registrations[event.id] = nil
        saveBookings()
        if AuthService.currentUserID != nil {
            Task { try? await GatherService.cancelBooking(eventID: event.id) }
        }
        return true
    }

    // MARK: - Saving and loading

    /// Every account's bookings: account name, then `Event.storageKey`, then the booking.
    var bookingsByAccount: [String: [String: Registration]] {
        get { Self.decode([String: [String: Registration]].self, from: storedBookings) ?? [:] }
        set { storedBookings = Self.encode(newValue) }
    }

    /// Saves this account's bookings. Bookings for events that are no longer in the list are kept.
    private func saveBookings() {
        let accountKey = AccountStore.contentKey(for: account)
        var saved = bookingsByAccount[accountKey] ?? [:]
        for event in events {
            saved[event.storageKey] = registrations[event.id]
        }
        bookingsByAccount[accountKey] = saved
    }

    /// Loads this account's bookings and marks those events as booked. A few sample events are always booked, so there
    /// is something to look at.
    func restoreBookings() {
        let saved = bookingsByAccount[AccountStore.contentKey(for: account)] ?? [:]
        var bookings: [Event.ID: Registration] = [:]
        events = events.map { event in
            let booking = savedBooking(for: event, in: saved) ?? MockData.booking(for: event)
            bookings[event.id] = booking
            var updated = event
            updated.updateRegistration(booking != nil)
            return updated
        }
        registrations = bookings
        saveBookings()
    }

    private func savedBooking(for event: Event, in saved: [String: Registration]) -> Registration? {
        if let booking = saved[event.storageKey] { return booking.forEvent(event.id) }
        // A booking from before the sample gatherings moved is still under the old date's key.
        guard let oldKey = MockData.previousSampleKeys[event.storageKey] else { return nil }
        return saved[oldKey]?.forEvent(event.id)
    }
}
