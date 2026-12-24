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

        var isTooSoon: Bool {
            topicsLeft >= ExamReadiness.minimumTopicsLeft
                && Double(topicsLeft) > Double(topicsThatFit) * ExamReadiness.tooFastFactor
        }
    }

    // MARK: - Estimate

    /// Nil when there is no exam date, the exam has passed, nothing is left, or the pace can't be told yet.
    static func estimate(child: Child, plans: [WeeklyPlan], currentWeek: WeeklyPlan?, historyDays: Int,
                         today: Date = .now) -> Estimate? {
        guard let daysUntilExam = child.daysUntilExam(from: today), daysUntilExam > 0 else { return nil }
        let topics = Set(NIOSSyllabus.selectedSubjects(for: child).flatMap(\.planningTopics).map(\.id))
        let finishedTasks = plans.flatMap(\.activities).filter { $0.isDone && !$0.isRevision }
        let topicsLeft = topics.subtracting(finishedTasks.compactMap(\.syllabusTopicID)).count
        guard topicsLeft > 0 else { return nil }

        // The plan stands in for the real pace while history is short, or when nothing was finished lately.
        var pace = finishedTopicsPerWeek(finishedTasks, topics: topics, historyDays: historyDays, today: today)
        if pace == 0 { pace = plannedTopicsPerWeek(currentWeek, topics: topics) }
        guard pace > 0 else { return nil }
        let weeksForNewTopics = Double(max(0, daysUntilExam - revisionDays)) / 7
        return Estimate(topicsLeft: topicsLeft, topicsPerWeek: pace, topicsThatFit: Int(pace * weeksForNewTopics))
    }

    /// Topics first finished in the recent window. 0 until there are two weeks of history.
    private static func finishedTopicsPerWeek(_ finishedTasks: [WeekActivity], topics: Set<String>, historyDays: Int,
                                              today: Date) -> Double {
        guard historyDays >= PlanningConfig.minimumHistoryDays else { return 0 }
        var firstFinished: [String: Date] = [:]
        for task in finishedTasks {
            guard let topicID = task.syllabusTopicID, topics.contains(topicID), let date = task.creditDate else { continue }
            firstFinished[topicID] = min(firstFinished[topicID] ?? date, date)
        }
        let windowDays = min(paceWindowDays, historyDays)
        let calendar = Calendar.current
        let windowStart = calendar.adding(days: -windowDays, to: calendar.startOfDay(for: today))
        let recentCount = firstFinished.values.filter { $0 >= windowStart }.count
        return Double(recentCount) / (Double(windowDays) / 7)
    }

    /// New topics in this week's plan.
    private static func plannedTopicsPerWeek(_ week: WeeklyPlan?, topics: Set<String>) -> Double {
        let newTasks = (week?.activities ?? []).filter { !$0.isRevision && $0.taskType != .practice }
        return Double(topics.intersection(newTasks.compactMap(\.syllabusTopicID)).count)
    }

    // MARK: - Telling the parent

    /// The exam session after the one on `examDate`: NIOS public exams run in April–May and October–November.
    static func nextSession(after examDate: Date) -> String {
        let month = Calendar.current.component(.month, from: examDate)
        let year = Calendar.current.component(.year, from: examDate)
        switch month {
        case 1...2: return "April–May \(year)"
        case 3...8: return "October–November \(year)"
        default: return "April–May \(year + 1)"
        }
    }

    static func insight(for child: Child, estimate: Estimate) -> LearningInsight? {
        guard estimate.isTooSoon, let examDate = child.examDate else { return nil }
        let name = child.displayName
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("d MMMM")
        let pace = max(1, Int(estimate.topicsPerWeek.rounded()))
        let fits = estimate.topicsThatFit == 0 ? "there is no time for new topics" : "about \(estimate.topicsThatFit) fit"
        let suggestion = ExamCalendar.hasFixedDates(for: child.level)
            ? "You could move \(name) to the \(nextSession(after: examDate)) exams. Check the registration dates on the NIOS site."
            : "You could ask your accredited agency about a later exam round."
        return LearningInsight(
            childID: child.id, kind: .examTooSoon, subject: nil, day: nil,
            title: "The exam may be too soon for \(name)",
            message: "\(name) has \(estimate.topicsLeft) topics left and learns about \(pace) a week. Before the exams on "
                + "\(formatter.string(from: examDate)), leaving three weeks to revise, \(fits). \(suggestion)")
    }
}
