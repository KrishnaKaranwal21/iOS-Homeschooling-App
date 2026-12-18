import SwiftUI

/// The weekly look back on Home (weekend and Monday), with "Got it" to put it away.
struct WeeklySummaryCard: View {
    let summary: WeeklySummary
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "calendar.badge.checkmark")
                .scaledFont(16, weight: .semibold)
                .foregroundStyle(Theme.gatherAccent)
                .frame(width: 36, height: 36)
                .background(Theme.lilac, in: .rect(cornerRadius: 12))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(summary.title).scaledFont(16, weight: .bold, maxScale: 1.25).foregroundStyle(Theme.ink)
                ForEach(summary.lines, id: \.self) { line in
                    Text(line).scaledFont(14, maxScale: 1.3).foregroundStyle(Theme.ink.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button("Got it", action: onDismiss)
                    .scaledFont(14, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Theme.gatherAccent)
                    .frame(minHeight: 44)
                    .accessibilityHint("Hides this week’s summary")
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 4)
        .background(Theme.surface, in: .rect(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Theme.cardBorder, lineWidth: 1))
        .accessibilityElement(children: .contain)
    }
}
