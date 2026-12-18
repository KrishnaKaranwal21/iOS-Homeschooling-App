import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple's on-device language model (Foundation Models, iOS 26 and later), used only for wording task descriptions.
/// It never picks topics, days or minutes, and it is never given the child's name. The parent's plan note, habit
/// alerts and weekly summary are written by the app itself, so their facts are always exact. On older systems, unsupported devices, or with
/// Apple Intelligence off, every call returns nil and the app uses its built-in text. Nothing leaves the device:
/// the Private Cloud Compute model is deliberately not used.
enum TopicGuideGenerator {
    /// True when the on-device model can be used right now.
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) { return SystemLanguageModel.default.isAvailable }
        #endif
        return false
    }

    /// Rules for every guide. The age and task parts follow (`instructions(for:)`). Tested on this Mac's on-device
    /// model with 7 topics on 18 Dec 2026: the first version asked Grade 10–12 students for crayons and drawing and
    /// forced the child's interest into every guide, so the rules now depend on age and task.
    static let baseInstructions = """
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

    static let youngInstructions = """
        - The child is young (about 6 to 10). Use playful, hands-on activities with everyday objects at home, and \
        very short sentences.
        """

    static let middleInstructions = """
        - The child is about 11 to 14. Mix one hands-on activity with writing a few lines in a notebook. Short, clear \
        sentences.
        """

    static let teenInstructions = """
        - The student is a teenager preparing for NIOS exams. Use study methods that suit the subject: worked \
        examples for maths and accounts, a timeline for history, a labelled diagram for science, a short summary or \
        key lines for a story or poem, a flowchart for a process; and try the lesson's questions. Never suggest toys, \
        crayons, colouring, stickers or games for young children. Respectful, encouraging tone.
        """

    static let newTopicInstructions = """
        - This is a new topic. First explore it, then practise it, then think back on what was learned.
        """

    static let revisionInstructions = """
        - This is revision of a topic the student has already studied. First recall what they remember without the \
        book, then check it against the NIOS lesson and fix any gaps, then explain it or practise it once more. \
        Say in the overview that this is revision.
        """

    /// The instructions for one request: base rules, then the age band, then new topic or revision.
    static func instructions(for request: TopicGuideRequest) -> String {
        let age: String
        switch request.band {
        case .young: age = youngInstructions
        case .middle: age = middleInstructions
        case .teen: age = teenInstructions
        }
        return [baseInstructions, age, request.isRevision ? revisionInstructions : newTopicInstructions].joined(separator: "\n")
    }

    static func guidePrompt(_ request: TopicGuideRequest) -> String {
        var lines = ["Subject: \(request.subject)", "Level: NIOS \(request.level)"]
        if let chapter = request.chapterTitle { lines.append("Chapter: \(chapter)") }
        lines.append("Topic: \(request.topicTitle)")
        if !request.nextTopics.isEmpty {
            lines.append("Comes before (context only, do not cover): \(request.nextTopics.joined(separator: "; "))")
        }
        lines.append("Student: \(request.ageBand)")
        if !request.interests.isEmpty {
            lines.append("Interests: \(request.interests.joined(separator: ", ")) (mention one only if it fits the topic naturally; otherwise leave them out)")
        }
        lines.append("Time for this task: \(request.minutes) minutes")
        lines.append(request.isRevision ? "Write the revision guide for this topic." : "Write the study guide for this topic.")
        return lines.joined(separator: "\n")
    }

    /// A checked guide for the request, or nil when the model is unavailable, refuses, or breaks a rule.
    static func guide(for request: TopicGuideRequest) async -> TopicGuide? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable {
            do {
                let session = LanguageModelSession(instructions: instructions(for: request))
                let response = try await session.respond(to: guidePrompt(request), generating: GeneratedTopicGuide.self,
                                                         options: GenerationOptions(samplingMode: .greedy,
                                                                                    maximumResponseTokens: 500))
                let draft = response.content
                return TopicGuide.checked(childTitle: draft.childTitle, overview: draft.overview, steps: draft.steps,
                                          materials: draft.materials, for: request)
            } catch {
                return nil
            }
        }
        #endif
        return nil
    }
}

#if canImport(FoundationModels)
/// The typed shape the model must fill (guided generation), so the answer is never free text.
@available(iOS 26.0, *)
@Generable
nonisolated struct GeneratedTopicGuide {
    @Guide(description: "A short, friendly name for the task, at most six words")
    var childTitle: String
    @Guide(description: "Two sentences about what the child will do. The first sentence uses the exact topic name")
    var overview: String
    @Guide(description: "Exactly three steps in the order the instructions give. One or two sentences each, each about the topic", .count(3))
    var steps: [String]
    @Guide(description: "Things needed, in one short sentence")
    var materials: String
}

#endif
