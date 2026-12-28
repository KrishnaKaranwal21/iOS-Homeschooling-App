import SwiftUI

// MARK: - ProfileInfoRow

/// One line inside a card: icon, title, value, and a chevron when it can be tapped.
struct ProfileInfoRow: View {
    let symbol: String
    let title: String
    var value = ""
    var showsChevron = true

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol)
            Text(title)
                .scaledFont(16, maxScale: 1.25)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: 8)
            Text(value)
                .scaledFont(15, maxScale: 1.25)
                .foregroundStyle(Theme.gatherText)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
            if showsChevron { RowChevron() }
        }
        .padding(.vertical, 6)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - ProfileButtonRow

/// A `ProfileInfoRow` that does something when it is tapped.
struct ProfileButtonRow: View {
    let symbol: String
    let title: String
    var value = ""
    let action: () -> Void

    var body: some View {
        Button(action: action) { ProfileInfoRow(symbol: symbol, title: title, value: value) }
            .buttonStyle(.plain)
    }
}

// MARK: - ProfilePoint

/// An icon with a short heading and a few lines of explanation under it.
struct ProfilePoint: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconTile(symbol: symbol)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).scaledFont(16, weight: .semibold, maxScale: 1.25).foregroundStyle(Theme.ink)
                Text(text).scaledFont(14, maxScale: 1.3).foregroundStyle(Theme.gatherText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - RowChevron

/// The small arrow at the end of a row that opens something.
struct RowChevron: View {
    var body: some View {
        Image(systemName: "chevron.right").accessibilityHidden(true)
            .scaledFont(12, weight: .semibold)
            .foregroundStyle(Theme.dotInactive)
    }
}
