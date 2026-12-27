import Foundation
import Observation

/// Task guides written by the on-device model. Each is written once and kept on this device. Views read them from here and
/// update when a new one arrives.
@MainActor @Observable
final class GeneratedTextStore {
    private(set) var guides: [String: TopicGuide] = [:]
    private(set) var writing: Set<String> = []
    /// Guides the model couldn't write since the app opened. They aren't tried again on every screen.
    @ObservationIgnored private var failed: Set<String> = []
    /// Tests turn this off so nothing is written to disk.
    @ObservationIgnored private let persists: Bool
    /// Tests swap these two, because they can't use the real model.
    @ObservationIgnored var isModelAvailable: () -> Bool = { TopicGuideGenerator.isAvailable }
    @ObservationIgnored var writeGuide: (TopicGuideRequest) async -> TopicGuide? = { await TopicGuideGenerator.guide(for: $0) }

    private static let account = "local"

    init(persists: Bool = true) {
        self.persists = persists
        if persists {
            guides = LocalArchive.load([String: TopicGuide].self, category: "topicGuides", account: Self.account) ?? [:]
        }
    }

    func guide(for request: TopicGuideRequest) -> TopicGuide? { guides[request.cacheKey] }

    func isWriting(_ request: TopicGuideRequest) -> Bool { writing.contains(request.cacheKey) }

    /// Writes the guides that are missing, one after another.
    func prepare(_ requests: [TopicGuideRequest]) async {
        for request in requests {
            let key = request.cacheKey
            let isMissing = guides[key] == nil && !writing.contains(key) && !failed.contains(key)
            guard isMissing, isModelAvailable() else { continue }
            writing.insert(key)
            let guide = await writeGuide(request)
            writing.remove(key)
            guard let guide else { failed.insert(key); continue }
            guides[key] = guide
            if persists { LocalArchive.save(guides, category: "topicGuides", account: Self.account) }
        }
    }
}
