import Foundation

/// What a parent typed into the form for hosting an event, and how it becomes an `Event`.
struct HostEventDraft {
    static let customAges = "Custom range"
    static let ageGroups = ["Ages 4–7", "Ages 8–14", "Ages 12+", "Family friendly", "All ages", customAges]

    var title = ""
    var kind = Event.Kind.gathering
    var category: String?
    var about = ""
    var cover: PickedImage?

    var day = Calendar.current.adding(days: 7, to: .now)
    var starts = Self.time(9)
    var ends = Self.time(11)
    var mode = Event.Mode.inPerson
    var place: Place?
    var location = ""

    var ageGroup = "Ages 8–14"
    /// Only used with `customAges`. The oldest age can stay empty.
    var minAge = ""
    var maxAge = ""
    var parentPresence = Event.ParentPresence.required
    var isPaid = false
    var price = ""
    var faqs: [EventFAQ] = []

    /// A full hour today. Only the time counts, the day is chosen separately.
    private static func time(_ hour: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
    }

    // MARK: - Ages

    var usesCustomAges: Bool { ageGroup == Self.customAges }

    var areCustomAgesValid: Bool {
        guard let youngest = Int(minAge.trimmed), (0...99).contains(youngest) else { return false }
        if maxAge.isBlank { return true }
        guard let oldest = Int(maxAge.trimmed) else { return false }
        return (youngest...99).contains(oldest)
    }

    /// The ages as families see them: "Ages 5–9", "Ages 10+" or "Age 7".
    var ages: String {
        guard usesCustomAges, let youngest = Int(minAge.trimmed) else { return ageGroup }
        guard let oldest = Int(maxAge.trimmed) else { return "Ages \(youngest)+" }
        return youngest == oldest ? "Age \(youngest)" : "Ages \(youngest)–\(oldest)"
    }

    // MARK: - Making the event

    private var priceInRupees: Int? { Int(price.trimmed) }

    /// True once everything families need is filled in.
    var isComplete: Bool {
        !title.isBlank
            && category != nil
            && (mode == .online || place != nil)
            && (!usesCustomAges || areCustomAgesValid)
            && (!isPaid || (priceInRupees ?? 0) > 0)
    }

    func event(host: String) -> Event {
        let start = date(at: starts)
        let end = date(at: ends)
        let category = category ?? "Study"
        return Event(
            title: title.trimmed,
            category: category,
            kind: kind,
            start: start,
            // An end before the start is a mistake: such an event lasts two hours.
            end: end > start ? end : start.addingTimeInterval(2 * 3600),
            host: host,
            locality: mode == .online ? "Online" : place?.name ?? "",
            country: mode == .online ? "" : place?.country ?? "",
            location: location.trimmed,
            mode: mode,
            ages: ages,
            parentPresence: parentPresence,
            about: about.trimmed,
            faqs: answeredFAQs,
            price: isPaid ? priceInRupees : nil,
            symbol: Event.symbol(for: category),
            coverImage: cover,
            isHostedByMe: true
        )
    }

    /// The chosen day at the hour and minute of `time`.
    private func date(at time: Date) -> Date {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
        return Calendar.current.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0, second: 0, of: day) ?? day
    }

    /// Leaves out the questions without an answer, and the other way round.
    private var answeredFAQs: [EventFAQ] {
        faqs.map { EventFAQ(question: $0.question.trimmed, answer: $0.answer.trimmed) }
            .filter { !$0.question.isEmpty && !$0.answer.isEmpty }
    }
}
