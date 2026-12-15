import Foundation

// MARK: - WeekActivity

struct WeekActivity: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = ""
    var subject = "Coding"
    var date: Date
    var time: Date? = nil
    var minutes = 45
    var helpMinutes = 15
    var repeatRule: ActivityRepeat = .never
    var reminder = false
    var smallSteps = ""
    var notes = ""
    var isDone = false
    var completedAt: Date? = nil
    /// Stable NIOS topic identity; absent in plans saved before the syllabus feature.
    var syllabusTopicID: String? = nil
    var isSyllabusGenerated: Bool? = nil
    /// Made by ticking a topic's circle on the syllabus page, so un-ticking it removes it again.
    var isQuickCompletion: Bool? = nil

    /// Older saves have no completion timestamp; retain their original scheduled-day credit.
    var creditDate: Date? { isDone ? (completedAt ?? date) : nil }

    /// A pending task the planner generated and the family has not customised. These follow the child's profile;
    /// completed and hand-made tasks never do.
    var isAutoPlanned: Bool {
        !isDone && time == nil && smallSteps.isEmpty && notes.isEmpty && !reminder
            && (isSyllabusGenerated == true || (syllabusTopicID == nil && TaskIdeas.isStock(title: title, subject: subject)))
    }

    mutating func setCompleted(_ completed: Bool, at date: Date = .now) {
        if completed && !isDone { completedAt = date }
        if !completed { completedAt = nil }
        isDone = completed
    }
}

// MARK: - ActivityRepeat

enum ActivityRepeat: String, Codable, CaseIterable {
    case never = "Does not repeat"
    case learningDays = "Every learning day"
    case daily = "Every day"
}

// MARK: - WeeklyPlan

/// A dated week belongs to one child; every saved edit and completion feeds Home and Progress.
struct WeeklyPlan: Codable, Equatable {
    static let dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    static let fullDayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    var weekStart: Date
    var days: [String]
    var hoursPerDay: Int
    var activities: [WeekActivity]
    var syllabusScheduleVersion: Int? = nil
    var startTimes: [String: Date] = [:]

    var weekEnd: Date { Calendar.current.date(byAdding: .day, value: 6, to: weekStart)! }

    func date(for day: String) -> Date {
        Calendar.current.date(byAdding: .day, value: Self.dayNames.firstIndex(of: day) ?? 0, to: weekStart)!
    }

    func day(for date: Date) -> String {
        let weekday = Calendar.current.component(.weekday, from: date)
        return Self.dayNames[(weekday + 5) % 7]
    }

    func activities(on day: String) -> [WeekActivity] {
        activities.filter { Calendar.current.isDate($0.date, inSameDayAs: date(for: day)) }
            .sorted { left, right in
                switch (left.time, right.time) {
                case let (a?, b?):
                    let calendar = Calendar.current
                    let leftMinute = calendar.component(.hour, from: a) * 60 + calendar.component(.minute, from: a)
                    let rightMinute = calendar.component(.hour, from: b) * 60 + calendar.component(.minute, from: b)
                    return leftMinute < rightMinute
                case (_?, nil): return true
                default: return false
                }
            }
    }

    func remainingActivities(on day: String) -> [WeekActivity] {
        activities(on: day).filter { !$0.isDone }
    }

    func completedActivities(on day: String) -> [WeekActivity] {
        activities(on: day).filter(\.isDone)
    }

    func learningSummary(on day: String, childName: String) -> DayLearningSummary {
        let completed = completedActivities(on: day)
        return DayLearningSummary(day: day, childName: childName,
                                  minutes: completed.reduce(0) { $0 + $1.minutes },
                                  activityCount: completed.count)
    }

    /// Completion keeps the activity in the learning log while the pending list hides it.
    @discardableResult
    mutating func complete(_ id: WeekActivity.ID) -> Bool {
        guard let index = activities.firstIndex(where: { $0.id == id }), !activities[index].isDone else { return false }
        activities[index].setCompleted(true)
        return true
    }

