import SwiftUI

/// The child's interests: four at first, and four more behind "More".
struct InterestsCard: View {
    @Binding var interests: Set<String>
    @State private var showsMore = false

    private struct Interest: Identifiable {
        let name: String
        let symbol: String
        var id: String { name }
    }

    private let main = [
        Interest(name: "Coding", symbol: "chevron.left.forwardslash.chevron.right"),
        Interest(name: "Animals", symbol: "pawprint"),
        Interest(name: "Art", symbol: "paintpalette"),
        Interest(name: "Music", symbol: "music.note")
    ]
    private let more = [
        Interest(name: "Space", symbol: "moon.stars"),
        Interest(name: "Nature", symbol: "leaf"),
        Interest(name: "Sports", symbol: "figure.run"),
        Interest(name: "Reading", symbol: "book")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("PICK WHAT FEELS LIKE THEM")
                .font(.caption2)
                .tracking(0.8)
                .foregroundStyle(Theme.systemGray)
                .frame(maxWidth: .infinity)
            FlowLayout(spacing: 10) {
                ForEach(showsMore ? main + more : main) { interest in
                    let isSelected = interests.contains(interest.name)
                    Button { toggle(interest.name) } label: {
                        chip(interest.name, symbol: interest.symbol, isSelected: isSelected)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
                Button { withAnimation { showsMore.toggle() } } label: { chip(showsMore ? "Less" : "More") }
                    .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .insetCard()
    }

    private func toggle(_ name: String) {
        if interests.contains(name) { interests.remove(name) } else { interests.insert(name) }
    }

    private func chip(_ title: String, symbol: String? = nil, isSelected: Bool = false) -> some View {
        HStack(spacing: 8) {
            if let symbol { Image(systemName: symbol) }
            Text(title)
            if isSelected { Image(systemName: "checkmark").font(.footnote.bold()) }
        }
        .foregroundStyle(Theme.obsidian)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(isSelected ? Theme.pink : Theme.surface, in: .rect(cornerRadius: 20))
        .roundedStroke(isSelected ? Color(hex: 0xEFB4B4) : Theme.cardBorder, cornerRadius: 20)
    }
}
