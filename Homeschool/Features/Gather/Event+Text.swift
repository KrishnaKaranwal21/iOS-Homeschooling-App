import Foundation

/// How the Gather pages write the date, time, address and link of an event.
extension Event {
    // MARK: - Date and time

    /// The date on a card in the list, such as "TODAY • 10:00 AM IST", "TOMORROW • …" or "SAT, 9 JAN • …".
    var feedDateText: String {
        let day: String
        if Calendar.current.isDateInToday(start) {
            day = "TODAY"
        } else if Calendar.current.isDateInTomorrow(start) {
            day = "TOMORROW"
        } else {
            day = start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)).uppercased()
        }
        return "\(day) • \(timeWithZone)"
    }

    /// "Saturday, 9 January 2027"
    var fullDateText: String { start.formatted(.dateTime.weekday(.wide).day().month(.wide).year()) }

    /// "10:00 AM IST"
    var timeWithZone: String { "\(time) \(timeZone)" }

    /// "10:00 AM – 12:00 PM IST"
    var timeRangeWithZone: String { "\(time) – \(end.formatted(date: .omitted, time: .shortened)) \(timeZone)" }

    private var timeZone: String { TimeZone.current.abbreviation(for: start) ?? TimeZone.current.identifier }

    // MARK: - Place

    /// The address after the name of the venue. The area and the country are added when it doesn't mention them.
    var addressDetailText: String {
        var parts = [locationLines.detail ?? ""].filter { !$0.isEmpty }
        for part in [locality, country] where !part.isEmpty {
            let isMentioned = parts.joined(separator: ", ").localizedCaseInsensitiveContains(part)
            if !isMentioned { parts.append(part) }
        }
        return parts.joined(separator: ", ")
    }

    /// The venue and its address on one line.
    var locationOnOneLine: String { location.replacingOccurrences(of: "\n", with: ", ") }

    /// The link to join an online event, when the host gave a complete one.
    var onlineURL: URL? {
        guard mode == .online, let url = URL(string: location.trimmed),
              ["https", "http"].contains(url.scheme?.lowercased() ?? ""), url.host != nil else { return nil }
        return url
    }
}
