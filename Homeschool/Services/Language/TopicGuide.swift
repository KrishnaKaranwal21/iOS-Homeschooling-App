import Foundation

// MARK: - TopicGuide

/// A task description written on this device by Apple's on-device language model for one verified syllabus topic.
/// Same shape as `ActivityGuide`, which stays the fallback whenever no guide exists.
struct TopicGuide: Codable, Equatable {
    /// A short, friendly name for the task, shown under the syllabus title.
    var childTitle: String
    var overview: String
    /// Explore, practise, reflect.
    var steps: [String]
    var materials: String

    /// Cleans up what the model returned and rejects anything outside the rules: three steps, sensible lengths,
    /// no links, and no title of another topic in the subject (the model must talk only about the topic it was given).
    static func checked(childTitle: String, overview: String, steps: [String], materials: String,
                        for request: TopicGuideRequest) -> TopicGuide? {
        func clean(_ text: String) -> String {
            text.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let guide = TopicGuide(childTitle: clean(childTitle), overview: clean(overview),
                               steps: steps.map(clean).filter { !$0.isEmpty }, materials: clean(materials))
        let all = ([guide.childTitle, guide.overview, guide.materials] + guide.steps).joined(separator: " ").lowercased()
        guard guide.steps.count == 3,
              (2...60).contains(guide.childTitle.count),
              (20...400).contains(guide.overview.count),
              guide.steps.allSatisfy({ (10...300).contains($0.count) }),
              (3...200).contains(guide.materials.count),
              !all.contains("http"), !all.contains("www.") else { return nil }
        // Teenagers get study methods, not activities for young children.
        if request.band == .teen, childishWords.contains(where: { all.contains($0) }) { return nil }
        if request.otherTopicTitles.contains(where: { all.contains($0.lowercased()) }) { return nil }
        // The guide must be about this topic: the overview uses at least one of its main words.
        let words = request.topicTitle.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count >= 4 }
        guard words.isEmpty || words.contains(where: { guide.overview.lowercased().contains($0.prefix(5)) }) else { return nil }
        return guide
    }
}

extension TopicGuide {
    /// Words that mark an activity for young children; a guide for a teenager that uses one is rejected.
    static let childishWords = ["crayon", "toy", "sticker", "colouring", "coloring", "play-doh", "playdough", "glitter",
                                "puppet", "doll"]
}

// MARK: - GuideAgeBand

/// How a guide is pitched: play for young children, hands-on with writing in the middle years, study methods for
/// teenagers preparing for exams.
enum GuideAgeBand: String, Hashable {
    case young, middle, teen
}

// MARK: - TopicGuideRequest

/// Everything the model is told about one task. Only syllabus facts and the child's age band and interests; no name.
struct TopicGuideRequest: Hashable {
    let topicID: String
    let topicTitle: String
    let subject: String
    let level: String
    let chapterTitle: String?
    /// The next topics in the chapter, for context only.
    let nextTopics: [String]
    let ageBand: String
    let interests: [String]
    let minutes: Int
    /// Longer titles of the subject's other topics, which a guide must not mention.
    let otherTopicTitles: [String]
    let band: GuideAgeBand
    /// A revision of a finished topic: recall, check against the lesson, explain.
    let isRevision: Bool

    /// Guides depend on the topic, level, task type and interests, not on the day, so each is written once. "v2":
    /// the age-aware instructions of 18 Dec 2026, so guides written before are written again.
    var cacheKey: String {
        "v2|\(topicID)|\(level)|\(isRevision ? "revision" : "new")|\(interests.sorted().joined(separator: ","))"
    }

    /// Builds the request for a planned task, or nil when the task has no verified topic or the family wrote their
    /// own steps (their words always win).
    @MainActor
    init?(activity: WeekActivity, child: Child) {
        guard let topicID = activity.syllabusTopicID,
              activity.smallSteps.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let subject = NIOSSyllabus.subject(named: activity.subject, level: child.level),
              let chapter = subject.chapters.first(where: { $0.topics.contains { $0.id == topicID } }),
              let topic = chapter.topics.first(where: { $0.id == topicID }) else { return nil }
        let index = chapter.topics.firstIndex(of: topic) ?? 0
        self.topicID = topicID
        topicTitle = topic.title
        self.subject = activity.subject
        level = Curriculum.displayName(for: child.level)
        chapterTitle = chapter.title == topic.title ? nil : chapter.title
        nextTopics = Array(chapter.topics.dropFirst(index + 1).prefix(2).map(\.title))
        ageBand = Self.ageBand(for: child)
        band = Self.band(for: child)
        isRevision = activity.isRevision
        interests = child.interests.sorted()
        minutes = activity.minutes
        let own = Set([topic.title.lowercased(), chapter.title.lowercased()])
        otherTopicTitles = subject.topics.map(\.title)
            .filter { $0.count >= 15 && !own.contains($0.lowercased()) && !topic.title.lowercased().contains($0.lowercased()) }
    }

    /// From the child's age when known, otherwise from the level.
    static func band(for child: Child) -> GuideAgeBand {
        if let birthDate = child.birthDate,
           let years = Calendar.current.dateComponents([.year], from: birthDate, to: .now).year, years > 3 {
            return years <= 10 ? .young : years <= 14 ? .middle : .teen
        }
        switch NIOSSyllabus.canonicalLevel(child.level) {
        case "Level A", "Level B": return .young
        case "Level C": return .middle
        default: return .teen
        }
    }

    static func ageBand(for child: Child) -> String {
        if let birthDate = child.birthDate,
           let years = Calendar.current.dateComponents([.year], from: birthDate, to: .now).year, years > 3 {
            return "about \(years) years old"
        }
        switch NIOSSyllabus.canonicalLevel(child.level) {
        case "Level A": return "about 7 years old"
        case "Level B": return "about 9 years old"
        case "Level C": return "about 12 years old"
        case "Grade 10": return "about 15 years old"
        default: return "about 17 years old"
        }
    }
}
