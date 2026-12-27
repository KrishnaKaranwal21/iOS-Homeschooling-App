import Foundation

/// How a guide is pitched: play for young children, hands-on work with some writing in the middle years, and study
/// methods for teenagers preparing for exams.
enum GuideAgeBand: String {
    case young, middle, teen
}

/// Everything the model is told about one task: syllabus facts and the child's age and interests. Never the name.
struct TopicGuideRequest {
    let topicID: String
    let topicTitle: String
    let subject: String
    let level: String
    /// Nil when the chapter is called the same as the topic.
    let chapterTitle: String?
    /// The next topics in the chapter, for context only.
    let nextTopics: [String]
    let age: Int
    let interests: [String]
    let minutes: Int
    /// The subject's other topics, which a guide must not mention. Short titles are left out: they are ordinary words.
    let otherTopicTitles: [String]
    /// A revision of a finished topic: recall, check against the lesson, explain.
    let isRevision: Bool

    var band: GuideAgeBand { age <= 10 ? .young : age <= 14 ? .middle : .teen }

    /// A guide depends on the topic, level, kind of task and interests, not on the day, so each is written once.
    /// Raise "v2" when the instructions change, and every guide is written again.
    var cacheKey: String {
        "v2|\(topicID)|\(level)|\(isRevision ? "revision" : "new")|\(interests.joined(separator: ","))"
    }

    /// Nil when the task has no verified topic, or when the family wrote their own steps: their words always win.
    init?(activity: WeekActivity, child: Child) {
        guard let topicID = activity.syllabusTopicID, activity.smallSteps.isBlank,
              let subject = NIOSSyllabus.subject(named: activity.subject, level: child.level),
              let chapter = subject.chapters.first(where: { $0.topics.contains { $0.id == topicID } }),
              let index = chapter.topics.firstIndex(where: { $0.id == topicID }) else { return nil }
        let topicTitle = chapter.topics[index].title
        self.topicID = topicID
        self.topicTitle = topicTitle
        self.subject = activity.subject
        level = Curriculum.displayName(for: child.level)
        chapterTitle = chapter.title == topicTitle ? nil : chapter.title
        nextTopics = chapter.topics.dropFirst(index + 1).prefix(2).map(\.title)
        age = Self.age(of: child)
        interests = child.interests.sorted()
        minutes = activity.minutes
        otherTopicTitles = subject.topics.map(\.title).filter { title in
            let isPartOfThisTopic = topicTitle.lowercased().contains(title.lowercased())
            return title.count >= 15 && !isPartOfThisTopic && title.lowercased() != chapter.title.lowercased()
        }
        isRevision = activity.isRevision
    }

    /// The child's age, or the usual age at their level when the birth date is missing or can't be right.
    private static func age(of child: Child) -> Int {
        if let birthDate = child.birthDate {
            let age = AgeRules.age(of: birthDate, on: .now)
            if age > 3 { return age }
        }
        switch NIOSSyllabus.canonicalLevel(child.level) {
        case "Level A": return 7
        case "Level B": return 9
        case "Level C": return 12
        case "Grade 10": return 15
        default: return 17
        }
    }
}
