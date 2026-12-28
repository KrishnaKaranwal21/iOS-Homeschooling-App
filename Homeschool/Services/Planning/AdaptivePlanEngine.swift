import Foundation

/// Plans the coming days from what the child really does (`LearnerProfile`), following section 4 of
/// `Docs/AdaptivePlanner-HybridPlan.md`:
///
/// - days before `today` keep their tasks, except missed syllabus tasks, which move forward to the next days;
/// - each day is sized to what the child usually finishes on that weekday, with a small stretch so it can grow;
/// - task length follows how long the child really takes, and tasks they would likely leave undone are kept short;
///   both come from `LearnerPredictor` (the Core ML model blended with the profile), or the profile alone without it;
/// - every chosen subject appears at least once a week, at most one task per subject a day, five tasks a day;
/// - topics follow syllabus order, and parent help stays within the support hours;
/// - finished topics come back for revision when due (`RevisionSchedule`): near the exam they take a growing share of
///   the tasks (at most `PlanningConfig.maxRevisionShare`), and children who finish their days get short revision
///   in the spare time;
/// - `TaskBandit` may shorten a task by one length bucket when shorter tasks clearly work better for the child.
///
/// Until the child has enough history, and whenever a planned week breaks a `PlanValidator` rule, the rule-based
/// plan is used instead.
struct AdaptivePlanEngine: PlanEngine {
    let profile: LearnerProfile
    var today: Date = .now
    /// What the trained model expects of each task. Nil plans from the child's own record alone.
    var predictor: LearnerPredictor? = LearnerPredictor.shared

    func plannedActivities(for request: PlanRequest) -> [WeekActivity] {
        let usualPlan = RuleBasedPlanEngine()
        guard profile.hasEnoughHistory else { return usualPlan.plannedActivities(for: request) }
        let planned = draft(for: request)
        var week = request.week
        week.activities = request.kept + planned
        let issues = PlanValidator().issues(in: week, for: request.child, completedTopicIDs: request.completedTopicIDs)
        return issues.isEmpty ? planned : usualPlan.plannedActivities(for: request)
    }

    /// The adaptive week before validation. Internal so tests can check it directly.
    func draft(for request: PlanRequest) -> [WeekActivity] {
        let subjects = request.child.subjectsToPlan
        guard !subjects.isEmpty, !request.days.isEmpty else { return [] }

        var draft = AdaptiveWeekDraft(request: request, subjects: subjects, profile: profile, predictor: predictor, today: today)
        draft.giveEverySubjectATask()
        draft.fillDays()
        draft.reviseSubjectsWithoutTasks()
        draft.addExamRevision()
        draft.addSpareTimeRevision()
        draft.lengthenShortTasks()
        draft.putTopicsIntoSlots()
        return draft.pastTasks + draft.days.flatMap { day in
            ordered(day.tasks, on: day.name, week: request.week, kept: day.keptTasks)
        }
    }

    /// The order of a coming day's planned tasks: harder new work first, revision last. When the family set a start
    /// time for the day, the hardest task is moved to start as near as it can to the hour the child usually finishes
    /// tasks (`LearnerProfile.preferredHour`), with the easiest tasks before it.
    func ordered(_ tasks: [WeekActivity], on day: String, week: WeeklyPlan, kept: [WeekActivity]) -> [WeekActivity] {
        func difficulty(_ task: WeekActivity) -> Double {
            (1 - profile.completionProbability(subject: task.subject)) + profile.hardShare(subject: task.subject)
        }
        var hardestFirst = tasks.filter { !$0.isRevision }.sorted {
            (-difficulty($0), $0.subject, $0.title) < (-difficulty($1), $1.subject, $1.title)
        }
        let revision = tasks.filter(\.isRevision).sorted { ($0.subject, $0.title) < ($1.subject, $1.title) }
        guard let bestHour = profile.preferredHour, let start = week.startTimes[day] else { return hardestFirst + revision }

        // Family tasks without a time come first in the day (`WeeklyPlan.activities(on:)`), so they use time first.
        let familyMinutes = kept.filter { $0.time == nil }.totalMinutes
        var minutesUntilBestHour = bestHour * 60 - Calendar.current.minuteOfDay(start) - familyMinutes
        var warmUp: [WeekActivity] = []
        // An easy task goes first as long as that brings the hardest one nearer to the best hour.
        while hardestFirst.count > 1, let easiest = hardestFirst.last, easiest.minutes < 2 * minutesUntilBestHour {
            warmUp.append(hardestFirst.removeLast())
            minutesUntilBestHour -= easiest.minutes
        }
        return warmUp + hardestFirst + revision
    }
}
