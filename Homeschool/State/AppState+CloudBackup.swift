import Foundation

/// Cloud backup of children's learning data (paid, optional). The phone stays the source of truth: a backup copies
/// up, a restore copies back and merges, and nothing here is ever shared with other parents or sent to a model.
extension AppState {
    /// Backs up now. Returns a message for the parent when it fails.
    @discardableResult
    func backUpToCloud() async -> String? {
        do {
            try await CloudBackupService.backUp(children: children, plans: weeklyPlans,
                                                events: { self.learningEvents.events(for: $0) })
            cloudBackup.lastBackup = .now
            return nil
        } catch CloudBackupService.Failure.notSubscribed {
            return "Your subscription isn’t active on the server yet. Try again in a minute, or use Restore purchases."
        } catch CloudBackupService.Failure.notSignedIn {
            return "Sign in to back up your children’s learning."
        } catch {
            return "The backup didn’t finish. Check your connection and try again."
        }
    }

    /// Automatic backup when the app opens, at most twice a day, while subscribed.
    func backUpIfDue() async {
        guard AuthService.currentUserID != nil else { return }
        await cloudBackup.start()
        guard cloudBackup.isSubscribed,
              (cloudBackup.lastBackup ?? .distantPast) < .now.addingTimeInterval(-12 * 3_600) else { return }
        await backUpToCloud()
    }

    /// Copies the cloud copy back to this phone: children it doesn't have are added, plans for children with no plan
    /// here are restored, and each learning log gets any events it's missing. Returns how many children came back.
    func restoreFromCloud() async throws -> Int {
        let backup = try await CloudBackupService.download()
        var restored = 0
        var family = children.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        for child in backup.children where !family.contains(where: { $0.id == child.id }) {
            family.append(child)
            restored += 1
        }
        if !family.isEmpty, family != children { children = family }
        for (childID, plan) in backup.plans where weeklyPlans[childID.uuidString] == nil {
            weeklyPlans[childID.uuidString] = plan
        }
        for (childID, events) in backup.events { learningEvents.replace(with: events, for: childID) }
        if !children.contains(where: { $0.id == selectedChildID }), let first = children.first {
            selectedChildID = first.id
        }
        return restored
    }
}
