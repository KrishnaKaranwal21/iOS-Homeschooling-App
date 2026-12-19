import Foundation
import OSLog

private let gatherLog = Logger(subsystem: "KK.Homeschool", category: "gather")

/// Gather on the server: gatherings, bookings and questions come down; hosting, booking, cancelling, asking and
/// answering go up. Without a server session (the on-device prototype) Gather keeps the sample events.
extension AppState {
    /// Replaces the Gather list with the server's, telling the parent about new answers and new questions.
    func syncGather() async {
        guard let me = AuthService.currentUserID else { return }
        let snapshot: GatherService.Snapshot
        do {
            snapshot = try await GatherService.load()
        } catch {
            gatherLog.error("Loading gatherings failed: \(String(describing: error), privacy: .public)")
            return
        }
        let before = events
        let mapped = snapshot.events.map { Self.event(from: $0, me: me, snapshot: snapshot) }
        announceChanges(from: before, to: mapped)
        restoringEvents = true      // server data: no need to archive every change on the phone
        events = mapped.sorted { $0.start < $1.start }
        restoringEvents = false
        LocalArchive.save(events, category: "events", account: eventArchiveAccount)
        registrations = Dictionary(snapshot.bookings.filter { $0.parentID == me }.map { booking in
            (booking.eventID, Registration(eventID: booking.eventID, registrant: booking.registrant,
                                           registeredAt: booking.createdAt ?? .now, amountPaid: booking.amountPaid,
                                           accompanying: booking.accompanying, places: booking.places))
        }, uniquingKeysWith: { first, _ in first })
        syncGatheringReminders()
        syncWidgets()
    }

    /// A server gathering as the app's `Event`.
    static func event(from row: GatherService.EventRow, me: UUID, snapshot: GatherService.Snapshot) -> Event {
        var event = Event(title: row.title, category: row.category, start: row.startsAt, end: row.endsAt,
                          host: row.hostName.isEmpty ? "A Learnook parent" : row.hostName,
                          location: row.location, ages: row.ages, about: row.about, symbol: row.symbol)
        event.id = row.id
        event.kind = Event.Kind(rawValue: row.kind) ?? .gathering
        event.hostRole = row.hostRole
        event.locality = row.locality
        event.country = row.country
        event.mode = row.mode == "online" ? .online : .inPerson
        event.parentPresence = Event.ParentPresence.allCases.first { "\($0)" == row.parentPresence } ?? .required
        event.faqs = row.faqs
        event.price = row.price
        event.coverName = row.coverName
        if let lat = row.latitude, let lon = row.longitude { event.venueCoordinate = EventCoordinate(latitude: lat, longitude: lon) }
        event.isHostedByMe = row.hostID == me
        event.isRegistered = snapshot.bookings.contains { $0.eventID == row.id && $0.parentID == me }
        event.registeredCount = snapshot.counts[row.id] ?? 0
        event.questions = snapshot.questions.filter { $0.eventID == row.id }.map { q in
            var question = EventQuestion(asker: q.askerName.isEmpty ? "A parent" : q.askerName, text: q.question,
                                         date: q.createdAt ?? .now, answer: q.answer, askedByMe: q.askerID == me)
            question.id = q.id
            return question
        }
        return event
    }

    /// The app's `Event` as a server row, for hosting.
    static func row(from event: Event, host: UUID) -> GatherService.EventRow {
        GatherService.EventRow(
            id: event.id, hostID: host, hostName: event.host, hostRole: event.hostRole, title: event.title,
            category: event.category, kind: event.kind.rawValue, startsAt: event.start, endsAt: event.end,
            mode: event.mode == .online ? "online" : "inPerson", locality: event.locality, location: event.location,
            country: event.country, latitude: event.venueCoordinate?.latitude,
            longitude: event.venueCoordinate?.longitude, ages: event.ages,
            parentPresence: "\(event.parentPresence)", about: event.about, faqs: event.faqs, price: event.price,
            symbol: event.symbol, coverName: event.coverName)
    }

    /// New answers to this parent's questions, and new questions on events they host, after the first load.
    private func announceChanges(from before: [Event], to after: [Event]) {
        guard !before.isEmpty else { return }
        for event in after {
            guard let old = before.first(where: { $0.id == event.id }) else { continue }
            for question in event.questions {
                let previous = old.questions.first { $0.id == question.id }
                if question.askedByMe, question.isAnswered, previous.map({ !$0.isAnswered }) ?? false {
                    addNotification(AppNotification(symbol: "checkmark.bubble", title: "\(event.host) answered your question",
                                                    detail: "About “\(event.title)”", time: "Just now", isNew: true,
                                                    action: .openEventQuestions(event.id)))
                } else if event.isHostedByMe, previous == nil, !question.askedByMe {
                    addNotification(AppNotification(symbol: "bubble.left.and.text.bubble.right",
                                                    title: "New question on \(event.title)",
                                                    detail: "\(question.asker): “\(question.text)”", time: "Just now",
                                                    isNew: true, action: .openEventQuestions(event.id)))
                }
            }
        }
    }
}