    /// Repeated activities have separate IDs, so removing this occurrence leaves other days alone.
    @discardableResult
    mutating func removeForDay(_ id: WeekActivity.ID) -> WeekActivity? {
        guard let index = activities.firstIndex(where: { $0.id == id }) else { return nil }
        return activities.remove(at: index)
    }

    func minutes(on day: String) -> Int {
        activities(on: day).reduce(0) { $0 + $1.minutes }
    }

    var plannedMinutes: Int { activities.reduce(0) { $0 + $1.minutes } }

    /// Adding a learning day leaves existing tasks and completion untouched.
    @discardableResult
    mutating func includeLearningDay(_ day: String) -> Bool {
        guard Self.dayNames.contains(day), !days.contains(day) else { return false }
        days = Self.dayNames.filter { days.contains($0) || $0 == day }
        return true
    }

    mutating func add(_ activity: WeekActivity) {
        var dates = [activity.date]
        if activity.repeatRule != .never {
            dates += Self.dayNames.compactMap { day in
                let date = date(for: day)
                guard date > activity.date,
                      activity.repeatRule == .daily || days.contains(day) else { return nil }
                return date
            }
        }
        for date in dates {
            var copy = activity
            copy.id = UUID()
            copy.date = date
            copy.setCompleted(false)
            activities.append(copy)
            let day = day(for: date)
            if !days.contains(day) { days.append(day) }
        }
        days.sort { Self.dayNames.firstIndex(of: $0)! < Self.dayNames.firstIndex(of: $1)! }
    }

    static func firstWeek(for child: Child, now: Date = .now, completedTopicIDs: Set<String> = []) -> WeeklyPlan {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let mondayOffset = (calendar.component(.weekday, from: today) + 5) % 7
        let start = calendar.date(byAdding: .day, value: -mondayOffset, to: today)!
        let days = dayNames.filter { child.learningDays.contains($0) }
        var plan = WeeklyPlan(weekStart: start, days: days, hoursPerDay: child.hoursPerDay, activities: [])
        plan.syllabusScheduleVersion = 1
        plan.activities = generatedActivities(for: child, days: days, in: plan, keeping: [], reusing: [], completedTopicIDs: completedTopicIDs, now: now)
        return plan
    }

