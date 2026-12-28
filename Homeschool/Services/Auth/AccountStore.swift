import SwiftUI

/// The accounts used on this device and which one is signed in. Codes and sessions are checked by `AuthService`; this
/// only keeps each parent's name and profile.
// TODO: Prototype only. The profiles are saved in UserDefaults; load them from the server instead.
enum AccountStore {
    // MARK: - Saved values

    @AppStorage("mock.accounts") private static var storedAccounts = Data()
    /// The signed-in email. Nil after signing out.
    @AppStorage("mock.selectedAccountEmail") private static var selectedEmail: String?
    /// False until an account was chosen or signed out here. Older versions of the app never set it.
    @AppStorage("mock.hasSelectedAccount") private static var hasSelectedAccount = false
    /// Older versions kept the signed-in email only in the Keychain, under this name.
    private static let keychainKey = "mock.currentEmail"

    /// Every account, by its email.
    private static var accounts: [String: Account] {
        get { (try? JSONDecoder().decode([String: Account].self, from: storedAccounts)) ?? [:] }
        set { storedAccounts = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    // MARK: - The signed-in account

    static var current: Account? {
        if hasSelectedAccount { return selectedEmail.flatMap { accounts[normalized($0)] } }
        guard let email = Keychain.string(for: keychainKey), let account = accounts[normalized(email)] else { return nil }
        select(email)
        return account
    }

    /// Older versions could save a family without remembering who was signed in. When there is only one account, it must
    /// be theirs. Someone who signed out on purpose stays signed out.
    static func recoverLegacySession() -> Account? {
        if let current { return current }
        guard !hasSelectedAccount, accounts.count == 1, let account = accounts.values.first else { return nil }
        select(account.email)
        return account
    }

    /// Signs in to an existing account, adding a missing name, or makes a new one for a new email.
    @discardableResult
    static func signInOrCreate(email: String, name: String?) -> Account {
        let key = normalized(email)
        var account = accounts[key] ?? Account(email: key, name: "")
        if account.name.isEmpty, let name { account.name = name }
        accounts[key] = account
        select(key)
        return account
    }

    /// Makes another saved account the signed-in one.
    static func switchTo(_ email: String) {
        if exists(email) { select(email) }
    }

    /// Ends the session on this device. The account itself stays.
    static func signOut() { select(nil) }

    private static func select(_ email: String?) {
        selectedEmail = email.map(normalized)
        hasSelectedAccount = true
        Keychain.set(selectedEmail, for: keychainKey)
    }

    // MARK: - All accounts

    static var savedAccounts: [Account] { accounts.values.sorted { $0.email < $1.email } }

    static func exists(_ email: String) -> Bool { accounts[normalized(email)] != nil }

    static func update(_ account: Account) { accounts[normalized(account.email)] = account }

    /// Removes the account and ends the session.
    static func delete(_ email: String) {
        accounts[normalized(email)] = nil
        signOut()
    }

    // MARK: - Names

    /// The same spelling of an email everywhere, so one account is never saved twice.
    nonisolated static func normalized(_ email: String) -> String { email.trimmed.lowercased() }

    /// The name an account's events, chats and bookings are saved under.
    static func contentKey(for account: Account?) -> String {
        account.map { normalized($0.email) } ?? noAccountKey
    }

    /// The name used for content made without an account.
    static let noAccountKey = "local-family"
}
