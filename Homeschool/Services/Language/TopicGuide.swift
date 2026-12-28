import Foundation

/// A task description that Apple's on-device model wrote for one syllabus topic. It has the same parts as
/// `ActivityGuide`, the built-in text that shows whenever there is no such guide.
struct TopicGuide: Codable, Equatable {
    /// A short, friendly name for the task, shown under the syllabus title.
    var childTitle: String
    var overview: String
    /// Explore, practise, reflect.
    var steps: [String]
    var materials: String
}

// MARK: - Checking what the model wrote

extension TopicGuide {
    /// The model's answer, tidied up, or nil when it breaks one of the rules below.
    static func checked(childTitle: String, overview: String, steps: [String], materials: String,
                        for request: TopicGuideRequest) -> TopicGuide? {
        func onOneLine(_ text: String) -> String { text.replacingOccurrences(of: "\n", with: " ").trimmed }
        let guide = TopicGuide(childTitle: onOneLine(childTitle), overview: onOneLine(overview),
                               steps: steps.map(onOneLine).filter { !$0.isEmpty }, materials: onOneLine(materials))
        let followsRules = guide.hasGoodLengths
            && !guide.mentions(["http", "www."])
            && !(request.band == .teen && guide.mentions(childishWords))
            && !guide.mentions(request.otherTopicTitles)
            && guide.isAbout(request.topicTitle)
        return followsRules ? guide : nil
    }

    /// Exactly three steps, and nothing much too short or too long.
    private var hasGoodLengths: Bool {
        steps.count == 3
            && steps.allSatisfy { (10...300).contains($0.count) }
            && (2...60).contains(childTitle.count)
            && (20...400).contains(overview.count)
            && (3...200).contains(materials.count)
    }

    private func mentions(_ phrases: [String]) -> Bool {
        let everything = ([childTitle, overview, materials] + steps).joined(separator: " ").lowercased()
        return phrases.contains { everything.contains($0.lowercased()) }
    }

    /// Whether the overview uses at least one of the topic's main words. Five letters are enough, so "fractions" also
    /// matches "fraction".
    private func isAbout(_ topicTitle: String) -> Bool {
        let mainWords = topicTitle.lowercased().split { !$0.isLetter }.filter { $0.count >= 4 }
        return mainWords.isEmpty || mainWords.contains { overview.lowercased().contains($0.prefix(5)) }
    }

    /// Words from activities for young children. A teenager gets study methods instead.
    private static let childishWords = ["crayon", "toy", "sticker", "colouring", "coloring", "play-doh", "playdough",
                                        "glitter", "puppet", "doll"]
}
