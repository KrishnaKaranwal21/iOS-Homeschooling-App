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
    @ObservationIgnored var onGatheringChange: (() -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        notifyChats = defaults.object(forKey: "pref.notifyChats") as? Bool ?? true
        notifyCommunity = defaults.object(forKey: "pref.notifyCommunity") as? Bool ?? true
        notifyGatherings = defaults.object(forKey: "pref.notifyGatherings") as? Bool ?? true
        showProfile = defaults.object(forKey: "pref.showProfile") as? Bool ?? true
        smartPlanning = defaults.object(forKey: "pref.smartPlanning") as? Bool ?? true
        askAfterTicking = defaults.object(forKey: "pref.askAfterTicking") as? Bool ?? true
    }
}
