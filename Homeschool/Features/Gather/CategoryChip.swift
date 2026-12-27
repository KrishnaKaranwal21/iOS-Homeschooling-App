import SwiftUI

/// A category to choose from. It turns lavender, with bold text, once it is chosen.
struct CategoryChip: View {
    let title: String
    var symbol: String?
    let isSelected: Bool
    var maxScale: CGFloat = 1.2
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            label
                .scaledFont(15, weight: isSelected ? .semibold : .regular, maxScale: maxScale)
                .lineLimit(1)
                .foregroundStyle(isSelected ? Theme.ink : Theme.secondary)
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(Capsule().fill(isSelected ? Theme.lavenderLight : Theme.field))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder private var label: some View {
        if let symbol {
            Label(title, systemImage: symbol)
        } else {
            Text(title)
        }
    }
}
