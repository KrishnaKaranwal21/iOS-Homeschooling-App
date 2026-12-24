import Foundation

/// The inputs of the Core ML outcome model for one task: what the learner profile knows that morning, plus the task
/// and its day. Names and order are the contract with `MLBackend/src/learnook_ml/features.py` (`FEATURE_NAMES`);
/// change both together. `LearnerPredictorTests` checks both sides against the same fixture.
struct LearnerFeatures: Equatable {
    static let names = [
        "plannedMinutes", "helpMinutes", "weekday", "dayTasks", "dayMinutes",
        "subjectCompletion", "overallCompletion", "recentCompletion", "subjectPace",
        "weekdayFinishShare", "subjectHardShare", "resolvedTasks", "daysUntilExam", "isRevision",
    ]

    /// Stands for "no exam date" and caps far-away dates.
    static let noExamDays = 365

    var plannedMinutes: Double
    var helpMinutes: Double
    /// 0 = Monday … 6 = Sunday.
    var weekday: Double
    /// Tasks planned that day, this one included, and their minutes.
    var dayTasks: Double
    var dayMinutes: Double
    var subjectCompletion: Double
    var overallCompletion: Double
    var recentCompletion: Double
    var subjectPace: Double
    var weekdayFinishShare: Double
    var subjectHardShare: Double
    var resolvedTasks: Double
    var daysUntilExam: Double
    /// 1 for a revision of a finished topic, else 0.
    var isRevision = 0.0

    /// Values in `names` order.
    var values: [Double] {
        [plannedMinutes, helpMinutes, weekday, dayTasks, dayMinutes, subjectCompletion, overallCompletion,
         recentCompletion, subjectPace, weekdayFinishShare, subjectHardShare, resolvedTasks, daysUntilExam, isRevision]
    }
}

extension LearnerFeatures {
    /// The inputs for a task in `subject` on `date`, given what `profile` has learned so far.
    init(profile: LearnerProfile, subject: String, date: Date, plannedMinutes: Int, helpMinutes: Int,
         dayTasks: Int, dayMinutes: Int, examDate: Date?, isRevision: Bool = false, calendar: Calendar = .current) {
        let weekday = calendar.mondayBasedWeekday(of: date)
        var examDays = Self.noExamDays
        if let examDate {
            examDays = min(Self.noExamDays, max(0, calendar.wholeDays(from: date, to: examDate)))
        }
        self.init(plannedMinutes: Double(plannedMinutes),
                  helpMinutes: Double(helpMinutes),
                  weekday: Double(weekday),
                  dayTasks: Double(dayTasks),
                  dayMinutes: Double(dayMinutes),
                  subjectCompletion: profile.completionProbability(subject: subject),
                  overallCompletion: profile.overallCompletion,
                  recentCompletion: profile.recentCompletion,
                  subjectPace: profile.pace(subject: subject),
                  weekdayFinishShare: profile.weekdayFinishShare(on: WeeklyPlan.dayNames[weekday]),
                  subjectHardShare: profile.hardShare(subject: subject),
                  resolvedTasks: Double(profile.resolvedTasks),
                  daysUntilExam: Double(examDays),
                  isRevision: isRevision ? 1 : 0)
    }

    /// The inputs for a task of the usual length, before the planner has fitted it to the child.
    static func usualTask(in subject: String, for child: Child, subjectCount: Int, profile: LearnerProfile,
                          on date: Date, dayMinutes: Int, isRevision: Bool = false) -> LearnerFeatures {
        LearnerFeatures(profile: profile, subject: subject, date: date,
                        plannedMinutes: child.usualTaskMinutes(subjectCount: subjectCount),
                        helpMinutes: child.supportHours > 0 ? PlanningConfig.helpMinutesPerTask : 0,
                        dayTasks: min(PlanningConfig.maxTasksPerDay, subjectCount),
                        dayMinutes: dayMinutes, examDate: child.examDate, isRevision: isRevision)
    }
}
