import SwiftUI

/// The day of a gathering in a lilac block, like a page of a calendar: "SAT" above "18".
struct DateBlock: View {
    let date: Date

    var body: some View {
        VStack(spacing: 0) {
            Text(date, format: .dateTime.weekday(.abbreviated))
                .font(.system(size: 9, weight: .bold))
                .textCase(.uppercase)
                .foregroundStyle(Theme.accent)
            Text(date, format: .dateTime.day())
                .font(.title3.bold())
                .foregroundStyle(Theme.gatherAccent)
        }
        .frame(width: 42, height: 42)
        .background(Theme.lilac, in: .rect(cornerRadius: 10))
    }
}

/// "Hosting", "Going" or "Saved". Nothing for a gathering the family has no link to.
struct EventStatusTag: View {
    let event: WidgetSnapshot.Event

    var body: some View {
        if event.isHosting {
            tag("Hosting", color: .white, background: Theme.accent)
        } else if event.isGoing {
            tag("Going", color: .white, background: Theme.accent)
        } else if event.isSaved {
            tag("Saved", color: Theme.gatherAccent, background: Theme.lilac)
        }
    }

    private func tag(_ text: String, color: Color, background: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(background, in: .capsule)
    }
}

struct NoGatheringsView: View {
    let hasApp: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "calendar.badge.plus")
                .font(.title2)
                .foregroundStyle(Theme.accent)
            Text(hasApp ? "No gatherings coming up." : "Open Learnook to find gatherings.")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(WidgetLink.gatherings)
    }
}
