import Foundation
import Observation

/// The switches in Settings and which habit alerts the parent has seen, saved on this device.
@MainActor @Observable
final class AppPreferences {
    private let defaults: UserDefaults

    // MARK: - Notifications

    var notifyChats: Bool { didSet { defaults.set(notifyChats, forKey: "pref.notifyChats") } }
    var notifyCommunity: Bool { didSet { defaults.set(notifyCommunity, forKey: "pref.notifyCommunity") } }
    var notifyGatherings: Bool {
        didSet {
            defaults.set(notifyGatherings, forKey: "pref.notifyGatherings")
            onGatheringChange?()
        }
    }
    /// Tell the parent when a child keeps skipping a subject or a day, slows down, or finds a subject hard.
    var notifyLearningAlerts: Bool { didSet { defaults.set(notifyLearningAlerts, forKey: "pref.notifyLearningAlerts") } }

    @ObservationIgnored var onGatheringChange: (() -> Void)?

    // MARK: - Privacy and planning

    var showProfile: Bool { didSet { defaults.set(showProfile, forKey: "pref.showProfile") } }
    /// The adaptive planner plans the coming days from each child's learning log. Off: the rule-based plan.
    var smartPlanning: Bool { didSet { defaults.set(smartPlanning, forKey: "pref.smartPlanning") } }
    /// After a task is ticked, ask how long it took and how hard it was (with Smart planning on).
    var askAfterTicking: Bool { didSet { defaults.set(askAfterTicking, forKey: "pref.askAfterTicking") } }

    // MARK: - Habit alerts

    /// When each alert was dismissed on Home, by `LearningInsight.id`.
    var dismissedInsights: [String: Date] {
        didSet { defaults.set(try? JSONEncoder().encode(dismissedInsights), forKey: "pref.dismissedInsights") }
    }
    /// When each alert was sent as a notification, by `LearningInsight.id`.
    var notifiedInsights: [String: Date] {
        didSet { defaults.set(try? JSONEncoder().encode(notifiedInsights), forKey: "pref.notifiedInsights") }
    }

    /// Forgets which alerts about these children were dismissed or sent. An alert's id contains the child's id.
    func forgetInsights(about childIDs: [Child.ID]) {
        func isAboutThem(_ insightID: String) -> Bool { childIDs.contains { insightID.contains($0.uuidString) } }
        dismissedInsights = dismissedInsights.filter { !isAboutThem($0.key) }
        notifiedInsights = notifiedInsights.filter { !isAboutThem($0.key) }
    }

    // MARK: - Loading

    init(defaults: UserDefaults = .standard) {
        /// Every switch is on until the family turns it off.
        func isOn(_ key: String) -> Bool { defaults.object(forKey: key) as? Bool ?? true }
        func dates(_ key: String) -> [String: Date] {
            defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([String: Date].self, from: $0) } ?? [:]
        }
        self.defaults = defaults
        notifyChats = isOn("pref.notifyChats")
        notifyCommunity = isOn("pref.notifyCommunity")
        notifyGatherings = isOn("pref.notifyGatherings")
        notifyLearningAlerts = isOn("pref.notifyLearningAlerts")
        showProfile = isOn("pref.showProfile")
        smartPlanning = isOn("pref.smartPlanning")
        askAfterTicking = isOn("pref.askAfterTicking")
        dismissedInsights = dates("pref.dismissedInsights")
        notifiedInsights = dates("pref.notifiedInsights")
    }
}
