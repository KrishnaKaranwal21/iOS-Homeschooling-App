import SwiftUI

/// Shown in the day planner instead of tasks: nothing is planned yet, or everything is done.
struct PlannerEmptyDay: View {
    let isWrappedUp: Bool
    let onShowSummary: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: isWrappedUp ? "checkmark.seal.fill" : "leaf")
                .scaledFont(30, weight: .light)
                .foregroundStyle(WeekStyle.purple)
                .frame(width: 62, height: 62)
                .background(WeekStyle.lavender, in: Circle())
            Text(isWrappedUp ? "Learning, wrapped up." : "A little breathing room.")
                .scaledFont(20, weight: .bold, maxScale: 1.2)
            Text(isWrappedUp ? "You’ve made room for the rest of your day." : "Tap + whenever you’re ready to add something.")
                .caption().multilineTextAlignment(.center)
            if isWrappedUp {
                Button("View today’s summary", action: onShowSummary)
                    .scaledFont(13, weight: .semibold, maxScale: 1.2)
                    .foregroundStyle(WeekStyle.purple).frame(minHeight: 44)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .borderedCard(cornerRadius: 20, border: WeekStyle.border, lineWidth: 0.8)
    }
}
