import SwiftUI

/// A card on Home that tells the parent something: a habit alert or the weekly look back. "Got it" puts it away.
struct HomeNoteCard: View {
    let symbol: String
    let title: String
    let lines: [String]
    let dismissHint: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .scaledFont(16, weight: .semibold)
                .foregroundStyle(Theme.gatherAccent)
                .frame(width: 36, height: 36)
                .background(Theme.lilac, in: .rect(cornerRadius: 12))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).scaledFont(16, weight: .bold, maxScale: 1.25).foregroundStyle(Theme.ink)
                ForEach(lines, id: \.self) { line in
                    Text(line).scaledFont(14, maxScale: 1.3).foregroundStyle(Theme.ink.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button("Got it", action: onDismiss)
                    .scaledFont(14, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Theme.gatherAccent)
                    .frame(minHeight: 44)
                    .accessibilityHint(dismissHint)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 4)
        .borderedCard()
        .accessibilityElement(children: .contain)
    }
}
