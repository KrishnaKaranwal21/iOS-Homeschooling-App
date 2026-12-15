import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple's on-device language model (Foundation Models, iOS 26 and later), used only for wording: task descriptions
/// and the parent's plan note. It never picks topics, days or minutes. On older systems, unsupported devices, or with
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

    static let guideInstructions = """
        You write short study guides for one homeschooled child in India who follows the NIOS curriculum. \
        A parent reads the guide with the child.
        Rules:
        - Name the topic in the overview, and make every step clearly about that topic, \
        for example: find examples of it, sort or draw them, make a small table, explain it in your own words, \
        ask a question about it.
        - Describe how to study the topic, not the topic itself: do not state facts, definitions, formulas, dates \
        or answers. The child learns those from the NIOS lesson, so tell them when to read it.
        - Talk only about the topic given. Do not name other chapters, books or websites.
        - Use simple, warm English that suits the child's age. Short sentences.
        - Exactly three steps: first explore, then practise, then reflect.
        - Materials: everyday things found at home, and the NIOS lesson.
        """

    static func guidePrompt(_ request: TopicGuideRequest) -> String {
        var lines = ["Subject: \(request.subject)", "Level: NIOS \(request.level)"]
        if let chapter = request.chapterTitle { lines.append("Chapter: \(chapter)") }
        lines.append("Topic: \(request.topicTitle)")
        if !request.nextTopics.isEmpty {
            lines.append("Comes before (context only, do not cover): \(request.nextTopics.joined(separator: "; "))")
        }
        lines.append("Child: \(request.ageBand)")
        if !request.interests.isEmpty {
            lines.append("Child's interests: \(request.interests.joined(separator: ", ")) (use one to make it fun, only if it fits)")
        }
        lines.append("Time for this task: \(request.minutes) minutes")
        lines.append("Write the study guide for this topic.")
        return lines.joined(separator: "\n")
    }

    /// A checked guide for the request, or nil when the model is unavailable, refuses, or breaks a rule.
    static func guide(for request: TopicGuideRequest) async -> TopicGuide? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable {
            do {
                let session = LanguageModelSession(instructions: guideInstructions)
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

    static let noteInstructions = """
        You help a parent understand their child's study plan for the coming days. \
        Rewrite the facts you are given as two short, friendly sentences for the parent. \
        Use only the facts given; do not add numbers, reasons or advice that are not in them. Do not use lists.
        """

    /// The model's wording of the plan note, or nil. The caller checks every number against the facts.
    static func planNote(facts: String) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable {
            do {
                let session = LanguageModelSession(instructions: noteInstructions)
                let response = try await session.respond(to: "Facts:\n\(facts)", generating: GeneratedPlanNote.self,
                                                         options: GenerationOptions(samplingMode: .greedy,
                                                                                    maximumResponseTokens: 160))
                return response.content.note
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
    @Guide(description: "Exactly three steps: explore, practise, reflect. One or two sentences each, each about the topic", .count(3))
    var steps: [String]
    @Guide(description: "Everyday things needed, in one short sentence")
    var materials: String
}

@available(iOS 26.0, *)
@Generable
nonisolated struct GeneratedPlanNote {
    @Guide(description: "Two short sentences for the parent")
    var note: String
}
#endif
