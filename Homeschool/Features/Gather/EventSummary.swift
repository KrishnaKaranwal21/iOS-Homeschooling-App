import SwiftUI

/// The title of an event with its date and place.
struct EventSummary: View {
    let event: Event
    @State private var showDetails = false
    @State private var showCalendar = false
    @State private var isInCalendar = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(event.title)
                .scaledFont(32, weight: .bold, maxScale: 1.3)
                .tracking(-0.9)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .accessibilityAddTraits(.isHeader)
            dateRow
            Divider().overlay(Theme.cardBorder)
            placeRow
        }
        .sheet(isPresented: $showDetails) { EventRulesSheet(event: event) }
        .sheet(isPresented: $showCalendar) {
            EventCalendarSheet(event: event) { isInCalendar = true }.ignoresSafeArea()
        }
    }

    private var dateRow: some View {
        HStack(spacing: 14) {
            Image(systemName: "calendar")
                .scaledFont(25)
                .foregroundStyle(Color(hex: 0xB8497B))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 6) {
                firstLine(event.fullDateText)
                HStack(spacing: 4) {
                    secondLine(event.timeRangeWithZone)
                    Button { showDetails = true } label: {
                        Image(systemName: "info.circle")
                            .scaledFont(12)
                            .foregroundStyle(Theme.secondary)
                            .frame(width: 28, height: 28)
                    }
                    .accessibilityLabel("Age guidance and parent requirements")
                }
            }
            Spacer(minLength: 0)
            Button { showCalendar = true } label: {
                Image(systemName: isInCalendar ? "calendar.badge.checkmark" : "calendar.badge.plus")
                    .scaledFont(20)
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(isInCalendar ? "Event added to calendar. Add another copy" : "Add event to calendar")
        }
        .buttonStyle(.plain)
    }

    private var placeRow: some View {
        let isOnline = event.mode == .online
        return HStack(alignment: .top, spacing: 14) {
            Image(systemName: isOnline ? "video.fill" : "mappin.and.ellipse")
                .scaledFont(22)
                .foregroundStyle(Color(hex: 0x27846A))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 5) {
                firstLine(isOnline ? "Online event" : event.locationLines.title)
                secondLine(isOnline ? "The host shares joining details with attendees" : event.addressDetailText)
            }
        }
    }

    private func firstLine(_ text: String) -> some View {
        Text(text).scaledFont(14, weight: .medium, maxScale: 1.35).foregroundStyle(Theme.ink)
    }

    private func secondLine(_ text: String) -> some View {
        Text(text).scaledFont(13, maxScale: 1.35).foregroundStyle(Theme.secondary)
    }
}

// MARK: - EventRulesSheet

/// Who the event is for, and whether a parent has to stay.
private struct EventRulesSheet: View {
    let event: Event
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Label(event.ages, systemImage: "person.2")
                    Label(event.parentPresence.shortTitle, systemImage: event.parentPresence.symbol)
                    Text(event.parentPresence.detail).foregroundStyle(Theme.secondary)
                }
                .scaledFont(13, maxScale: 1.35)
                .foregroundStyle(Theme.ink)
                .padding(20)
                .padding(.top, 6)
            }
            .background(Theme.background)
            .navigationTitle("Event details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDragIndicator(.visible)
    }
}
