import SwiftUI

/// The cards above today's tasks: the weekly look back (weekend and Monday), then habits the parent should hear about.
struct HomeAlerts: View {
    @Environment(AppState.self) private var state
    let childID: Child.ID
    let today: Date
    let motion: Animation

    var body: some View {
        let summary = state.weeklySummary(for: childID, today: today)
        let insights = state.learningInsights(for: childID, today: today).prefix(2)
        if summary != nil || !insights.isEmpty {
            VStack(spacing: 10) {
                if let summary {
                    HomeNoteCard(symbol: "calendar.badge.checkmark", title: summary.title, lines: summary.lines,
                                 dismissHint: "Hides this week’s summary") {
                        withAnimation(motion) { state.dismissWeeklySummary(summary) }
                    }
                }
                ForEach(insights) { insight in
                    HomeNoteCard(symbol: insight.kind.symbol, title: insight.title, lines: [insight.message],
                                 dismissHint: "Hides this for a week") {
                        withAnimation(motion) { state.dismissInsight(insight) }
                    }
                }
            }
            .padding(.top, Theme.Spacing.l)
        }
    }
}
