import SwiftUI

// MARK: - SelectableChip

/// A pill that can be switched on and off (interests, what to connect for, distances).
struct SelectableChip: View {
    let title: String
    let isOn: Bool
    var symbol: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isOn {
                    Image(systemName: "checkmark").scaledFont(11, weight: .bold)
                } else if let symbol {
                    Image(systemName: symbol).scaledFont(12)
                }
                Text(title)
            }
            .scaledFont(15, weight: isOn ? .semibold : .regular, maxScale: 1.25)
            .foregroundStyle(isOn ? Theme.ink : Theme.gatherText)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Capsule().fill(isOn ? Theme.lavender : Theme.chipFill))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

// MARK: - InfoChip

/// A chip that only shows something (not tappable).
struct InfoChip: View {
    let title: String
    var tint = Theme.lavender
    var isCompact = false
    /// A small icon in front of the title, for example to mark what you have in common.
    var symbol: String?

    var body: some View {
        HStack(spacing: 5) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: isCompact ? 10 : 12, weight: .semibold))
            }
            Text(title)
        }
        .scaledFont(isCompact ? 13 : 15, weight: .medium, maxScale: 1.25)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, isCompact ? 11 : 14)
        .padding(.vertical, isCompact ? 6 : 9)
        .background(Capsule().fill(tint))
    }
}

// MARK: - ProfileBadge

/// A small label that marks one row of a list, such as "Viewing" or "Signed in".
struct ProfileBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .scaledFont(12, weight: .semibold, maxScale: 1.2)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(Theme.lavender))
    }
}

// MARK: - SmallCapsuleButton

/// A small button at the end of a row, such as "Switch" or "Unblock".
struct SmallCapsuleButton: View {
    let title: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .scaledFont(14, weight: .semibold, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(Capsule().fill(color))
        }
        .buttonStyle(.plain)
    }
}
