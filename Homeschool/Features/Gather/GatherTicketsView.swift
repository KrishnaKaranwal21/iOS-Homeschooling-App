import SwiftUI

/// The family's tickets, the next event first. The filters of the Gather page don't change this list.
struct GatherTicketsView: View {
    @Environment(AppState.self) private var state
    @State private var openTicket: Event?

    var body: some View {
        let events = state.events.filter(\.isRegistered).sorted { $0.start < $1.start }
        ScrollView {
            LazyVStack(spacing: 20) {
                if events.isEmpty {
                    ContentUnavailableView("Your next adventure awaits", systemImage: "ticket",
                                           description: Text("When you register for a gathering, your ticket will be here."))
                        .padding(.top, 40)
                }
                ForEach(events) { event in
                    VStack(alignment: .leading, spacing: 10) {
                        TicketCard(event: event) { openTicket = event }
                        NavigationLink("Event details", value: event)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .padding(.leading, 8)
                    }
                }
            }
            .padding(20)
        }
        .background(Theme.background)
        .navigationTitle("Your tickets")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Event.self) { EventDetailView(event: $0) }
        .fullScreenCover(item: $openTicket) { BookingTicketView(event: $0) }
    }
}
