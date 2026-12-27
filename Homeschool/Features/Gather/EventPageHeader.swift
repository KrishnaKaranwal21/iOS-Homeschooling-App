import SwiftUI

/// The top of an event page: back, share and save.
struct EventPageHeader: View {
    let event: Event
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Text("Event")
                .scaledFont(17, weight: .bold, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left").accessibilityHidden(true)
                        .scaledFont(21, weight: .light)
                        .frame(width: 44, height: 44)
                        .gatherGlass(in: Circle())
                }
                .accessibilityLabel("Back to Gather")
                Spacer()
                shareAndSave
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 12)
    }

    private var shareAndSave: some View {
        let isSaved = state.isBookmarked(event)
        return HStack(spacing: 0) {
            ShareLink(item: "\(event.title)\n\(event.fullDateText)\n\(event.timeRangeWithZone)\n\(event.location)") {
                Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Share event")

            Button { state.toggleBookmark(event) } label: {
                Image(systemName: isSaved ? "heart.fill" : "heart")
                    .foregroundStyle(isSaved ? Theme.accent : Theme.ink)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(isSaved ? "Unsave event" : "Save event")
            .sensoryFeedback(.selection, trigger: isSaved)
        }
        .scaledFont(20, weight: .light)
        .gatherGlass(in: Capsule())
    }
}
