import SwiftUI

/// The last tile in the row of days. Its menu offers the weekdays that are not learning days yet, so it is gone once
/// all seven are.
struct AddLearningDayButton: View {
    let days: [String]
    let onSelect: (String) -> Void

    private var freeDays: [String] { WeeklyPlan.dayNames.filter { !days.contains($0) } }

    var body: some View {
        if !freeDays.isEmpty {
            Menu {
                ForEach(freeDays, id: \.self) { day in
                    Button(WeeklyPlan.fullName(of: day)) { onSelect(day) }
                }
            } label: {
                VStack(spacing: 7) {
                    Image(systemName: "plus").scaledFont(22, weight: .medium)
                    Text("Add day").scaledFont(11, weight: .semibold, maxScale: 1.25)
                }
                .foregroundStyle(WeekStyle.purple)
                .frame(width: 74, height: 76)
                .background(Theme.surface.opacity(0.6), in: .rect(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(WeekStyle.purple.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add a learning day")
            .accessibilityIdentifier("week.addDay")
        }
    }
}
