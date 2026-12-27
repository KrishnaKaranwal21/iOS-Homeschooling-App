import Foundation

/// Several accounts can share one phone. The family's details are put away under the account's email when it signs out
/// or another account takes over, and come back when it signs in again.
extension AppState {
    /// What is put away for one account. The parts are stored as encoded data.
    private struct FamilySnapshot: Codable {
        var children: Data
        var selectedChildID: String
        var bookmarks: Data
        var registrant: Data
    }

    /// Every account's snapshot, by email.
    private var snapshots: [String: FamilySnapshot] {
        get { Self.decode([String: FamilySnapshot].self, from: storedSnapshots) ?? [:] }
        set { storedSnapshots = Self.encode(newValue) }
    }

    func saveSnapshot() {
        guard let email = account?.email else { return }
        snapshots[AccountStore.normalized(email)] = FamilySnapshot(
            children: Self.encode(children),
            selectedChildID: selectedChildID.uuidString,
            bookmarks: Self.encode(bookmarkedKeys.sorted()),
            registrant: savedRegistrant.map { Self.encode($0) } ?? Data())
    }

    /// Brings back an account's family. Returns false when it has none yet; the app then starts with an empty family.
    func restoreSnapshot(for email: String) -> Bool {
        guard let snapshot = snapshots[AccountStore.normalized(email)],
              let saved = Self.decode([Child].self, from: snapshot.children), !saved.isEmpty else {
            clearFamily()
            return false
        }
        showFamily(saved, selectedID: snapshot.selectedChildID)
        bookmarkedKeys = Self.bookmarks(from: snapshot.bookmarks)
        storedBookmarks = Self.encode(bookmarkedKeys.sorted())
        savedRegistrant = Self.decode(Registrant.self, from: snapshot.registrant)
        storedRegistrant = snapshot.registrant
        return true
    }

    func removeSnapshot(for email: String) {
        snapshots.removeValue(forKey: AccountStore.normalized(email))
    }

    /// Empties the family's details, for an account that starts from scratch.
    func clearFamily() {
        children = [Child.empty]
        selectedChildID = children[0].id
        bookmarkedKeys = []
        storedBookmarks = Data()
        savedRegistrant = nil
        storedRegistrant = Data()
        registrations = [:]
        events = events.map { event in
            var cleared = event
            cleared.updateRegistration(false)
            return cleared
        }
    }
}
