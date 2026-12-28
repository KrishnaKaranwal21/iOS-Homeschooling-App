import SwiftUI

/// The part of a subject's card that always shows: its name, how much is done and what is next.
struct SubjectCardSummary: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let subject: SubjectLearningProgress
    let palette: SubjectCardPalette
    let range: ProgressRange
    let nextTask: WeekActivity?
    let isExpanded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 7) {
                        Image(systemName: SubjectCardPalette.symbol(for: subject.name))
                            .scaledFont(16, weight: .semibold)
                            .frame(width: 32, height: 32)
                            .background(Theme.surface.opacity(0.85), in: .rect(cornerRadius: 10))
                            .rotationEffect(.degrees(reduceMotion || isExpanded ? 0 : -6))
                        Text(subject.isComplete ? "\(range.rawValue.uppercased()), WELL EXPLORED" : "A LITTLE MORE DISCOVERY")
                            .scaledFont(8, weight: .bold, maxScale: 1.2)
                            .tracking(1.1)
                            .multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(palette.ink)
                    Text(subject.name)
                        .scaledFont(22, weight: .heavy, maxScale: 1.2)
                        .tracking(-0.6)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                ring
            }

            HStack(spacing: 6) {
                Image(systemName: subject.isComplete ? "checkmark.seal.fill" : "circle.grid.2x2.fill")
                Text("\(subject.completedCount) of \(subject.activities.count) activities explored")
            }
            .scaledFont(12, weight: .medium, maxScale: 1.25)
            .foregroundStyle(palette.ink.opacity(0.85))

            nextBox

            HStack {
                Text("\(LearningProgress.duration(subject.creditedMinutes)) credited")
                    .scaledFont(11, weight: .medium, maxScale: 1.25)
                Spacer(minLength: 0)
                Text(isExpanded ? "Tuck away" : "Pick this card")
                    .scaledFont(11, weight: .semibold, maxScale: 1.25)
                Image(systemName: "chevron.down").accessibilityHidden(true)
                    .scaledFont(10, weight: .semibold)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .foregroundStyle(palette.ink)
        }
    }

    /// The next task, or a kind word when nothing is left or nothing is planned.
    private var nextBox: some View {
        let heading: String, text: String
        if let nextTask {
            (heading, text) = ("UP NEXT", nextTask.title)
        } else if subject.isComplete {
            (heading, text) = ("LOOK WHAT YOU DID", "A lovely collection of little wins.")
        } else {
            (heading, text) = ("ROOM FOR SOMETHING NEW", "Make space for a new idea.")
        }
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(heading)
                    .scaledFont(8, weight: .bold, maxScale: 1.2)
                    .tracking(1.1)
                Spacer(minLength: 0)
                if let nextTask {
                    Text("\(nextTask.minutes) min · \(nextTask.date.formatted(.dateTime.weekday(.abbreviated)))")
                        .scaledFont(10, weight: .medium, maxScale: 1.2)
                }
            }
            .foregroundStyle(palette.ink.opacity(0.8))
            Text(text)
                .scaledFont(14, weight: .semibold, maxScale: 1.25)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface.opacity(0.58), in: .rect(cornerRadius: 15))
    }

    /// A round sticker that fills as tasks get done. A tick replaces the percentage at the end.
    private var ring: some View {
        ZStack {
            Circle().fill(Theme.surface.opacity(0.7))
            Circle().stroke(palette.ink.opacity(0.1), lineWidth: 5).padding(6)
            Circle().trim(from: 0, to: subject.fraction)
                .stroke(palette.ink, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(6)
            VStack(spacing: 0) {
                if subject.isComplete {
                    Image(systemName: "checkmark").scaledFont(20, weight: .bold)
                } else {
                    Text("\(subject.completionPercentage)%")
                        .scaledFont(17, weight: .heavy, maxScale: 1.15)
                        .contentTransition(.numericText())
                    Text("THIS \(range.rawValue.uppercased())")
                        .scaledFont(6, weight: .bold, maxScale: 1.15)
                        .tracking(0.3)
                }
            }
            .foregroundStyle(palette.ink)
        }
        .frame(width: 65, height: 65)
        .rotationEffect(.degrees(reduceMotion || isExpanded ? 0 : 7))
        .accessibilityHidden(true)
    }
}
