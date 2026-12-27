import LocalAuthentication

/// Makes sure it is the parent who opens or locks a chat with "Chat lock".
enum ChatAuth {
    /// Asks for Face ID, Touch ID or the passcode. A phone without any lock has nothing to ask, so it passes.
    static func unlock(reason: String) async -> Bool {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { return true }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}
