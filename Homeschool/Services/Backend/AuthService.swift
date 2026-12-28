import Foundation
import Supabase

/// Email sign-in with a one-time code, through Supabase Auth. A new email gets an account automatically.
enum AuthService {
    enum Failure: LocalizedError {
        case notConfigured
        case wrongCode
        case couldNotSend

        var errorDescription: String? {
            switch self {
            case .notConfigured: "Sign-in isn’t set up yet."
            case .wrongCode: "That code isn’t right. Try again."
            case .couldNotSend: "We couldn’t send a code. Check your connection and try again."
            }
        }
    }

    /// Emails a 6-digit code.
    static func sendCode(to email: String) async throws {
        guard let client = Backend.client else { throw Failure.notConfigured }
        do {
            try await client.auth.signInWithOTP(email: AccountStore.normalized(email), shouldCreateUser: true)
        } catch {
            throw Failure.couldNotSend
        }
    }

    /// Checks the code. On success the session is kept by the Supabase client (in the Keychain).
    static func verify(email: String, code: String) async throws {
        guard let client = Backend.client else { throw Failure.notConfigured }
        do {
            try await client.auth.verifyOTP(email: AccountStore.normalized(email), token: code, type: .email)
        } catch {
            throw Failure.wrongCode
        }
    }

    /// The signed-in user's id on the server, if any.
    static var currentUserID: UUID? {
        Backend.client?.auth.currentUser?.id
    }

    static func signOut() async {
        try? await Backend.client?.auth.signOut()
    }

    /// Deletes the account on the server (`delete_my_account()`), then the local session.
    static func deleteAccount() async throws {
        guard let client = Backend.client, client.auth.currentUser != nil else { return }
        try await client.rpc("delete_my_account").execute()
        try? await client.auth.signOut()
    }
}
