import SwiftUI

// MARK: - Account

/// The signed-in parent.
struct Account: Codable, Equatable {
    var email: String
    var name: String

    /// The fields below are optional so accounts saved by earlier versions still load.
    var mobile: String? = nil
    /// "A little about us" on the community profile.
    var bio: String? = nil
    /// What the family wants to connect for (see `CommunityOptions.lookingFor`).
    var lookingFor: [String]? = nil

    /// The first letter of the name, or of the email while there is no name.
    var initial: String { (name.isBlank ? email : name.trimmed).firstLetter }
}

// MARK: - SocialProvider

/// A company the family can sign in with instead of an email code.
enum SocialProvider {
    case google, apple

    var title: String {
        switch self {
        case .google: return "Google"
        case .apple:  return "Apple"
        }
    }
}

// MARK: - SocialProfile

/// What Apple or Google tells the app about the person who signed in.
struct SocialProfile {
    let name: String
    let email: String
}
