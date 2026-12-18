import SwiftUI

/// A habit alert on Home, written to the parent, with a way to put it away for a week.
struct InsightCard: View {
    let insight: LearningInsight
    let onDismiss: () -> Void

    private var symbol: String {
        switch insight.kind {
        case .skippedSubject: "exclamationmark.bubble"
        case .skippedWeekday: "calendar.badge.exclamationmark"
        case .slowingDown: "tortoise"
        case .hardSubject: "brain.head.profile"
        case .examTooSoon: "calendar.badge.exclamationmark"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .scaledFont(16, weight: .semibold)
                .foregroundStyle(Theme.gatherAccent)
                .frame(width: 36, height: 36)
                .background(Theme.lilac, in: .rect(cornerRadius: 12))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(insight.title).scaledFont(16, weight: .bold, maxScale: 1.25).foregroundStyle(Theme.ink)
                Text(insight.message).scaledFont(14, maxScale: 1.3).foregroundStyle(Theme.ink.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                Button("Got it", action: onDismiss)
                    .scaledFont(14, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Theme.gatherAccent)
                    .frame(minHeight: 44)
                    .accessibilityHint("Hides this for a week")
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 4)
        .background(Theme.surface, in: .rect(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Theme.cardBorder, lineWidth: 1))
        .accessibilityElement(children: .contain)
    }
}
