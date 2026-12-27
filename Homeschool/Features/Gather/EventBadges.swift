import SwiftUI

// MARK: - EventAttendingBadge

/// The white label on a cover that says "Going", "Attending" or "Hosting".
struct EventAttendingBadge: View {
    let title: String
    var symbol = "checkmark.circle.fill"
    var tint = Color(hex: 0x3F9E7E)

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
            Text(title)
                .foregroundStyle(Color(hex: 0x2B2840))
                .lineLimit(1)
        }
        .scaledFont(13, weight: .semibold, maxScale: 1.3)
        .fixedSize()
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(Capsule().fill(Color.white))
        .overlay(Capsule().stroke(Theme.lilacBorder, lineWidth: 1))
        .shadow(color: .black.opacity(0.15), radius: 4, y: 1)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - EventModeBadge

/// "In person" or "Online", next to the date of an event.
struct EventModeBadge: View {
    let mode: Event.Mode

    var body: some View {
        Label(mode.rawValue, systemImage: mode == .online ? "video.fill" : "mappin")
            .scaledFont(11, weight: .semibold, maxScale: 1.25)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Theme.field, in: Capsule())
            .fixedSize()
    }
}
