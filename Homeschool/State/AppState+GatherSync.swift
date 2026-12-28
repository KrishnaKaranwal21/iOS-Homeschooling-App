import Foundation

/// Gather on the server. Gatherings, bookings and questions come down; hosting, booking, cancelling, asking and
/// answering go up. When nobody is signed in to the server, Gather keeps the sample events.
extension AppState {
    // MARK: - Loading

    /// Replaces the Gather list with the server's, and tells the parent about new answers and new questions.
    func syncGather() async {
        guard let me = AuthService.currentUserID else { return }
        let snapshot: GatherService.Snapshot
        do {
            snapshot = try await GatherService.load()
        } catch {
            AppLog.failed("Loading gatherings", error, in: .gather)
            return
        }

        let before = events
        let after = snapshot.events.map { row in
            var event = Self.event(from: row, me: me, snapshot: snapshot)
            if let old = before.first(where: { $0.id == row.id }) {
                Self.keepPictures(of: old, in: &event, row: row, snapshot: snapshot)
            }
            return event
        }
        announceChanges(from: before, to: after)
        replaceEvents(with: after.sorted { $0.start < $1.start })
        registrations = Self.registrations(from: snapshot.bookings, me: me)
        showFriendBookings(snapshot.friendBookings)
        await loadGatherPictures(snapshot)
        syncGatheringReminders()
        syncWidgets()
    }

    /// This parent's own bookings, by event.
    private static func registrations(from bookings: [GatherService.BookingRow], me: UUID) -> [Event.ID: Registration] {
        let mine = bookings.filter { $0.parentID == me }.map { booking in
            (booking.eventID, Registration(eventID: booking.eventID, registrant: booking.registrant,
                                           registeredAt: booking.createdAt ?? .now, amountPaid: booking.amountPaid,
                                           accompanying: booking.accompanying, places: booking.places))
        }
        return Dictionary(mine, uniquingKeysWith: { first, _ in first })
    }

    /// Notifies about new answers to this parent's questions, and new questions on events they host.
    private func announceChanges(from before: [Event], to after: [Event]) {
        for event in after {
            // On an event this phone hasn't seen before, every question would look new.
            guard let old = before.first(where: { $0.id == event.id }) else { continue }
            for question in event.questions {
                let previous = old.questions.first { $0.id == question.id }
                if question.askedByMe {
                    if let previous, !previous.isAnswered, question.isAnswered { notifyAnswer(on: event) }
                } else if event.isHostedByMe, previous == nil {
                    notifyNewQuestion(question, on: event)
                }
            }
        }
    }

    // MARK: - Connections who booked

    static let joinedSymbol = "calendar.badge.plus"

    /// Shows "Asha joined Clay & create" for each gathering a connection booked, the newest first. Also drops the sample
    /// notifications about gatherings that aren't on the server.
    func showFriendBookings(_ bookings: [GatherService.FriendBooking]) {
        let eventIDs = Set(events.map(\.id))
        notifications.removeAll { item in
            switch item.action {
            case .openEvent(let id), .openEventQuestions(let id): return !eventIDs.contains(id)
            default: return false
            }
        }
        notifications.removeAll { $0.symbol == Self.joinedSymbol }

        var joined: [(date: Date, notification: AppNotification)] = []
        for (eventID, group) in Dictionary(grouping: bookings, by: \.eventID) {
            guard let event = events.first(where: { $0.id == eventID }), !event.isHostedByMe,
                  let latest = group.max(by: { $0.bookedAt < $1.bookedAt }) else { continue }
            joined.append((latest.bookedAt, Self.joinedNotification(for: event, latest: latest, count: group.count)))
        }
        // Each one is added at the top, so the newest has to come last.
        for item in joined.sorted(by: { $0.date < $1.date }) { addNotification(item.notification) }
    }

