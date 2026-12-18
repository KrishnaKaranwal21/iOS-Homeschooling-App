import Foundation

/// The inputs of the Core ML outcome model for one task: what the learner profile knows that morning, plus the task
/// and its day. Names and order are the contract with `MLBackend/src/learnook_ml/features.py` (`FEATURE_NAMES`);
/// change both together. `LearnerPredictorTests` checks both sides against the same fixture.
struct LearnerFeatures: Equatable {
    /// Stands for "no exam date" and caps far-away dates.
    static let noExamDays = 365

    static let names = [
        "plannedMinutes", "helpMinutes", "weekday", "dayTasks", "dayMinutes",
        "subjectCompletion", "overallCompletion", "recentCompletion", "subjectPace",
        "weekdayFinishShare", "subjectHardShare", "resolvedTasks", "daysUntilExam", "isRevision",
    ]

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
    var isRevision: Double

    /// Values in `names` order.
    var values: [Double] {
        [plannedMinutes, helpMinutes, weekday, dayTasks, dayMinutes, subjectCompletion, overallCompletion,
         recentCompletion, subjectPace, weekdayFinishShare, subjectHardShare, resolvedTasks, daysUntilExam, isRevision]
    }

    init(plannedMinutes: Double, helpMinutes: Double, weekday: Double, dayTasks: Double, dayMinutes: Double,
         subjectCompletion: Double, overallCompletion: Double, recentCompletion: Double, subjectPace: Double,
         weekdayFinishShare: Double, subjectHardShare: Double, resolvedTasks: Double, daysUntilExam: Double,
         isRevision: Double = 0) {
        self.plannedMinutes = plannedMinutes
        self.helpMinutes = helpMinutes
        self.weekday = weekday
        self.dayTasks = dayTasks
        self.dayMinutes = dayMinutes
        self.subjectCompletion = subjectCompletion
        self.overallCompletion = overallCompletion
        self.recentCompletion = recentCompletion
        self.subjectPace = subjectPace
        self.weekdayFinishShare = weekdayFinishShare
        self.subjectHardShare = subjectHardShare
        self.resolvedTasks = resolvedTasks
        self.daysUntilExam = daysUntilExam
        self.isRevision = isRevision
    }

    /// The inputs for a task in `subject` on `date`, given what `profile` has learned so far.
    init(profile: LearnerProfile, subject: String, date: Date, plannedMinutes: Int, helpMinutes: Int,
         dayTasks: Int, dayMinutes: Int, examDate: Date?, isRevision: Bool = false, calendar: Calendar = .current) {
        let weekday = (calendar.component(.weekday, from: date) + 5) % 7
        var examDays = Self.noExamDays
        if let examDate, let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                                            to: calendar.startOfDay(for: examDate)).day {
            examDays = min(Self.noExamDays, max(0, days))
        }
        self.init(plannedMinutes: Double(plannedMinutes), helpMinutes: Double(helpMinutes), weekday: Double(weekday),
                  dayTasks: Double(dayTasks), dayMinutes: Double(dayMinutes),
                  subjectCompletion: profile.completionProbability(subject: subject),
                  overallCompletion: profile.overallCompletion,
                  recentCompletion: profile.recentCompletion,
                  subjectPace: profile.pace(subject: subject),
                  weekdayFinishShare: profile.weekdayFinishShare(on: WeeklyPlan.dayNames[weekday]),
                  subjectHardShare: profile.hardShare(subject: subject),
                  resolvedTasks: Double(profile.resolvedTasks),
                  daysUntilExam: Double(examDays), isRevision: isRevision ? 1 : 0)
    }
}
