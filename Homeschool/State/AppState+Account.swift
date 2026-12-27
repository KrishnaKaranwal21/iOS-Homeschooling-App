import Foundation

/// The parent's account: profile details, signing in and out, switching accounts and deleting one.
extension AppState {
    // MARK: - Profile

    /// Saves the parent's name and mobile number. Returns false when there is no account.
    @discardableResult
    func updateAccount(name: String, mobile: String) -> Bool {
        guard var updated = account ?? AccountStore.current else { return false }
        updated.name = name.trimmed
        updated.mobile = mobile.trimmed
        saveAccount(updated)
        return true
    }

    /// Saves what other parents see on the community profile.
    func updateCommunityProfile(bio: String? = nil, lookingFor: [String]? = nil) {
        guard var updated = account else { return }
        if let bio { updated.bio = bio }
        if let lookingFor { updated.lookingFor = lookingFor }
        saveAccount(updated)
    }

    private func saveAccount(_ updated: Account) {
        AccountStore.update(updated)
        account = updated
        Task { await syncCommunity() }
    }

    /// The parent's name on their own pages.
    var parentName: String {
        let name = account?.name.trimmed ?? ""
        return name.isEmpty ? "Add your name" : name
    }

    /// What the parent's own details still miss.
    var missingParentDetails: [String] {
        var missing: [String] = []
        if (account?.name ?? "").isBlank { missing.append("Your name") }
        if (account?.mobile ?? "").isBlank { missing.append("Your mobile number") }
        return missing
    }

    /// What is still missing before someone can host: the parent's name and mobile, and each child's name, level and
    /// birth date.
    var missingProfileItems: [String] {
        var missing = missingParentDetails
        for child in children {
            let label = child.name.isBlank ? "your child" : child.name
            if child.name.isBlank { missing.append("Your child’s name") }
            if child.level.isEmpty { missing.append("NIOS level for \(label)") }
            if child.birthDate == nil { missing.append("Date of birth for \(label)") }
        }
        return missing
    }

    // MARK: - Signing in and out

    /// Called after a successful login. An account that already has family details goes straight to Home.
    /// A returning parent also gets the sample chats; a new account starts without any.
    func finishLogin(returning: Bool) {
        account = AccountStore.current
        restoreEvents()
        let hasFamily = account.map { restoreSnapshot(for: $0.email) } ?? false
        restoreBookings()
        chats.reload(withSamples: returning)
        advance(to: hasFamily ? .main : .setup)
        Task { await syncCommunity() }
    }

    /// Other accounts saved on this device.
    var otherAccounts: [Account] {
        let current = AccountStore.normalized(account?.email ?? "")
        return AccountStore.savedAccounts.filter { AccountStore.normalized($0.email) != current }
    }

    /// Switches to another saved account without signing in again.
    func switchAccount(to email: String) {
        saveSnapshot()
        AccountStore.switchTo(email)
        finishLogin(returning: true)
    }

    /// Signs out and goes back to the login page. The family's details are kept with the account.
    func signOut() {
        saveSnapshot()
        clearFamily()
        AccountStore.signOut()
        stopLiveUpdates()
        Task {
            await PushService.forget()      // before the session ends, while the token can still be removed
            await AuthService.signOut()
        }
        account = nil
        storedStage = nil
        stage = .login
    }

    // MARK: - Deleting the account

    /// Deletes the account and everything saved for it, on this device and on the server, then starts again from
    /// onboarding.
    func deleteAccount() {
        Task { try? await AuthService.deleteAccount() }
        forgetLearning()
        chats.deleteSavedChats()
        replaceEvents(with: MockData.eventsByDate)
        LocalArchive.remove("events", account: eventsAccountKey)
        if let email = account?.email {
            removeSnapshot(for: email)
            bookingsByAccount.removeValue(forKey: AccountStore.normalized(email))
            AccountStore.delete(email)
        }
        account = nil
        savedRegistrant = nil
        storedRegistrant = Data()
        bookmarkedKeys = []
        storedBookmarks = Data()
        registrations = [:]
        chats.reload(withSamples: false)
        resetOnboarding()
    }

    /// Deletes everything the app learned about the children: plans, learning log, pilot membership and alerts.
    private func forgetLearning() {
        let childIDs = children.map(\.id)
        for id in childIDs {
            learningEvents.removeAll(for: id)
            pilot.remove(id)
        }
        removeWeeks(of: childIDs)
        preferences.forgetInsights(about: childIDs)
        Task {
            await InsightNotifications.cancelAll()
            await ExamReminders.sync(children: [])
        }
    }
}