    private static func joinedNotification(for event: Event, latest: GatherService.FriendBooking,
                                           count: Int) -> AppNotification {
        let firstName = latest.parentName.split(separator: " ").first.map(String.init) ?? "A connection"
        let who: String
        switch count {
        case 1: who = firstName
        case 2: who = "\(firstName) and 1 other"
        default: who = "\(firstName) and \(count - 1) others"
        }
        let yesterday = Date.now.addingTimeInterval(-86_400)
        return AppNotification(
            symbol: joinedSymbol, title: "\(who) joined \(event.title)",
            detail: event.isRegistered ? "You're going too." : "Families you know are going. You might want to join too.",
            time: relativeTime(latest.bookedAt), isNew: latest.bookedAt > yesterday, action: .openEvent(event.id))
    }

    /// "Just now" for the last minute, then "5 minutes ago" and so on.
    static func relativeTime(_ date: Date) -> String {
        guard date <= .now.addingTimeInterval(-60) else { return "Just now" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: .now)
    }

    // MARK: - Pictures

    /// Keeps the pictures this phone already has, so they aren't downloaded again. The host's own pictures also stay
    /// while the server doesn't have them yet.
    private static func keepPictures(of old: Event, in event: inout Event, row: GatherService.EventRow,
                                     snapshot: GatherService.Snapshot) {
        if row.coverPath != nil || old.isHostedByMe { event.coverImage = old.coverImage }
        let photoIDs = Set(snapshot.photos.filter { $0.eventID == row.id }.map(\.id))
        event.photos = old.photos.filter { photoIDs.contains($0.id) || (old.isHostedByMe && photoIDs.isEmpty) }
    }

    /// Downloads the covers and photos this phone doesn't have yet.
    private func loadGatherPictures(_ snapshot: GatherService.Snapshot) async {
        for row in snapshot.events {
            await loadCover(for: row)
            for photo in snapshot.photos where photo.eventID == row.id { await loadPhoto(photo) }
        }
    }

    private func loadCover(for row: GatherService.EventRow) async {
        guard let path = row.coverPath, events.first(where: { $0.id == row.id })?.coverImage == nil,
              let data = await GatherService.picture(path), let image = PickedImage(data: data),
              // Looked up after the download, because the list can change while waiting.
              let index = events.firstIndex(where: { $0.id == row.id }) else { return }
        events[index].coverImage = image
    }

    private func loadPhoto(_ photo: GatherService.PhotoRow) async {
        guard let event = events.first(where: { $0.id == photo.eventID }),
              !event.photos.contains(where: { $0.id == photo.id }),
              let data = await GatherService.picture(photo.path), var image = PickedImage(data: data),
              let index = events.firstIndex(where: { $0.id == photo.eventID }) else { return }
        image.id = photo.id
        events[index].photos.append(image)
    }

    /// Adds a photo to a gathering's gallery, on the server too when signed in.
    func addGatherPhoto(_ photo: PickedImage, to eventID: Event.ID) {
        guard let index = events.firstIndex(where: { $0.id == eventID }) else { return }
        events[index].photos.append(photo)
        guard AuthService.currentUserID != nil else { return }
        Task {
            do {
                try await GatherService.addPhoto(photo.data, id: photo.id, to: eventID)
            } catch {
                AppLog.failed("Photo upload", error, in: .gather)
            }
        }
    }

    // MARK: - Between the app's events and the server's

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
        if let latitude = row.latitude, let longitude = row.longitude {
            event.venueCoordinate = EventCoordinate(latitude: latitude, longitude: longitude)
        }
        event.isHostedByMe = row.hostID == me
        event.isRegistered = snapshot.bookings.contains { $0.eventID == row.id && $0.parentID == me }
        event.registeredCount = snapshot.counts[row.id] ?? 0
        event.questions = snapshot.questions.filter { $0.eventID == row.id }.map { question(from: $0, me: me) }
        return event
    }

    private static func question(from row: GatherService.QuestionRow, me: UUID) -> EventQuestion {
        EventQuestion(id: row.id, asker: row.askerName.isEmpty ? "A parent" : row.askerName, text: row.question,
                      date: row.createdAt ?? .now, answer: row.answer, askedByMe: row.askerID == me)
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
}
