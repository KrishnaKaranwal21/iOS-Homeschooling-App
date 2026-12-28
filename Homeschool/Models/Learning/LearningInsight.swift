import Foundation

/// A habit the app noticed in a child's learning, told to the parent with a suggestion (Home and a notification).
/// The app is used by parents, so every message speaks to the parent about the child.
struct LearningInsight: Identifiable, Equatable {
    enum Kind: String {
        /// The same subject left undone several planned days in a row, while other work got done.
        case skippedSubject
        /// One weekday's work is rarely done.
        case skippedWeekday
        /// Much less finished this past week than usual.
        case slowingDown
        /// A subject keeps being rated hard.
        case hardSubject
        /// Too much of the syllabus is left for the time before the exam (`ExamReadiness`).
        case examTooSoon

        /// SF Symbol for the card on Home.
        var symbol: String {
            switch self {
            case .skippedSubject: "exclamationmark.bubble"
            case .skippedWeekday, .examTooSoon: "calendar.badge.exclamationmark"
            case .slowingDown: "tortoise"
            case .hardSubject: "brain.head.profile"
            }
        }
    }

    let childID: UUID
    let kind: Kind
    /// The subject or weekday it is about, if any.
    let subject: String?
    let day: String?
    /// Short line, used as the notification title.
    let title: String
    /// What happened and what the parent could do.
    let message: String

    /// Stable while the habit lasts, so the parent is told once and can dismiss it.
    var id: String { [childID.uuidString, kind.rawValue, subject ?? "", day ?? ""].joined(separator: "|") }
}
