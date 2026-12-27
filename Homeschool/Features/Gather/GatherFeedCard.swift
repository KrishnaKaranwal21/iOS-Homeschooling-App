import SwiftUI

/// One event in the list on the Gather page.
struct GatherFeedCard: View {
    let event: Event
    @Environment(AppState.self) private var state
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showTicket = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            cover
                .overlay(alignment: .topTrailing) { shareAndSave.padding(12) }
            NavigationLink(value: event) { details }
                .buttonStyle(.plain)
            // Only shown once someone is going. There is no "Be the first" line.
            if event.isRegistered || event.registeredCount > 0 { peopleGoing }
        }
        .padding(12)
        .lilacCard(cornerRadius: 28)
        .fullScreenCover(isPresented: $showTicket) { BookingTicketView(event: event) }
        // Looks up where the event is, for the distance on the card.
        .task(id: state.locationService.lastLocation?.timestamp) {
            guard state.usesLiveLocation, state.locationService.lastLocation != nil else { return }
            _ = await state.eventLocations.resolve(event)
        }
    }

    // MARK: - Cover

    private var cover: some View {
        NavigationLink(value: event) {
            EventCover(event: event)
                .aspectRatio(1.87, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("View \(event.title)")
        .overlay(alignment: .topLeading) {
            badge.padding(12).allowsHitTesting(false)
        }
    }

    @ViewBuilder private var badge: some View {
        if event.isHostedByMe {
            EventAttendingBadge(title: "Hosting", symbol: "star.circle.fill", tint: Theme.accent)
        } else if event.isRegistered {
            EventAttendingBadge(title: "Attending")
        }
    }

    private var shareAndSave: some View {
        let isSaved = state.isBookmarked(event)
        return HStack(spacing: 0) {
            ShareLink(item: "\(event.title)\n\(event.shortDateText)\n\(event.location)\nHosted by \(event.host)") {
                Image(systemName: "square.and.arrow.up").frame(width: 42, height: 42)
            }
            .accessibilityLabel("Share \(event.title)")

            Button { state.toggleBookmark(event) } label: {
                Image(systemName: isSaved ? "heart.fill" : "heart")
                    .foregroundStyle(isSaved ? Color(hex: 0xF3A7C3) : .white)
                    .frame(width: 42, height: 42)
            }
            .accessibilityLabel(isSaved ? "Unsave \(event.title)" : "Save \(event.title)")
            .sensoryFeedback(.selection, trigger: isSaved)
        }
        .buttonStyle(.plain)
        .scaledFont(19, maxScale: 1.35)
        .foregroundStyle(.white)
        .background(.black.opacity(0.55), in: .rect(cornerRadius: 14))
    }

    // MARK: - Text

    private var details: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(event.title)
                .scaledFont(18, weight: .semibold, maxScale: 1.35)
                .foregroundStyle(Theme.ink)
                .lineLimit(2, reservesSpace: sizeClass == .regular)
                .multilineTextAlignment(.leading)
            HStack(spacing: 7) {
                Text(event.feedDateText)
                    .scaledFont(12, maxScale: 1.35)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                EventModeBadge(mode: event.mode)
            }
            Text(placeAndHost)
                .scaledFont(12, maxScale: 1.35)
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var placeAndHost: String {
        if event.mode == .online { return "by \(event.host)" }
        return "\(distance ?? event.locality) • by \(event.host)"
    }

    /// How far away the event is, once the family shares its location.
    private var distance: String? {
        guard state.usesLiveLocation else { return nil }
        return state.eventLocations.distanceText(for: event, from: state.locationService.lastLocation)
    }

    private var peopleGoing: some View {
        HStack(spacing: 8) {
            Image(systemName: event.isRegistered ? "checkmark.circle.fill" : "person.2")
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            if event.isRegistered {
                Button("You’re going · View ticket") { showTicket = true }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.accent)
            } else {
                Text("\(event.registeredCount) going")
                    .foregroundStyle(Theme.ink)
            }
            Spacer(minLength: 0)
        }
        .scaledFont(12, weight: .semibold, maxScale: 1.35)
        .frame(minHeight: 24)
    }
}
