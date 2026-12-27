import SwiftUI

struct GatherFeedCard: View {
    let event: Event
    @Environment(AppState.self) private var state
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showTicket = false

    private var locationSummary: String {
        if event.mode == .online { return "Online" }
        if state.usesLiveLocation,
           let distance = state.eventLocations.distanceText(for: event, from: state.locationService.lastLocation) {
            return distance
        }
        return event.locality
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .topTrailing) {
                NavigationLink(value: event) {
                    EventCover(event: event)
                        .aspectRatio(1.87, contentMode: .fit)
                        .clipShape(.rect(cornerRadius: 18))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("View \(event.title)")
                .overlay(alignment: .topLeading) {
                    if event.isHostedByMe {
                        EventAttendingBadge(title: "Hosting", symbol: "star.circle.fill", tint: Color(hex: 0x7457C8))
                            .padding(12).allowsHitTesting(false)
                    } else if event.isRegistered {
                        EventAttendingBadge(title: "Attending").padding(12).allowsHitTesting(false)
                    }
                }
                HStack(spacing: 0) {
                    ShareLink(item: "\(event.title)\n\(event.shortDateText)\n\(event.location)\nHosted by \(event.host)") {
                        Image(systemName: "square.and.arrow.up").frame(width: 42, height: 42)
                    }.accessibilityLabel("Share \(event.title)")
                    Button { state.toggleBookmark(event) } label: {
                        Image(systemName: state.isBookmarked(event) ? "heart.fill" : "heart")
                            .foregroundStyle(state.isBookmarked(event) ? Color(hex: 0xF3A7C3) : .white)
                            .frame(width: 42, height: 42)
                    }
                    .accessibilityLabel(state.isBookmarked(event) ? "Unsave \(event.title)" : "Save \(event.title)")
                    .sensoryFeedback(.selection, trigger: state.isBookmarked(event))
                }
                .scaledFont(19, maxScale: 1.35).foregroundStyle(.white)
                .background(.black.opacity(0.55), in: .rect(cornerRadius: 14))
                .buttonStyle(.plain).padding(12)
            }
            NavigationLink(value: event) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(event.title).scaledFont(18, weight: .semibold, maxScale: 1.35)
                        .foregroundStyle(Theme.ink).lineLimit(2, reservesSpace: sizeClass == .regular)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: 7) {
                        Text(event.feedDateText)
                            .scaledFont(12, maxScale: 1.35).foregroundStyle(Theme.secondary)
                            .lineLimit(1).minimumScaleFactor(0.85)
                        EventModeBadge(mode: event.mode)
                    }
                    Text(event.mode == .online ? "by \(event.host)" : "\(locationSummary) • by \(event.host)")
                        .scaledFont(12, maxScale: 1.35).foregroundStyle(Theme.secondary)
                        .lineLimit(1).truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
            // Only shown once someone is going (or you are). No "be the first" prompt, no "Hosting" label here.
            if event.isRegistered || event.registeredCount > 0 {
                HStack(spacing: 8) {
                    Image(systemName: event.isRegistered ? "checkmark.circle.fill" : "person.2")
                        .foregroundStyle(Theme.accent).accessibilityHidden(true)
                    if event.isRegistered {
                        Button("You’re going · View ticket") { showTicket = true }
                            .foregroundStyle(Theme.accent).buttonStyle(.plain)
                    } else {
                        Text("\(event.registeredCount) going")
                            .foregroundStyle(Theme.ink)
                    }
                    Spacer(minLength: 0)
                }
                .scaledFont(12, weight: .semibold, maxScale: 1.35).frame(minHeight: 24)
            }
        }
        .padding(12)
        .background(Theme.surface, in: .rect(cornerRadius: 28))
        .roundedStroke(Theme.lilacBorder, cornerRadius: 28)
        .fullScreenCover(isPresented: $showTicket) { BookingTicketView(event: event) }
        .task(id: state.locationService.lastLocation?.timestamp) {
            guard state.usesLiveLocation, state.locationService.lastLocation != nil else { return }
            _ = await state.eventLocations.resolve(event)
        }
    }
}
