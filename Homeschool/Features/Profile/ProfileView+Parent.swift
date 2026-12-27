import SwiftUI

/// The card with the details that are still missing.
extension ProfileView {
    /// How far the profile is filled in, and what is still missing.
    @ViewBuilder var completenessCard: some View {
        let missing = state.missingProfileItems
        if !missing.isEmpty {
            let total = 2 + 3 * max(state.children.count, 1)
            let done = max(0, total - missing.count)
            ProfileCard(symbol: "checkmark.seal", title: "Finish your profile",
                        subtitle: "\(done) of \(total) steps done") {
                VStack(alignment: .leading, spacing: 14) {
                    ProgressView(value: Double(done), total: Double(total))
                        .tint(Theme.tabSelected)
                    FlowLayout(spacing: 8) {
                        ForEach(missing, id: \.self) { InfoChip(title: $0, tint: Theme.chipFill, isCompact: true) }
                    }
                    Button {
                        let parentMissing = missing.contains("Your name") || missing.contains("Your mobile number")
                        if parentMissing { showParentEdit = true } else { goToChildren = true }
                    } label: {
                        Text("Add missing details")
                            .scaledFont(15, weight: .semibold, maxScale: 1.25)
                            .foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background(Capsule().fill(Theme.lavender))
                    }
                    .buttonStyle(.plain)
                    Text("These are needed before you can host an event.")
                        .scaledFont(13, maxScale: 1.3)
                        .foregroundStyle(Theme.gatherText)
                }
            }
        }
    }
}
