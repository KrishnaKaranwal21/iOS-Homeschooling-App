import SwiftUI

/// "How did it go?" right after a task is ticked: the same two quick questions as the task page, in a small card at
/// the bottom of the screen. Each tap is saved at once; the card closes itself once both are answered, or with its
/// close button. It never disappears on a timer, so it can be reached with VoiceOver.
struct TaskFeedbackPrompt: View {
    let activity: WeekActivity
    let onAnswer: (TimeTaken?, TaskDifficulty?) -> Void
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var timeTaken: TimeTaken?
    @State private var difficulty: TaskDifficulty?

    init(activity: WeekActivity, onAnswer: @escaping (TimeTaken?, TaskDifficulty?) -> Void,
         onClose: @escaping () -> Void) {
        self.activity = activity
        self.onAnswer = onAnswer
        self.onClose = onClose
        _timeTaken = State(initialValue: activity.timeTaken)
        _difficulty = State(initialValue: activity.difficulty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("How did it go?").scaledFont(16, weight: .bold, maxScale: 1.25)
                    Text(activity.title).scaledFont(13, maxScale: 1.25)
                        .foregroundStyle(Theme.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                Button(action: onClose) {
                    Image(systemName: "xmark").scaledFont(14, weight: .semibold)
                        .foregroundStyle(WeekStyle.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, -10).padding(.trailing, -10)
                .accessibilityLabel("Not now")
                .accessibilityIdentifier("feedbackPrompt.close")
            }
            FeedbackChoiceRow(title: "Time it took", options: TimeTaken.allCases, selected: timeTaken) { choice in
                timeTaken = choice
                answer()
            }
            FeedbackChoiceRow(title: "How hard was it?", options: TaskDifficulty.allCases, selected: difficulty) { choice in
                difficulty = choice
                answer()
            }
        }
        .padding(16)
        .background(Theme.surface, in: .rect(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Theme.cardBorder, lineWidth: 1))
        .shadow(color: Theme.ink.opacity(0.08), radius: 12, y: 4)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("How did \(activity.title) go? Optional")
        // A new task gets fresh answers.
        .task(id: activity.id) {
            timeTaken = activity.timeTaken
            difficulty = activity.difficulty
        }
    }

    private func answer() {
        onAnswer(timeTaken, difficulty)
        guard timeTaken != nil, difficulty != nil else { return }
        let id = activity.id
        Task {
            // A moment to see the second choice land before the card goes.
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 150 : 600))
            guard id == activity.id, timeTaken != nil, difficulty != nil else { return }
            onClose()
        }
    }
}
