import OSLog

/// Writes what went wrong to the device's log, which Xcode and the Mac's Console app can show.
enum AppLog {
    enum Area: String { case chats, gather, push, safety }

    /// For example `AppLog.failed("Loading chats", error, in: .chats)`.
    static func failed(_ action: String, _ error: Error, in area: Area) {
        let log = Logger(subsystem: "KK.Homeschool", category: area.rawValue)
        log.error("\(action, privacy: .public) failed: \(String(describing: error), privacy: .public)")
    }
}
