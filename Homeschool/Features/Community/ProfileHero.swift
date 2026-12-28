import SwiftUI

// MARK: - ProfileHeroChip

/// A small fact on the profile hero, such as the area or the number of children.
struct ProfileHeroChip: Identifiable {
    let symbol: String
    let text: String
    var id: String { text }
}

// MARK: - ProfileHero

/// The big card at the top of a parent's profile: first letter, name, small facts and the mascot.
struct ProfileHero: View {
    let name: String
    let chips: [ProfileHeroChip]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 16) {
                ProfileInitial(letter: name.firstLetter, size: 84, fontSize: 36, color: Theme.pink)
                    .accessibilityHidden(true)
                Text(name)
                    .scaledFont(26, weight: .heavy, maxScale: 1.2)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
            }

            if !chips.isEmpty {
                FlowLayout(spacing: 8) {
                    ForEach(chips) { chip in
                        HStack(spacing: 6) {
                            Image(systemName: chip.symbol)
                            Text(chip.text)
                        }
                        .scaledFont(13, weight: .medium, maxScale: 1.2)
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Theme.chipFill))
                    }
                }
                .padding(.trailing, 80)   // room for the mascot
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
        .background(Theme.surface, in: .rect(cornerRadius: 28))
        .overlay(alignment: .bottomTrailing) {
            HomeMascotView()
                .frame(width: 76)
                .padding(.trailing, 14)
                .accessibilityHidden(true)
        }
        .clipShape(.rect(cornerRadius: 28))
        .roundedStroke(Theme.lilacBorder, cornerRadius: 28)
    }
}
