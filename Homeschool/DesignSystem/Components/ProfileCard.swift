import SwiftUI

// MARK: - ProfileCard

/// A white rounded card with an optional icon and heading.
struct ProfileCard<Content: View>: View {
    var symbol: String?
    var title: String?
    var subtitle: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let title {
                HStack(spacing: 12) {
                    if let symbol { IconTile(symbol: symbol, size: 34, fontSize: 15, cornerRadius: 11) }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title)
                            .scaledFont(19, weight: .bold, maxScale: 1.2)
                            .foregroundStyle(Theme.ink)
                        if let subtitle {
                            Text(subtitle)
                                .scaledFont(13, maxScale: 1.3)
                                .foregroundStyle(Theme.gatherText)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lilacCard()
    }
}

// MARK: - ProfileDivider

/// The thin line between two rows of a card.
struct ProfileDivider: View {
    var body: some View {
        Rectangle().fill(Theme.ink.opacity(0.06)).frame(height: 1)
    }
}
