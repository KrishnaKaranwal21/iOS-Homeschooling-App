import Foundation

/// Checks whether the rest of the syllabus can still be learned before the child's exam, and when it clearly can't,
/// suggests the next exam session to the parent (a `LearningInsight` of kind `examTooSoon`).
///
/// The sum is simple so a parent can follow it: topics left, the child's pace in topics a week, and the weeks left
/// before the exam less the last weeks kept for revision.
enum ExamReadiness {
    /// The last days before the exam are kept for revision, so new topics should be done by then.
    static let revisionDays = 21
    /// Only speak up when the child would need to go this much faster than now.
    static let tooFastFactor = 1.5
    /// Too few topics left to matter.
    static let minimumTopicsLeft = 10
    /// Recent history used for the child's real pace.
    static let paceWindowDays = 28

    struct Estimate: Equatable {
        let topicsLeft: Int
        /// New topics a week, measured from finished work, or from the plan while there is little history.
        let topicsPerWeek: Double
        /// New topics that fit before the revision weeks at that pace.
        let topicsThatFit: Int
        let daysUntilExam: Int
        var isTooSoon: Bool {
            topicsLeft >= ExamReadiness.minimumTopicsLeft
                && Double(topicsLeft) > Double(topicsThatFit) * ExamReadiness.tooFastFactor
        }
    }

    /// Nil when there is no exam date, the exam has passed, nothing is left, or the pace can't be told yet.
    static func estimate(child: Child, plans: [WeeklyPlan], currentWeek: WeeklyPlan?, historyDays: Int,
                         today: Date = .now, calendar: Calendar = .current) -> Estimate? {
        guard let examDate = child.examDate,
              let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: today),
                                                 to: calendar.startOfDay(for: examDate)).day, days > 0
        else { return nil }
        let topics = Set(NIOSSyllabus.selectedSubjects(for: child).flatMap(\.planningTopics).map(\.id))
        let finished = plans.flatMap(\.activities).filter { $0.isDone && !$0.isRevision }
        let done = Set(finished.compactMap(\.syllabusTopicID)).intersection(topics)
        let left = topics.count - done.count
        guard left > 0 else { return nil }

        // Real pace: topics first finished in the recent window, once there are two weeks of history.
        var pace = 0.0
        if historyDays >= PlanningConfig.minimumHistoryDays {
            let window = min(paceWindowDays, historyDays)
            let since = calendar.date(byAdding: .day, value: -window, to: calendar.startOfDay(for: today)) ?? today
            var firstDone: [String: Date] = [:]
            for task in finished {
                guard let id = task.syllabusTopicID, topics.contains(id), let date = task.creditDate else { continue }
                firstDone[id] = min(firstDone[id] ?? date, date)
            }
            pace = Double(firstDone.values.filter { $0 >= since }.count) / (Double(window) / 7)
        }
        // Planned pace while history is short (or nothing was finished lately): new topics in this week's plan.
        if pace == 0, let currentWeek {
            pace = Double(Set(currentWeek.activities.filter { !$0.isRevision && $0.taskType != .practice }
                .compactMap(\.syllabusTopicID)).intersection(topics).count)
        }
        guard pace > 0 else { return nil }
        let weeks = Double(max(0, days - revisionDays)) / 7
        return Estimate(topicsLeft: left, topicsPerWeek: pace, topicsThatFit: Int((pace * weeks).rounded(.down)),
                        daysUntilExam: days)
    }

    /// The exam session after the one on `examDate`: NIOS public exams run in April–May and October–November.
    static func nextSession(after examDate: Date, calendar: Calendar = .current) -> String {
        let month = calendar.component(.month, from: examDate)
        let year = calendar.component(.year, from: examDate)
        return (3...8).contains(month) ? "October–November \(year)" : "April–May \(month >= 9 ? year + 1 : year)"
    }

    static func insight(for child: Child, estimate: Estimate, calendar: Calendar = .current) -> LearningInsight? {
        guard estimate.isTooSoon, let examDate = child.examDate else { return nil }
        let name = child.displayName
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.setLocalizedDateFormatFromTemplate("d MMMM")
        let pace = max(1, Int(estimate.topicsPerWeek.rounded()))
        let fits = estimate.topicsThatFit == 0 ? "there is no time for new topics"
            : "about \(estimate.topicsThatFit) fit"
        let change = ExamCalendar.hasFixedDates(for: child.level)
            ? "You could move \(name) to the \(nextSession(after: examDate, calendar: calendar)) exams. Check the registration dates on the NIOS site."
            : "You could ask your accredited agency about a later exam round."
        return LearningInsight(
            childID: child.id, kind: .examTooSoon, subject: nil, day: nil,
            title: "The exam may be too soon for \(name)",
            message: "\(name) has \(estimate.topicsLeft) topics left and learns about \(pace) a week. Before the exams on "
                + "\(formatter.string(from: examDate)), leaving three weeks to revise, \(fits). \(change)")
    }
}
