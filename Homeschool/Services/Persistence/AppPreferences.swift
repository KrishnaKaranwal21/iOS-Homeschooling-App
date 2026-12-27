import Foundation
import Observation

/// Shared settings drive the local demo experience as well as the switches in Settings.
@MainActor @Observable final class AppPreferences {
    private let defaults: UserDefaults
    var notifyChats: Bool { didSet { defaults.set(notifyChats, forKey: "pref.notifyChats") } }
    var notifyCommunity: Bool { didSet { defaults.set(notifyCommunity, forKey: "pref.notifyCommunity") } }
    var notifyGatherings: Bool {
        didSet {
            defaults.set(notifyGatherings, forKey: "pref.notifyGatherings")
            onGatheringChange?()
        }
    }
    var showProfile: Bool { didSet { defaults.set(showProfile, forKey: "pref.showProfile") } }
    /// The adaptive planner plans the coming days from each child's learning log. Off: the rule-based plan.
    var smartPlanning: Bool { didSet { defaults.set(smartPlanning, forKey: "pref.smartPlanning") } }
    /// After a task is ticked, ask how long it took and how hard it was (with Smart planning on).
    var askAfterTicking: Bool { didSet { defaults.set(askAfterTicking, forKey: "pref.askAfterTicking") } }
    /// Notify the parent when a child keeps skipping a subject or a day, slows down, or finds a subject hard.
    var notifyLearningAlerts: Bool { didSet { defaults.set(notifyLearningAlerts, forKey: "pref.notifyLearningAlerts") } }
    /// Habit alerts the parent dismissed on Home, by `LearningInsight.id`, with when.
    var dismissedInsights: [String: Date] { didSet { Self.store(dismissedInsights, "pref.dismissedInsights", defaults) } }
    /// Habit alerts already sent as a notification, by `LearningInsight.id`, with when.
    var notifiedInsights: [String: Date] { didSet { Self.store(notifiedInsights, "pref.notifiedInsights", defaults) } }
    @ObservationIgnored var onGatheringChange: (() -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        notifyChats = defaults.object(forKey: "pref.notifyChats") as? Bool ?? true
        notifyCommunity = defaults.object(forKey: "pref.notifyCommunity") as? Bool ?? true
        notifyGatherings = defaults.object(forKey: "pref.notifyGatherings") as? Bool ?? true
        showProfile = defaults.object(forKey: "pref.showProfile") as? Bool ?? true
        smartPlanning = defaults.object(forKey: "pref.smartPlanning") as? Bool ?? true
        askAfterTicking = defaults.object(forKey: "pref.askAfterTicking") as? Bool ?? true
        notifyLearningAlerts = defaults.object(forKey: "pref.notifyLearningAlerts") as? Bool ?? true
        dismissedInsights = Self.load("pref.dismissedInsights", defaults)
        notifiedInsights = Self.load("pref.notifiedInsights", defaults)
    }

    /// Forgets which alerts about these children were dismissed or sent. An alert's id contains the child's id.
    func forgetInsights(about childIDs: [Child.ID]) {
        func isAboutThem(_ insightID: String) -> Bool { childIDs.contains { insightID.contains($0.uuidString) } }
        dismissedInsights = dismissedInsights.filter { !isAboutThem($0.key) }
        notifiedInsights = notifiedInsights.filter { !isAboutThem($0.key) }
    }

    private static func store(_ value: [String: Date], _ key: String, _ defaults: UserDefaults) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }

    private static func load(_ key: String, _ defaults: UserDefaults) -> [String: Date] {
        guard let data = defaults.data(forKey: key) else { return [:] }
        return (try? JSONDecoder().decode([String: Date].self, from: data)) ?? [:]
    }
}
