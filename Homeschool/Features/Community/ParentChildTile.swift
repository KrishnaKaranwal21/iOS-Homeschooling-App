import SwiftUI

/// A child on a parent's community profile: first letter, name, age, level and interests.
struct ParentChildTile: View {
    let child: ParentChild
    /// The interests to mark with a sparkle, because the family likes them too.
    let familyInterests: Set<String>

    private var ageAndLevel: String {
        let age = child.age > 0 ? "\(child.age) years old" : ""
        return [age, child.level].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                ProfileInitial(letter: child.name.firstLetter, size: 48, fontSize: 20, color: Theme.surface)
                VStack(alignment: .leading, spacing: 2) {
                    Text(child.name)
                        .scaledFont(17, weight: .semibold, maxScale: 1.25)
                        .foregroundStyle(Theme.ink)
                    Text(ageAndLevel)
                        .scaledFont(14, maxScale: 1.3)
                        .foregroundStyle(Theme.gatherText)
                }
                Spacer(minLength: 0)
            }
            if !child.interests.isEmpty { interests }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.pink, in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }

    private var interests: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(child.name)’s interests")
                .scaledFont(13, weight: .semibold, maxScale: 1.25)
                .foregroundStyle(Theme.gatherText)
            FlowLayout(spacing: 6) {
                ForEach(child.interests, id: \.self) { name in
                    InfoChip(title: name, tint: Theme.chipFill, isCompact: true,
                             symbol: familyInterests.contains(name) ? "sparkles" : nil)
                }
            }
        }
    }
}
