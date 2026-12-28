import WidgetKit

/// One moment of the gatherings widget.
struct GatheringsEntry: TimelineEntry {
    let date: Date
    let events: [WidgetSnapshot.Event]
    /// False until the app has been opened for the first time.
    let hasApp: Bool

    var upcoming: [WidgetSnapshot.Event] { events.filter { $0.end > date } }
}

extension GatheringsEntry {
    init(date: Date, snapshot: WidgetSnapshot?) {
        self.init(date: date, events: snapshot?.events ?? [], hasApp: snapshot != nil)
    }
}

extension WidgetSnapshot.Event {
    /// "10:00 · Potheri"
    var timeAndPlace: String { "\(start.formatted(date: .omitted, time: .shortened)) · \(place)" }

    /// For the widget gallery.
    static let samples = [
        WidgetSnapshot.Event(id: "a", title: "Nature walk at the lake", start: .now.addingTimeInterval(86_400),
                             end: .now.addingTimeInterval(90_000), place: "Potheri", symbol: "leaf",
                             isGoing: true, isSaved: false, isHosting: false),
        WidgetSnapshot.Event(id: "b", title: "Maths games", start: .now.addingTimeInterval(3 * 86_400),
                             end: .now.addingTimeInterval(3 * 86_400 + 3_600), place: "Online", symbol: "function",
                             isGoing: false, isSaved: true, isHosting: false)
    ]
}
