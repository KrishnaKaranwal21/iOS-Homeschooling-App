import SwiftUI

/// Shown after registering, and again from "Going" on the event's page: the details, the ticket, and a way to cancel.
struct GatherConfirmationSheet: View {
    let event: Event
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var showCalendar = false
    @State private var isInCalendar = false
    @State private var showTicket = false
    @State private var confirmCancel = false
    @State private var hosting = HostEventFlow()

    var body: some View {
        let event = state.latest(event)
        NavigationStack {
            ScrollView {
                sections(event)
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
            }
            .background(Theme.background.ignoresSafeArea())
            .scrollBlurHeader { header }
            .safeAreaInset(edge: .bottom, spacing: 0) { goingBar(event) }
            .toolbarVisibility(.hidden, for: .navigationBar)
            .hostEventFlow($hosting)
            .fullScreenCover(isPresented: $showTicket) { BookingTicketView(event: event) }
            .sheet(isPresented: $showCalendar) {
                EventCalendarSheet(event: event) { isInCalendar = true }.ignoresSafeArea()
            }
            .confirmationDialog("Cancel your place?", isPresented: $confirmCancel, titleVisibility: .visible) {
                Button("Cancel my place", role: .destructive) {
                    if state.cancelRegistration(for: event) { dismiss() }
                }
                Button("Keep my place", role: .cancel) {}
            } message: {
                Text("Your spot at \(event.title) will be released.")
            }
        }
    }

    private func sections(_ event: Event) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            EventWaveCover(event: event)
                .overlay(alignment: .bottomLeading) {
                    EventAttendingBadge(title: "Going").offset(y: 6)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            Text(event.title)
                .scaledFont(27, weight: .bold, maxScale: 1.35)
                .tracking(-0.7)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 17) {
                let day = event.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
                infoRow("clock", "\(day) at \(event.time)")
                placeRow(event)
            }
            calendarButton
            ticketButton
            hostSuggestion
            if state.canCancel(event) {
                Button("Cancel my place", role: .destructive) { confirmCancel = true }
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }

    // MARK: - Details

    @ViewBuilder private func placeRow(_ event: Event) -> some View {
        if event.mode == .inPerson {
            infoRow("mappin.and.ellipse", event.locationOnOneLine)
        } else if let url = event.onlineURL {
            Link(destination: url) { infoRow("video", "Join online event") }
        } else {
            infoRow("video", "No event link added")
        }
    }

    private func infoRow(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .scaledFont(17)
                .frame(width: 22)
            Text(text)
                .scaledFont(15, maxScale: 1.35)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.secondary)
    }

    // MARK: - Buttons

    private var calendarButton: some View {
        Button { showCalendar = true } label: {
            Text(isInCalendar ? "Added to calendar" : "Add to calendar")
                .scaledFont(17, weight: .semibold, maxScale: 1.3)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(Theme.charcoal, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("event.confirmation.calendar")
    }

    private var ticketButton: some View {
        Button { showTicket = true } label: {
            Label("View registration", systemImage: "ticket")
                .scaledFont(15, weight: .semibold, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Theme.field, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var hostSuggestion: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Organize your own event")
                    .scaledFont(15, weight: .semibold, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
                Text("Bring your learning community together.")
                    .scaledFont(13, maxScale: 1.3)
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 0)
            Button { hosting.start(missing: state.missingProfileItems) } label: {
                Text("Create")
                    .scaledFont(13, weight: .semibold, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 17)
                    .frame(minHeight: 44)
                    .background(Theme.surface, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .background(Theme.lilac, in: .rect(cornerRadius: 25))
    }

    // MARK: - Top and bottom of the page

    private var header: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left").accessibilityHidden(true)
                    .scaledFont(21, weight: .light)
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .gatherGlass(in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to event")
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func goingBar(_ event: Event) -> some View {
        HStack {
            Text("Going")
                .scaledFont(17, weight: .semibold, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
                .padding(.leading, 18)
            Spacer()
            ShareLink(item: "\(event.title)\n\(event.shortDateText)\n\(event.location)") {
                Label("Share", systemImage: "square.and.arrow.up")
                    .scaledFont(16, weight: .semibold, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 28)
                    .frame(minHeight: 48)
                    .background(Theme.lavender, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .floatingBar()
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }
}
