import Foundation

/// Task titles for every subject a family can choose in setup. They come from the bundled NIOS syllabus
/// (`NIOSSyllabus`), so Home, the week planner, Progress and the Syllabus tab always name the same topics. Subjects
/// without verified topics get general titles instead of invented chapters.
enum TaskIdeas {
    /// The subject's topics in syllabus order, or its general titles when it has no verified topics.
    static func titles(for subject: String, level: String) -> [String] {
        let topics = NIOSSyllabus.planningTopics(for: subject, level: level)
        return topics.isEmpty ? genericTitles(for: subject) : topics.map(\.title)
    }

    /// One of the general titles. They take turns, so a subject does not repeat the same task every day.
    static func genericTitle(for subject: String, turn: Int) -> String {
        let titles = genericTitles(for: subject)
        return titles[turn % titles.count]
    }

    /// Titles that claim no particular chapter.
    static func genericTitles(for subject: String) -> [String] {
        let name = subject.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return ["Explore \(name)", "Practise \(name)", "Review \(name) notes"]
    }

    /// True for titles the planner generated itself without a syllabus link, including the hand-written
    /// titles earlier versions saved. Those pending tasks are rebuilt from the syllabus when the plan is reconciled.
    static func isStock(title: String, subject: String) -> Bool {
        genericTitles(for: subject).contains(title) || LegacyTaskTitles.contains(title, subject: subject)
    }

    /// True for a verified topic's title saved without its topic link. Earlier versions of the rule planner made
    /// these once a subject's topics ran out; they looked family-made and were never rebuilt. Family tasks are
    /// always saved with `isSyllabusGenerated == false`, so only tasks without that mark are judged by this.
    static func isUnlinkedTopicTitle(_ title: String, subject: String) -> Bool {
        topicTitles.contains("\(NIOSSyllabus.subjectKey(subject))|\(title)")
    }

    /// "subject key|topic title" for every verified planning topic at every level.
    private static let topicTitles: Set<String> = Set(NIOSSyllabus.catalogue.subjects.flatMap { subject in
        subject.planningTopics.map { "\(NIOSSyllabus.subjectKey(subject.name))|\($0.title)" }
    })
}
