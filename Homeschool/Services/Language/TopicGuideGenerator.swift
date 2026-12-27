import Foundation
import FoundationModels

/// Writes task descriptions with Apple's on-device language model (iOS 26 and later).
///
/// The model only words a description. It never picks topics, days or minutes, and it is never told the child's name.
/// Without the model (an older system or device, or Apple Intelligence switched off) there is no guide, and the app shows
/// its built-in text. Nothing leaves the device: Apple's Private Cloud Compute model is not used on purpose.
enum TopicGuideGenerator {
    /// True when the on-device model can be used right now.
    static var isAvailable: Bool {
        guard #available(iOS 26, *) else { return false }
        return SystemLanguageModel.default.isAvailable
    }

    /// A checked guide, or nil when the model is missing, refuses, or breaks a rule.
    static func guide(for request: TopicGuideRequest) async -> TopicGuide? {
        guard #available(iOS 26, *), isAvailable else { return nil }
        let session = LanguageModelSession(instructions: instructions(for: request))
        let options = GenerationOptions(samplingMode: .greedy, maximumResponseTokens: 500)
        guard let draft = try? await session.respond(to: guidePrompt(request), generating: GeneratedTopicGuide.self,
                                                     options: options).content else { return nil }
        return TopicGuide.checked(childTitle: draft.childTitle, overview: draft.overview, steps: draft.steps,
                                  materials: draft.materials, for: request)
    }

    // MARK: - Instructions

    /// The rules for every guide, then the ones for the child's age and for the kind of task. Without the last two the
    /// model asked students in Grades 10 to 12 for crayons, and worked the child's interests into every guide.
    static func instructions(for request: TopicGuideRequest) -> String {
        let ageInstructions = switch request.band {
        case .young: youngInstructions
        case .middle: middleInstructions
        case .teen: teenInstructions
        }
        let taskInstructions = request.isRevision ? revisionInstructions : newTopicInstructions
        return [baseInstructions, ageInstructions, taskInstructions].joined(separator: "\n")
    }

    private static let baseInstructions = """
        You write a short study guide for one homeschooled student in India who follows the NIOS curriculum. \
        A parent reads it with the student.
        Rules:
        - Name the topic in the overview, and make every step clearly about that topic.
        - Describe how to study the topic, not the topic itself: do not state facts, definitions, formulas, dates \
        or answers. The student learns those from the NIOS lesson, so say when to read it.
        - Talk only about the topic given. Do not name other chapters, books or websites.
        - Exactly three steps. Each step is one or two full sentences with one clear action.
        - Materials: name the few things needed in plain words, always including the NIOS lesson. Nothing sharp, \
        hot or unsafe.
        """

    private static let youngInstructions = """
        - The child is young (about 6 to 10). Use playful, hands-on activities with everyday objects at home, and \
        very short sentences.
        """

    private static let middleInstructions = """
        - The child is about 11 to 14. Mix one hands-on activity with writing a few lines in a notebook. Short, clear \
        sentences.
        """

    private static let teenInstructions = """
        - The student is a teenager preparing for NIOS exams. Use study methods that suit the subject: worked \
        examples for maths and accounts, a timeline for history, a labelled diagram for science, a short summary or \
        key lines for a story or poem, a flowchart for a process; and try the lesson's questions. Never suggest toys, \
        crayons, colouring, stickers or games for young children. Respectful, encouraging tone.
        """

    private static let newTopicInstructions = """
        - This is a new topic. First explore it, then practise it, then think back on what was learned.
        """

    private static let revisionInstructions = """
        - This is revision of a topic the student has already studied. First recall what they remember without the \
        book, then check it against the NIOS lesson and fix any gaps, then explain it or practise it once more. \
        Say in the overview that this is revision.
        """

    // MARK: - The task

    static func guidePrompt(_ request: TopicGuideRequest) -> String {
        var lines = ["Subject: \(request.subject)", "Level: NIOS \(request.level)"]
        if let chapter = request.chapterTitle { lines.append("Chapter: \(chapter)") }
        lines.append("Topic: \(request.topicTitle)")
        if !request.nextTopics.isEmpty {
            lines.append("Comes before (context only, do not cover): \(request.nextTopics.joined(separator: "; "))")
        }
        lines.append("Student: about \(request.age) years old")
        if !request.interests.isEmpty {
            lines.append("Interests: \(request.interests.joined(separator: ", ")) "
                + "(mention one only if it fits the topic naturally; otherwise leave them out)")
        }
        lines.append("Time for this task: \(request.minutes) minutes")
        lines.append(request.isRevision ? "Write the revision guide for this topic." : "Write the study guide for this topic.")
        return lines.joined(separator: "\n")
    }
}

/// The parts the model has to fill in, so its answer is never free text.
@available(iOS 26, *)
@Generable
private nonisolated struct GeneratedTopicGuide {
    @Guide(description: "A short, friendly name for the task, at most six words")
    var childTitle: String
    @Guide(description: "Two sentences about what the child will do. The first sentence uses the exact topic name")
    var overview: String
    @Guide(description: "Exactly three steps in the order the instructions give. One or two sentences each, each about the topic", .count(3))
    var steps: [String]
    @Guide(description: "Things needed, in one short sentence")
    var materials: String
}
