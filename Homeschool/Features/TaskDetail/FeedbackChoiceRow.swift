import SwiftUI

// MARK: - FeedbackChoice

/// A choice shown as a chip in "How did it go?".
protocol FeedbackChoice: Identifiable, Equatable {
    var title: String { get }
}

extension TimeTaken: FeedbackChoice {}
extension TaskDifficulty: FeedbackChoice {}

// MARK: - FeedbackChoiceRow

/// A titled row of three chips, used on the task page and in the prompt after ticking. Tapping the selected chip
/// clears it.
struct FeedbackChoiceRow<Option: FeedbackChoice>: View {
    let title: String
    let options: [Option]
    let selected: Option?
    let choose: (Option?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).scaledFont(13, weight: .medium, maxScale: 1.25).foregroundStyle(WeekStyle.secondary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chips }
                VStack(spacing: 8) { chips }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var chips: some View {
        ForEach(options) { option in
            let isSelected = option == selected
            Button {
                choose(isSelected ? nil : option)
            } label: {
                Text(option.title)
                    .scaledFont(14, weight: .semibold, maxScale: 1.25)
                    .lineLimit(1)
                    .foregroundStyle(isSelected ? Theme.buttonText : Theme.ink)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(isSelected ? Theme.ink : WeekStyle.field, in: Capsule())
                    .contentShape(Capsule())
            }
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .sensoryFeedback(.selection, trigger: isSelected)
        }
    }
}
