import SwiftUI

// MARK: - ChatInfoCard

/// A white card around the rows of a chat's info page.
struct ChatInfoCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(Theme.surface, in: .rect(cornerRadius: 22))
    }
}

// MARK: - ChatInfoDivider

/// The thin line between two rows. It starts under the title, not under the icon.
struct ChatInfoDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.ink.opacity(0.06))
            .frame(height: 1)
            .padding(.leading, 52)
    }
}

// MARK: - ChatInfoRow

/// An icon and a title, with a value and a chevron on the right.
struct ChatInfoRow: View {
    let symbol: String
    let title: String
    var value: String?
    var showsChevron = true
    var isDestructive = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .scaledFont(17, weight: .medium)
                .foregroundStyle(isDestructive ? .red : Theme.tabSelected)
                .frame(width: 28)
            Text(title)
                .scaledFont(16, maxScale: 1.25)
                .foregroundStyle(isDestructive ? .red : Theme.ink)
            Spacer(minLength: 8)
            if let value {
                Text(value)
                    .scaledFont(15, maxScale: 1.25)
                    .foregroundStyle(Theme.secondary)
            }
            if showsChevron {
                Image(systemName: "chevron.right").accessibilityHidden(true)
                    .scaledFont(13, weight: .semibold)
                    .foregroundStyle(Theme.dotInactive)
            }
        }
        .padding(14)
        .contentShape(Rectangle())
    }
}

// MARK: - ChatInfoToggle

/// A row with a switch, and a line under the title when it needs explaining.
struct ChatInfoToggle: View {
    let symbol: String
    let title: String
    var detail: String?
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .scaledFont(17, weight: .medium)
                .foregroundStyle(Theme.tabSelected)
                .frame(width: 28)
            Toggle(isOn: $isOn) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .scaledFont(16, maxScale: 1.25)
                        .foregroundStyle(Theme.ink)
                    if let detail {
                        Text(detail)
                            .scaledFont(13, maxScale: 1.25)
                            .foregroundStyle(Theme.secondary)
                    }
                }
            }
            .tint(Theme.tabSelected)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}
