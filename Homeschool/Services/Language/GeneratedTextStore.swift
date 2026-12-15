import Foundation
import Observation

/// Texts written by the on-device model, kept on this device: task guides (once per topic) and the day's plan note.
/// Views read from here and update when a text arrives.
@MainActor @Observable final class GeneratedTextStore {
    private(set) var guides: [String: TopicGuide] = [:]
    private(set) var notes: [String: String] = [:]
    private(set) var writing: Set<String> = []
    /// Keys that failed this launch, so a refusal is not retried on every screen.
    @ObservationIgnored private var failed: Set<String> = []
    @ObservationIgnored private let persists: Bool
    /// Swappable for tests.
    @ObservationIgnored var isModelAvailable: () -> Bool = { TopicGuideGenerator.isAvailable }
    @ObservationIgnored var writeGuide: (TopicGuideRequest) async -> TopicGuide? = { await TopicGuideGenerator.guide(for: $0) }
    @ObservationIgnored var writeNote: (String) async -> String? = { await TopicGuideGenerator.planNote(facts: $0) }

    private static let account = "local"

    init(persists: Bool = true) {
        self.persists = persists
        if persists {
            guides = LocalArchive.load([String: TopicGuide].self, category: "topicGuides", account: Self.account) ?? [:]
        }
    }

    func guide(for request: TopicGuideRequest) -> TopicGuide? { guides[request.cacheKey] }

    func isWriting(_ request: TopicGuideRequest) -> Bool { writing.contains(request.cacheKey) }

    /// Writes the missing guides one at a time (the model handles one request per session).
    func prepare(_ requests: [TopicGuideRequest]) async {
        var seen: Set<String> = []
        for request in requests where seen.insert(request.cacheKey).inserted {
            let key = request.cacheKey
            guard guides[key] == nil, !writing.contains(key), !failed.contains(key), isModelAvailable() else { continue }
            writing.insert(key)
            let guide = await writeGuide(request)
            writing.remove(key)
            guard let guide else { failed.insert(key); continue }
            guides[key] = guide
            if persists { LocalArchive.save(guides, category: "topicGuides", account: Self.account) }
        }
    }

    /// The model's wording of the plan note when it passed the number check, otherwise the plain version.
    func note(for facts: PlanNoteFacts) -> String { notes[facts.cacheKey] ?? facts.plainText }

    func prepareNote(_ facts: PlanNoteFacts) async {
        let key = facts.cacheKey
        guard notes[key] == nil, !writing.contains(key), !failed.contains(key), isModelAvailable() else { return }
        writing.insert(key)
        let text = await writeNote(facts.plainText)
        writing.remove(key)
        if let text, facts.accepts(text) { notes[key] = text } else { failed.insert(key) }
    }
}
