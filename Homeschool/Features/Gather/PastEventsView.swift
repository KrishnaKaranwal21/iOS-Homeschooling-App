import SwiftUI

// MARK: - PastEventsView

/// The events this family went to, the latest first.
struct PastEventsView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let events = state.events
            .filter { state.registrations[$0.id] != nil && $0.end < .now }
            .sorted { $0.start > $1.start }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Past events").pageTitle()
                    Text("Look back at the gatherings and workshops that have taken place.").pageSubtitle()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 4)

                if events.isEmpty {
                    ContentUnavailableView("No past events yet", systemImage: "clock.arrow.circlepath",
                                           description: Text("Events will appear here once they have finished."))
                        .padding(.top, 40)
                }
                ForEach(events) { event in
                    NavigationLink(value: event) { PastEventCard(event: event) }
                        .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .background(Theme.background)
        .navigationTitle("Past events")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Event.self) { EventDetailView(event: $0) }
    }
}

// MARK: - PastEventCard

private struct PastEventCard: View {
    let event: Event

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            EventCover(event: event)
                .frame(height: 150)
                .clipShape(.rect(cornerRadius: 20))
                .overlay(alignment: .topLeading) { categoryLabel.padding(8) }
                .overlay(alignment: .topTrailing) { completedLabel.padding(8) }

            VStack(alignment: .leading, spacing: 8) {
                Text(event.title)
                    .scaledFont(17, weight: .bold, maxScale: 1.2)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                GatherInfoRow(icon: "calendar", text: event.shortDateText)
                GatherInfoRow(icon: "person.2.fill", text: event.ages)
                GatherInfoRow(icon: "mappin.and.ellipse", text: event.mode == .online ? "Online" : event.locality)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 12)
        }
        .padding(6)
        .lilacCard()
    }

    private var categoryLabel: some View {
        Label(event.normalizedCategory, systemImage: event.symbol)
            .scaledFont(13, weight: .medium, maxScale: 1.2)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(Theme.surface))
    }

    private var completedLabel: some View {
        HStack(spacing: 9) {
            Image(systemName: "checkmark.circle.fill").scaledFont(13, weight: .semibold)
            Text("Completed").scaledFont(12, weight: .semibold)
        }
        .foregroundStyle(Theme.ink)
        .padding(.leading, 10)
        .padding(.trailing, 12)
        .padding(.vertical, 7)
        .background(Capsule().fill(Theme.lavender))
    }
}
