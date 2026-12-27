import SwiftUI

/// Filters for the list of events, and the way to the parent's own ones: saved, past, booked and hosted.
struct GatherFiltersSheet: View {
    @Binding var filter: GatherFeedFilter
    @Binding var place: Place
    let onChoosePlace: () -> Void
    let onHost: () -> Void

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                discover
                yourGatherings
                questionsForYou
                Section {
                    Button("Reset filters") {
                        filter = GatherFeedFilter()
                        place = .nearYou
                    }
                }
            }
            // Text buttons and "Done" are black, not purple. The switches keep the app's purple.
            .tint(Theme.ink)
            .navigationTitle("Make it your kind of day")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDragIndicator(.visible)
    }

    private var discover: some View {
        Section("Discover") {
            Button(action: onChoosePlace) {
                HStack {
                    Label("Location", systemImage: "mappin.and.ellipse")
                    Spacer()
                    Text(place.name).foregroundStyle(Theme.secondary)
                }
            }
            Toggle("Free events only", isOn: $filter.freeOnly).tint(Theme.accent)
            Toggle("Online events only", isOn: $filter.onlineOnly).tint(Theme.accent)
        }
    }

    private var yourGatherings: some View {
        Section("Your gatherings") {
            NavigationLink { SavedEventsView() } label: {
                Label("Liked events (\(state.savedEvents.count))", systemImage: "heart")
            }
            NavigationLink { PastEventsView() } label: {
                Label("Past events", systemImage: "clock.arrow.circlepath")
            }
            Button {
                filter.category = .yours
                dismiss()
            } label: {
                Label("Your events", systemImage: "calendar")
            }
            NavigationLink { GatherTicketsView() } label: {
                Label("Your tickets", systemImage: "ticket")
            }
            Button(action: onHost) {
                Label("Host an event", systemImage: "plus.circle")
            }
        }
    }

    @ViewBuilder private var questionsForYou: some View {
        let events = state.hostedEventsWithQuestions
        if !events.isEmpty {
            Section("Questions for you") {
                ForEach(events) { event in
                    NavigationLink { EventDetailView(event: event) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(event.title)
                            Text("\(event.unansweredCount) unanswered questions")
                                .font(.caption)
                                .foregroundStyle(Theme.secondary)
                        }
                    }
                }
            }
        }
    }
}
