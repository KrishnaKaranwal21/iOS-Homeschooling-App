import Foundation

/// Links from a widget into the app. `AppState.openWidgetLink` opens them.
nonisolated enum WidgetLink {
    static let scheme = "learnook"
    static let chats = URL(string: "learnook://chat")!
    static let gatherings = URL(string: "learnook://event")!

    static func today(child: UUID?) -> URL {
        URL(string: "learnook://today" + (child.map { "?child=\($0.uuidString)" } ?? ""))!
    }

    static func chat(_ id: UUID) -> URL { URL(string: "learnook://chat/\(id.uuidString)")! }

    /// The key holds the gathering's title, so it can have spaces and other characters a link has to encode.
    static func event(_ key: String) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = "event"
        components.path = "/" + key
        return components.url ?? gatherings
    }
}
