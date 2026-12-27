import Foundation

// MARK: - GatherFeedCategory

/// The labels above the list of events: two general ones, and the categories an event can have.
enum GatherFeedCategory: String, CaseIterable, Identifiable {
    case explore = "Explore", yours = "Your events"
    case art = "Art", nature = "Nature", music = "Music", sports = "Sports", study = "Study"
    var id: String { rawValue }

    func includes(_ event: Event) -> Bool {
        switch self {
        // Explore is for finding new events: the ones you host or attend are under "Your events".
        case .explore: !(event.isRegistered || event.isHostedByMe)
        case .yours: event.isRegistered || event.isHostedByMe
        default: event.normalizedCategory == rawValue
        }
    }

    /// "Explore" and "Your events" come first, then the categories a child is interested in, then the others.
    static func ordered(interests: Set<String>) -> [Self] {
        let names = eventCategories(for: interests)
        let first: [Self] = [.explore, .yours] + allCases.filter { names.contains($0.rawValue) }
        return first + allCases.filter { !first.contains($0) }
    }

    /// Events in a category the child is interested in come first. Both groups are in date order.
    static func prioritize(_ events: [Event], interests: Set<String>) -> [Event] {
        let names = eventCategories(for: interests)
        return events.sorted { first, second in
            let firstFits = names.contains(first.normalizedCategory)
            let secondFits = names.contains(second.normalizedCategory)
            if firstFits != secondFits { return firstFits }
            if first.start != second.start { return first.start < second.start }
            return first.storageKey < second.storageKey
        }
    }

    /// The event categories that go with a child's interests. Coding, Space and Reading, for example, belong to Study.
    private static func eventCategories(for interests: Set<String>) -> Set<String> {
        Set(interests.map { Event.normalized($0) })
    }
}

// MARK: - GatherFeedFilter

/// What the parent is looking for on the Gather page.
struct GatherFeedFilter: Equatable {
    var query = ""
    var category = GatherFeedCategory.explore
    var freeOnly = false
    var onlineOnly = false

    /// True for an event that isn't over yet and fits everything the parent chose.
    func includes(_ event: Event) -> Bool {
        event.end >= .now
            && category.includes(event)
            && (!freeOnly || event.isFree)
            && (!onlineOnly || event.mode == .online)
            && matchesQuery(event)
    }

    private func matchesQuery(_ event: Event) -> Bool {
        let search = query.trimmed
        let words = [event.title, event.host, event.category, event.locality].joined(separator: " ")
        return search.isEmpty || words.localizedCaseInsensitiveContains(search)
    }
}
