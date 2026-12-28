import SwiftUI

/// "Today’s to-dos" with a ring that fills as tasks get done, and the button to add a task.
struct HomeTodoHeading: View {
    /// "Today" or the name of the day.
    let day: String
    let progress: DayLearningProgress
    let isDayOff: Bool
    let onAdd: () -> Void

    /// The dark plus on the button to add a task.
    private let plusColor = Color(hex: 0x2B2559)

    private var fraction: Double {
        LearningProgress.fraction(progress.completed.count, of: progress.activities.count)
    }

    private var subtitle: String {
        if progress.activities.isEmpty { return isDayOff ? "Day off · rest well" : "A little space to follow their curiosity." }
        if progress.isComplete { return "All done · a lovely little day of learning" }
        let encouragement = fraction >= 0.5 ? "you’re nearly there" : "one little step at a time"
        return "\(LearningProgress.duration(progress.remainingMinutes)) left · \(encouragement)"
    }

    var body: some View {
        HStack(alignment: .center, spacing: 11) {
            ring
            VStack(alignment: .leading, spacing: 3) {
                Text("\(day)’s to-dos")
                    .scaledFont(22, weight: .heavy, maxScale: 1.2).tracking(-0.6)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .scaledFont(12, maxScale: 1.3).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true).contentTransition(.numericText())
            }
            Spacer(minLength: 0)
            Button(action: onAdd) {
                Image(systemName: "plus").scaledFont(24, weight: .medium)
                    .foregroundStyle(plusColor)
                    .frame(width: 52, height: 52)
                    .background(Color(hex: 0xE6E0FF), in: Circle())
                    .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                    .shadow(color: plusColor.opacity(0.1), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add a learning activity")
            .accessibilityIdentifier("home.addActivity")
        }
    }

    private var ring: some View {
        ZStack {
            Circle().strokeBorder(Theme.deepPurple.opacity(0.15), lineWidth: 5)
            Circle().trim(from: 0, to: fraction)
                .stroke(Theme.deepPurple, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90)).padding(2.5)
            Text("\(progress.completed.count)/\(progress.activities.count)")
                .scaledFont(13, weight: .bold, maxScale: 1.2).monospacedDigit()
                .minimumScaleFactor(0.6).lineLimit(1).padding(7)
                .contentTransition(.numericText())
        }
        .frame(width: 48, height: 48)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(progress.completed.count) of \(progress.activities.count) activities complete")
    }
}
