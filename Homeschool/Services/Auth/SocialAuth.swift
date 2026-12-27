import Foundation

/// Signing in with Apple or Google.
// TODO: Prototype only. It returns a made-up parent, the way the real sign-ins return a name and an email.
//  - Apple: add the "Sign in with Apple" capability and use `ASAuthorizationAppleIDProvider`.
//    Apple only sends the name the first time, so save it right away.
//  - Google: add the GoogleSignIn package and call `GIDSignIn.sharedInstance.signIn(withPresenting:)`,
//    then read `user.profile?.name` and `user.profile?.email`.
enum SocialAuth {
    static func signIn(with provider: SocialProvider) async throws -> SocialProfile {
        try await Task.sleep(for: .milliseconds(700))
        switch provider {
        case .apple: return SocialProfile(name: "Maya Sharma", email: "maya.sharma@icloud.com")
        case .google: return SocialProfile(name: "Maya Sharma", email: "maya.sharma@gmail.com")
        }
    }
}
