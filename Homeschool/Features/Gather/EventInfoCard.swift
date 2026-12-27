import SwiftUI

/// A grey card with a lavender square in front of two lines of text, for the organizer and for "Report this event".
struct EventInfoCard<Badge: View>: View {
    let title: String
    let subtitle: String
    var showsChevron = false
    @ViewBuilder let badge: Badge

    var body: some View {
        HStack(spacing: 16) {
            badge
                .foregroundStyle(Theme.ink)
                .frame(width: 52, height: 52)
                .background(Theme.lavender, in: .rect(cornerRadius: 15))
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .scaledFont(16, weight: .bold, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
                Text(subtitle)
                    .scaledFont(13, maxScale: 1.3)
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right").accessibilityHidden(true)
                    .scaledFont(12, weight: .semibold)
                    .foregroundStyle(Theme.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.field, in: .rect(cornerRadius: 26))
        .contentShape(Rectangle())
    }
}
