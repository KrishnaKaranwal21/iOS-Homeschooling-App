import SwiftUI

/// The four root-screen stages `RootView` switches between.
enum LaunchStage { case onboarding, login, setup, main }

/// Everything the app knows about the signed-in family, in one place that every screen reads.
///
/// The stored properties are here because `@Observable` can't watch properties declared in extensions. What the app
/// does with them is in the `AppState+*.swift` files, one for each area.
@MainActor
@Observable
final class AppState {
    // MARK: - Helpers with their own data

    let locationService = LocationService()
    let eventLocations = EventLocationStore()
    let chats = ChatStore()
    let preferences = AppPreferences()
    let gatheringReminders = GatheringReminders()
    /// What happened to each child's tasks. The planner learns from it (see `saveWeek`).
    let learningEvents = LearningEventLog()
    /// The optional paid cloud backup of learning data (Settings → Privacy → Cloud backup).
    let cloudBackup = CloudBackupStore()
    /// The Smart planning pilot, if the family joined (see `AppState+Pilot`).
    let pilot = PilotStore()
    /// Task guides and plan notes written by the on-device model (see `AppState+Language`).
    let generatedText = GeneratedTextStore()

    // MARK: - Navigation

    var stage: LaunchStage = .onboarding

    var popup: AppPopup?

    var gatherPath = NavigationPath()

    var scrollEventToQuestions = false

    /// Pages that cover the tab bar (an open chat) count themselves in, so the iPad bottom bar can hide too.
    var tabBarHideCount = 0

    var hidesTabBar: Bool { tabBarHideCount > 0 }

    // MARK: - Family

    var account: Account? = AccountStore.current

    /// Never empty: without a saved family it holds one empty child.
    var children: [Child] = [Child.empty] {
        didSet { saveChildren(); syncWidgets() }
    }

    var selectedChildID = UUID() {
        didSet { storedSelectedChildID = selectedChildID.uuidString; syncWidgets() }
    }

    /// The child every tab is showing.
    var child: Child {
        get { findChild(selectedChildID) ?? children[0] }
        set {
            if let index = children.firstIndex(where: { $0.id == newValue.id }) {
                children[index] = newValue
            }
        }
    }

    /// Every saved week. `AppState+Planning` explains the keys.
    var weeklyPlans: [String: WeeklyPlan] = [:] {
        didSet { storedWeeklyPlans = Self.encode(weeklyPlans); syncWidgets() }
    }

    /// The card shown when a day's work is done.
    var dailyWrapUp: DayLearningSummary?

    var homeLocation: Place = .potheri {
        didSet { storedHomeLocation = Self.encode(homeLocation) }
    }

    var usesLiveLocation: Bool {
        get { access(keyPath: \.usesLiveLocation); return storedUsesLiveLocation }
        set { withMutation(keyPath: \.usesLiveLocation) { storedUsesLiveLocation = newValue } }
    }

    // MARK: - Gather

    var events: [Event] = MockData.eventsByDate {
        didSet {
            guard !isReplacingEvents else { return }
            saveEvents()
            syncGatheringReminders()
            syncWidgets()
        }
    }

    /// True while the whole list is replaced, which saves it once at the end (see `replaceEvents`).
    @ObservationIgnored var isReplacingEvents = false

    /// The account whose events are shown now. They are saved under this name.
    @ObservationIgnored var eventsAccountKey = AccountStore.noAccountKey

    var registrations: [Event.ID: Registration] = [:] {
        didSet { syncWidgets() }
    }

    /// What the parent typed into the last registration form, to fill in the next one.
    var savedRegistrant: Registrant?

    /// Saved events by `Event.storageKey`, because the ids of the sample events change at every launch.
    var bookmarkedKeys: Set<String> = [] {
        didSet { syncGatheringReminders(); syncWidgets() }
    }

    // MARK: - Community

    /// Parents in Community: real profiles from the server once signed in there, else the sample parents.
    var communityParents: [Parent] = MockData.parents

    var requestedParents: Set<Parent.ID> = []

    var requestIntroductions: [Parent.ID: String] = [:]

    var connectedParents: Set<Parent.ID> = MockData.initiallyConnected

    var notifications: [AppNotification] = MockData.notifications

    // MARK: - Live updates from the server

    /// Listens for new messages and other changes while the parent is signed in to the server.
    @ObservationIgnored var liveUpdates: Task<Void, Never>?
    @ObservationIgnored var isRefreshWaiting = false
    @ObservationIgnored var waitingRefreshIncludesCommunity = false

    // MARK: - Saved on this device

    // The properties above write their values into these, and `restoreFamily` reads them back at launch.
    // `@Observable` can't watch a property that has a wrapper such as `@AppStorage`, so each value is kept twice.
    @ObservationIgnored @AppStorage("stage") var storedStage: String?
    @ObservationIgnored @AppStorage("usesLiveLocation") var storedUsesLiveLocation = false
    @ObservationIgnored @AppStorage("selectedChildID") var storedSelectedChildID = ""
    @ObservationIgnored @AppStorage("weeklyPlans") var storedWeeklyPlans = Data()
    @ObservationIgnored @AppStorage("children") var storedChildren = Data()
    @ObservationIgnored @AppStorage("homeLocation") var storedHomeLocation = Data()
    @ObservationIgnored @AppStorage("savedRegistrant") var storedRegistrant = Data()
    @ObservationIgnored @AppStorage("bookmarkedEvents") var storedBookmarks = Data()
    @ObservationIgnored @AppStorage("eventBookingsByAccount") var storedBookings = Data()
    @ObservationIgnored @AppStorage("accountSnapshots") var storedSnapshots = Data()

    static func encode<T: Encodable>(_ value: T) -> Data {
        (try? JSONEncoder().encode(value)) ?? Data()
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data) -> T? {
        data.isEmpty ? nil : try? JSONDecoder().decode(type, from: data)
    }

    // MARK: - Launch

    init() {
        if storedStage == "main" {
            if account == nil { recoverOldAccount() }
            // Set before the children are loaded: their exam reminders are only scheduled in the main app.
            stage = .main
        }
        restoreFamily()
        restoreEvents()
        restoreBookings()
        listenForChanges()
    }
}
