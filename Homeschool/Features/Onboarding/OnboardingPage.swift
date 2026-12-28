/// The three pages of the introduction, in their order.
enum OnboardingPage: CaseIterable {
    case roadmap, community, inspiration

    var title: String {
        switch self {
        case .roadmap: "Less guessing.\nMore growing."
        case .community: "Your people.\nYour kind of liking."
        case .inspiration: "You don’t have to\ndo it all."
        }
    }

    var subtitle: String {
        switch self {
        case .roadmap: "A schedule shaped around your child and their interests, a week that works for you."
        case .community: "Find nearby parents, start a chat,\nand turn shared interests into playdates."
        case .inspiration: "Find classes and workshops nearby.\nOr bring your own community together."
        }
    }

    /// A small line with a lock under the subtitle.
    var privacyNote: String? {
        self == .community ? "Your area is visible. Your address isn’t." : nil
    }
}
