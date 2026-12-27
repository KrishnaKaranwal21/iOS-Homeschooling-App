import Foundation

// MARK: - SyllabusTopic

struct SyllabusTopic: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let sourceURL: String
}

// MARK: - SyllabusChapter

struct SyllabusChapter: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let number: String
    let sourceURL: String
    let topics: [SyllabusTopic]
    /// "competency" for the areas of an Open Basic Education outline, otherwise a normal chapter.
    var kind: String? = nil
    var module: String? = nil
    var isOptional: Bool? = nil

    var isArea: Bool { kind == "competency" }
    /// "Chapter 3 · Fractions" or "Area 2 · Numbers".
    var numberedTitle: String { "\(isArea ? "Area" : "Chapter") \(number) · \(title)" }
}

// MARK: - ExamPaper

/// A link to an official NIOS question paper for a subject. Only links are bundled, never the papers.
struct ExamPaper: Codable, Hashable, Identifiable {
    /// "sample": the current sample paper with its marking scheme; "past": one subject's paper from a past exam;
    /// "archive": the NIOS page listing every recent session (one archive per session, for all subjects).
    let kind: String
    /// "Sample paper with marking scheme", "April 2015", …
    let title: String
    let url: String
    var id: String { url }
}

// MARK: - SyllabusSubject

struct SyllabusSubject: Identifiable, Codable, Hashable {
    let id: String
    let level: String
    var name: String
    let code: String?
    let sourceURL: String
    /// "outline" is a verified model curriculum; "lessons" is an official study-material index;
    /// "sourceOnly" has no verified topics.
    let coverage: String
    let chapters: [SyllabusChapter]
    /// Official question papers, newest first. Missing for levels without public exams and in older catalogues.
    var papers: [ExamPaper]? = nil

    var topics: [SyllabusTopic] { chapters.flatMap(\.topics) }
    var hasOutline: Bool { !topics.isEmpty }

    /// Every to-do the planner generates for this subject comes from these topics, in syllabus order.
    /// Official lesson indexes and published NIOS outlines both qualify; optional modules need a parent's choice
    /// before scheduling, and source-only subjects have no verified topics, so nothing is invented for them.
    var planningTopics: [SyllabusTopic] {
        guard coverage == "lessons" || coverage == "outline" else { return [] }
        return chapters.filter { $0.isOptional != true }.flatMap(\.topics)
    }
}

// MARK: - SyllabusCatalogue

/// The contents of `NIOSSyllabus.json`.
struct SyllabusCatalogue: Codable {
    let subjects: [SyllabusSubject]
}

// MARK: - SyllabusTopicStatus

enum SyllabusTopicStatus: String, CaseIterable {
    case notStarted = "Not started"
    case planned = "This week"
    case completed = "Completed"

    /// SF Symbol beside the status on a topic's page.
    var symbol: String {
        switch self {
        case .notStarted: "circle.dashed"
        case .planned: "calendar"
        case .completed: "checkmark"
        }
    }
}

// MARK: - SyllabusProgress

/// Topic progress is evidence from one child's saved activities, never inferred from a subject total.
struct SyllabusProgress {
    private let activitiesByTopic: [String: [WeekActivity]]
    let weekStart: Date
    private let weekEnd: Date

    init(plans: [WeeklyPlan], now: Date = .now, calendar: Calendar = .current) {
        var byTopic: [String: [WeekActivity]] = [:]
        var seen: Set<WeekActivity.ID> = []
        // The caller supplies the active plan first; a stale archived occurrence must not override it.
        for activity in plans.flatMap(\.activities) where seen.insert(activity.id).inserted {
            if let topicID = activity.syllabusTopicID { byTopic[topicID, default: []].append(activity) }
        }
        activitiesByTopic = byTopic
        weekStart = calendar.startOfLearningWeek(for: now)
        weekEnd = calendar.adding(days: 7, to: weekStart)
    }

    func activities(for topic: SyllabusTopic, subject: SyllabusSubject) -> [WeekActivity] {
        let subjectKey = NIOSSyllabus.subjectKey(subject.name)
        return (activitiesByTopic[topic.id] ?? [])
            .filter { NIOSSyllabus.subjectKey($0.subject) == subjectKey }
            .sorted { $0.date < $1.date }
    }

    func status(of topic: SyllabusTopic, subject: SyllabusSubject) -> SyllabusTopicStatus {
        let linked = activities(for: topic, subject: subject)
        if linked.contains(where: \.isDone) { return .completed }
        if linked.contains(where: { $0.date >= weekStart && $0.date < weekEnd }) { return .planned }
        return .notStarted
    }

    func count(_ status: SyllabusTopicStatus, in subject: SyllabusSubject) -> Int {
        subject.topics.filter { self.status(of: $0, subject: subject) == status }.count
    }
}
