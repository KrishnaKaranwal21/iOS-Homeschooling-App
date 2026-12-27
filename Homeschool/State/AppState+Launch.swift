import Foundation

/// Starting the app: loading what was saved, moving between the root screens, and the home location.
extension AppState {
    // MARK: - Loading what was saved

    /// Loads the family from the last launch.
    func restoreFamily() {
        if stage == .main, let saved = Self.decode([Child].self, from: storedChildren), !saved.isEmpty {
            showFamily(saved, selectedID: storedSelectedChildID)
        } else {
            selectedChildID = children[0].id
        }
        if let saved = Self.decode(Place.self, from: storedHomeLocation) {
            homeLocation = saved
        }
        weeklyPlans = Self.decode([String: WeeklyPlan].self, from: storedWeeklyPlans) ?? [:]
        savedRegistrant = Self.decode(Registrant.self, from: storedRegistrant)
        bookmarkedKeys = Self.bookmarks(from: storedBookmarks)
    }

    /// Shows these children, with the same one selected as last time if it is still there.
    func showFamily(_ saved: [Child], selectedID: String) {
        children = saved
        let lastSelected = findChild(UUID(uuidString: selectedID) ?? saved[0].id)
        selectedChildID = (lastSelected ?? saved[0]).id
    }

    /// Older versions of the app could forget which account was signed in. If this phone has exactly one, it is used
    /// again, together with everything the family made while the app didn't know the account.
    func recoverOldAccount() {
        guard let recovered = AccountStore.recoverLegacySession() else { return }
        account = recovered
        let key = AccountStore.contentKey(for: recovered)
        copyContentWithoutAccount([Event].self, category: "events", to: key)
        copyContentWithoutAccount([ChatThread].self, category: "chats", to: key)
        if bookingsByAccount[key] == nil, let bookings = bookingsByAccount[AccountStore.noAccountKey] {
            bookingsByAccount[key] = bookings
        }
        chats.reload(withSamples: false, account: key)
    }

    private func copyContentWithoutAccount<Content: Codable>(_ type: Content.Type, category: String, to key: String) {
        guard LocalArchive.load(type, category: category, account: key) == nil,
              let content = LocalArchive.load(type, category: category, account: AccountStore.noAccountKey) else { return }
        LocalArchive.save(content, category: category, account: key)
    }

    /// Keeps reminders, widgets and notifications up to date when a setting or a chat changes.
    func listenForChanges() {
        preferences.onGatheringChange = { [weak self] in self?.syncGatheringReminders() }
        chats.onThreadsChange = { [weak self] in self?.syncWidgets() }
        chats.onIncomingMessage = { [weak self] thread in
            guard let self, preferences.notifyChats else { return }
            addNotification(AppNotification(symbol: "bubble.left", title: thread.title, detail: thread.preview,
                                            time: "Just now", isNew: true))
        }
    }

    // MARK: - Moving between root screens

    func advance(to newStage: LaunchStage) {
        stage = newStage
        if newStage == .main {
            storedStage = "main"
            syncGatheringReminders()
        }
    }

    func resetOnboarding() {
        storedStage = nil
        children = [Child.empty]
        selectedChildID = children[0].id
        stage = .onboarding
    }

    // MARK: - Home location

    func setLiveLocation(_ on: Bool) {
        usesLiveLocation = on
        refreshLiveLocation()
    }

    /// Moves the home location to where the phone is, when the family turned that on.
    func refreshLiveLocation() {
        guard usesLiveLocation else { return }
        locationService.onPlace = { [weak self] place in self?.homeLocation = place }
        locationService.request()
    }
}
