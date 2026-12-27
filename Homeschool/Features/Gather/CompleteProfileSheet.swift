import SwiftUI

/// Shown when someone wants to host an event but their profile still misses something.
struct CompleteProfileSheet: View {
    let missing: [String]
    let onComplete: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: "person.crop.circle.badge.exclamationmark")
                .scaledFont(40)
                .foregroundStyle(Theme.tabSelected)
                .padding(.top, 8)

            Text("Complete your profile to host")
                .detailTitle()

            Text("Families see who is hosting, so we need a few details first.")
                .pageSubtitle()

            VStack(alignment: .leading, spacing: 10) {
                ForEach(missing, id: \.self) { item in
                    Label(item, systemImage: "circle").rowTitle()
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: .rect(cornerRadius: 20))

            Spacer(minLength: 0)

            Button("Complete profile", action: onComplete)
                .buttonStyle(.primaryHomeschool)
            Button("Not now") { dismiss() }
                .scaledFont(16, weight: .medium, maxScale: 1.2)
                .foregroundStyle(Theme.secondary)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .padding(24)
        .background(Theme.background)
        .presentationDetents([.medium, .large])
    }
}
