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
        // Pictures already on this phone are kept, so they aren't downloaded again.
        let mapped = snapshot.events.map { row in
            var event = Self.event(from: row, me: me, snapshot: snapshot)
            if let old = before.first(where: { $0.id == row.id }) {
                if row.coverPath != nil || old.isHostedByMe { event.coverImage = old.coverImage }
                let wanted = Set(snapshot.photos.filter { $0.eventID == row.id }.map(\.id))
                event.photos = old.photos.filter { wanted.contains($0.id) || (old.isHostedByMe && wanted.isEmpty) }
            }
            return event
        }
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
        showFriendBookings(snapshot.friendBookings)
        await loadGatherPictures(snapshot)
        syncGatheringReminders()
        syncWidgets()
    }

    /// "Asha joined Clay & create" for each gathering connections booked, newest first. The sample notifications
    /// about gatherings that aren't on the server are dropped.
    func showFriendBookings(_ bookings: [GatherService.FriendBooking]) {
        let ids = Set(events.map(\.id))
        notifications.removeAll { item in
            switch item.action {
            case .openEvent(let id), .openEventQuestions(let id): return !ids.contains(id)
            default: return false
            }
        }
        notifications.removeAll { $0.symbol == Self.joinedSymbol }
        let grouped = Dictionary(grouping: bookings.filter { ids.contains($0.eventID) }, by: \.eventID)
        let items = grouped.compactMap { id, group -> (Date, AppNotification)? in
            guard let event = events.first(where: { $0.id == id }), !event.isHostedByMe else { return nil }
            let sorted = group.sorted { $0.bookedAt > $1.bookedAt }
            let latest = sorted[0]
            let first = latest.parentName.split(separator: " ").first.map(String.init) ?? "A connection"
            let who = sorted.count == 1 ? first : "\(first) and \(sorted.count - 1) other\(sorted.count == 2 ? "" : "s")"
            let detail = event.isRegistered ? "You're going too." : "Families you know are going. You might want to join too."
            return (latest.bookedAt, AppNotification(
                symbol: Self.joinedSymbol, title: "\(who) joined \(event.title)", detail: detail,
                time: Self.relativeTime(latest.bookedAt), isNew: latest.bookedAt > .now.addingTimeInterval(-86_400),
                action: .openEvent(id)))
        }
        // Keep the newest at the top, among the other notifications.
        for (_, item) in items.sorted(by: { $0.0 < $1.0 }) { addNotification(item) }
    }

    static let joinedSymbol = "calendar.badge.plus"

    static func relativeTime(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return date > .now.addingTimeInterval(-60) ? "Just now" : formatter.localizedString(for: date, relativeTo: .now)
    }

    /// Downloads covers and gallery photos this phone doesn't have yet (from the cache when it can).
    func loadGatherPictures(_ snapshot: GatherService.Snapshot) async {
        for row in snapshot.events {
            if let path = row.coverPath, events.first(where: { $0.id == row.id })?.coverImage == nil,
               let data = await GatherService.picture(path), let image = PickedImage(data: data),
               let index = events.firstIndex(where: { $0.id == row.id }) {
                events[index].coverImage = image
            }
            for photo in snapshot.photos where photo.eventID == row.id {
                guard let event = events.first(where: { $0.id == row.id }),
                      !event.photos.contains(where: { $0.id == photo.id }),
                      let data = await GatherService.picture(photo.path), var image = PickedImage(data: data),
                      let index = events.firstIndex(where: { $0.id == row.id }) else { continue }
                image.id = photo.id
                events[index].photos.append(image)
            }
        }
    }

    /// Adds a photo to a gathering's gallery; on the server too when signed in.
    func addGatherPhoto(_ photo: PickedImage, to eventID: Event.ID) {
        guard let index = events.firstIndex(where: { $0.id == eventID }) else { return }
        events[index].photos.append(photo)
        guard AuthService.currentUserID != nil else { return }
        Task {
            do { try await GatherService.addPhoto(photo.data, id: photo.id, to: eventID) }
            catch { print("Learnook gather: photo upload failed: \(error)") }
        }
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