    fileprivate static func generatedActivities(for child: Child, days: [String], in plan: WeeklyPlan,
                                                keeping kept: [WeekActivity],
                                                reusing old: [WeekActivity], completedTopicIDs: Set<String> = [], now: Date) -> [WeekActivity] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let subjects = NIOSSyllabus.selectedSubjects(for: child)
        let used = completedTopicIDs.union(kept.compactMap(\.syllabusTopicID))
        var queues = Dictionary(uniqueKeysWithValues: subjects.map { subject in
            (subject.id, subject.planningTopics.filter { !used.contains($0.id) })
        })
        var result: [WeekActivity] = []
        for day in days {
            let date = plan.date(for: day)
            guard date >= today else { continue }
            let fixed = kept.filter { calendar.isDate($0.date, inSameDayAs: date) }
            let budget = child.hoursPerDay * 60 - fixed.reduce(0) { $0 + $1.minutes }
            var help = max(0, child.supportHours * 60 - fixed.reduce(0) { $0 + $1.helpMinutes })
            guard budget >= 10 else { continue }
            let occupied = Set(fixed.map { NIOSSyllabus.subjectKey($0.subject) })
            var due: [(subject: SyllabusSubject, cutoff: Date, quota: Int)] = []
            for subject in subjects {
                guard !occupied.contains(NIOSSyllabus.subjectKey(subject.name)),
                      let count = queues[subject.id]?.count, count > 0 else { continue }
                let cutoff = child.examCutoff(for: subject, asOf: today)
                if let cutoff, date >= cutoff { continue }
                let sessions = cutoff.map { child.studyDays(from: date, before: $0) } ?? count
                let quota = (count + max(1, sessions) - 1) / max(1, sessions)
                due.append((subject, cutoff ?? .distantFuture, quota))
            }
            due.sort {
                if $0.cutoff != $1.cutoff { return $0.cutoff < $1.cutoff }
                if $0.quota != $1.quota { return $0.quota > $1.quota }
                return $0.subject.name < $1.subject.name
            }
            // Give each paper a slot before adding extra lessons to meet its deadline.
            var slots: [(SyllabusSubject, SyllabusTopic)] = []
            var round = 0
            while slots.count < budget / 10 {
                let previous = slots.count
                for entry in due where round < entry.quota && slots.count < budget / 10 {
                    guard let topic = queues[entry.subject.id]?.first else { continue }
                    slots.append((entry.subject, topic))
                    queues[entry.subject.id]?.removeFirst()
                }
                if slots.count == previous { break }
                round += 1
            }
            guard !slots.isEmpty else { continue }
            let bonus = due.count > 1 && due[0].cutoff < due[1].cutoff
                ? min(15, max(0, budget - 10 * slots.count)) : 0
            let base = (budget - bonus) / slots.count
            for (index, slot) in slots.enumerated() {
                let (subject, topic) = slot
                let minutes = base + (index == 0 ? budget - base * slots.count : 0)
                let support = min(15, minutes, help / (slots.count - index))
                help -= support
                var activity = WeekActivity(title: topic.title, subject: subject.name, date: date,
                    minutes: minutes, helpMinutes: support, syllabusTopicID: topic.id, isSyllabusGenerated: true)
                if let existing = old.first(where: { $0.syllabusTopicID == topic.id && calendar.isDate($0.date, inSameDayAs: date) }) {
                    activity.id = existing.id
                }
                result.append(activity)
            }
        }
        return result
    }

    /// Completed tasks and tasks the family wrote themselves stay; auto-planned pending tasks are rebuilt
    /// from the child's current subjects. Running it twice gives the same plan.
    func reconciled(with child: Child, completedTopicIDs: Set<String> = [], now: Date = .now) -> WeeklyPlan {
        var plan = self
        let wanted = Self.dayNames.filter { child.learningDays.contains($0) }
        let stock = activities.filter(\.isAutoPlanned)
        let kept = activities.filter { !$0.isAutoPlanned }
        plan.syllabusScheduleVersion = 1
        plan.hoursPerDay = child.hoursPerDay
        plan.activities = kept
        let generated = Self.generatedActivities(for: child, days: wanted, in: plan, keeping: kept, reusing: stock,
                                                  completedTopicIDs: completedTopicIDs, now: now)
        plan.activities = kept + generated
        let calendar = Calendar.current
        plan.days = Self.dayNames.filter { name in
            wanted.contains(name) || plan.activities.contains { calendar.isDate($0.date, inSameDayAs: plan.date(for: name)) }
        }
        return plan
    }

    /// Reuses this calendar week's saved edits and completion; a new week starts from the child's current curriculum and rhythm.
    static func homeWeek(for child: Child, savedPlan: WeeklyPlan?, now: Date = .now, completedTopicIDs: Set<String> = []) -> WeeklyPlan {
        let generated = firstWeek(for: child, now: now, completedTopicIDs: completedTopicIDs)
        if let savedPlan, Calendar.current.isDate(savedPlan.weekStart, inSameDayAs: generated.weekStart) {
            // Weeks saved before to-dos followed the syllabus are rebuilt once; edits and completions stay.
            return savedPlan.syllabusScheduleVersion != 1 || savedPlan.hasOffSyllabusAutoTasks(for: child)
                ? savedPlan.reconciled(with: child, completedTopicIDs: completedTopicIDs, now: now) : savedPlan
        }
        return generated
    }

    /// True when a pending, untouched planner task names something the child's syllabus does not:
    /// an old hand-written title, or a title that no longer matches the subject's verified topics.
    func hasOffSyllabusAutoTasks(for child: Child) -> Bool {
        activities.contains { activity in
            activity.isAutoPlanned && activity.syllabusTopicID == nil
                && !TaskIdeas.titles(for: activity.subject, level: child.level).contains(activity.title)
        }
    }
}
