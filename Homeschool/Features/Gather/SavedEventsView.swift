import SwiftUI

// MARK: - SavedEventsView

/// Every event the parent liked, opened from the heart on the Gather page.
struct SavedEventsView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let events = state.savedEvents
        ScrollView {
            Text("Liked events")
                .pageTitle()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 4)

            if events.isEmpty {
                ContentUnavailableView("No liked events yet", systemImage: "heart",
                                       description: Text("Tap the heart on any event to keep it here."))
                    .padding(.top, 60)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(events) { SavedEventRow(event: $0) }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .scrollNavigationTitle("Liked events")
        .toolbarVisibility(.visible, for: .navigationBar)
        .animation(.snappy, value: events.count)
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - SavedEventRow

/// A liked event with a small picture. The heart takes it off the list.
private struct SavedEventRow: View {
    let event: Event
    @Environment(AppState.self) private var state

    var body: some View {
        HStack(spacing: 12) {
            NavigationLink { EventDetailView(event: event) } label: {
                HStack(spacing: 12) {
                    picture
                        .frame(width: 76, height: 76)
                        .clipShape(.rect(cornerRadius: 16))
                    VStack(alignment: .leading, spacing: 6) {
                        Text(event.title)
                            .scaledFont(17, weight: .bold, maxScale: 1.2)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        GatherInfoRow(icon: "calendar", text: event.shortDateText)
                        GatherInfoRow(icon: "mappin.and.ellipse", text: event.locality)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }

            Button { state.toggleBookmark(event) } label: {
                Image(systemName: "heart.fill")
                    .foregroundStyle(Theme.gatherAccent)
                    .frame(width: 40, height: 40)
                    .gatherGlass(in: Circle())
            }
            .accessibilityLabel("Unlike \(event.title)")
        }
        .buttonStyle(.plain)
        .padding(10)
        .lilacCard(cornerRadius: 24)
    }

    /// The host's own photo, else only the icon: the poster has too much text for this size.
    @ViewBuilder private var picture: some View {
        if event.coverImage != nil {
            EventCover(event: event)
        } else {
            EventIconTile(event: event)
        }
    }
}
