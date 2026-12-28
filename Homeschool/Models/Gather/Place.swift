import SwiftUI

/// A place a family can filter by or host in: a nearby area, a city, a country, or the whole world.
struct Place: Identifiable, Hashable, Codable {
    enum Kind: String, Codable { case nearby, area, city, country, world }

    var name: String
    var detail: String
    var country: String
    var kind: Kind

    var id: String { "\(kind.rawValue)|\(name)|\(country)" }

    static let nearYou = Place(name: "Near you", detail: "Potheri, Guduvanchery and nearby areas", country: "India", kind: .nearby)
    static let world = Place(name: "All over the world", detail: "Every event, anywhere", country: "", kind: .world)
    static let potheri = Place(name: "Potheri", detail: "Chennai area, India", country: "India", kind: .area)
}

/// The places offered in the location picker, and the rules for what belongs to each of them.
enum PlaceCatalog {
    /// Closest areas first. These are shown at the top of the list.
    static let nearby = areas(["Potheri", "Guduvanchery", "Urapakkam", "Chengalpattu", "Maraimalai Nagar", "Tambaram",
                               "Kattankulathur"], around: "Chennai")

    /// Areas in Mumbai that have families or events.
    static let mumbaiAreas = areas(["Kharghar", "Navi Mumbai"], around: "Mumbai")

    static let india: [Place] = [
        Place(name: "India", detail: "Whole country", country: "India", kind: .country)
    ] + ["Chennai", "Mumbai", "Delhi", "Bengaluru", "Hyderabad", "Kolkata", "Pune", "Ahmedabad",
         "Jaipur", "Kochi", "Coimbatore", "Madurai", "Thane", "Goa"]
        .map { Place(name: $0, detail: "India", country: "India", kind: .city) }

    static let worldCountries: [Place] = [
        "United States", "United Kingdom", "Canada", "Australia", "Singapore", "United Arab Emirates",
        "Germany", "France", "Japan", "New Zealand", "Malaysia", "Sri Lanka", "Nepal", "South Africa"
    ].map { Place(name: $0, detail: "Country", country: $0, kind: .country) }

    static let worldCities: [Place] = [
        ("London", "United Kingdom"), ("New York", "United States"), ("San Francisco", "United States"),
        ("Toronto", "Canada"), ("Sydney", "Australia"), ("Melbourne", "Australia"),
        ("Singapore", "Singapore"), ("Dubai", "United Arab Emirates"), ("Paris", "France"),
        ("Berlin", "Germany"), ("Tokyo", "Japan"), ("Kuala Lumpur", "Malaysia"),
        ("Colombo", "Sri Lanka"), ("Kathmandu", "Nepal"), ("Auckland", "New Zealand")
    ].map { city, country in Place(name: city, detail: country, country: country, kind: .city) }

    static var all: [Place] { nearby + mumbaiAreas + india + worldCountries + worldCities }

    private static func areas(_ names: [String], around city: String) -> [Place] {
        names.map { Place(name: $0, detail: "\(city) area, India", country: "India", kind: .area) }
    }

    /// Areas that belong to a city, so choosing "Chennai" also shows events in Potheri and nearby.
    private static let areasByCity: [String: Set<String>] = [
        "Chennai": Set(nearby.map(\.name)),
        "Mumbai": Set(mumbaiAreas.map(\.name)),
        "Thane": Set(mumbaiAreas.map(\.name))
    ]
}

// MARK: - Matching

extension PlaceCatalog {
    /// Whether an event is relevant to the place chosen in the filter.
    static func matches(_ event: Event, selection: Place, home: Place = .potheri) -> Bool {
        if event.mode == .online { return true }
        switch selection.kind {
        case .world:   return true
        case .nearby:  return isNearby(event.locality, home: home)
        case .country: return isSame(event.country, selection.country)
        case .area:    return isSame(event.locality, selection.name)
        case .city:    return isSame(event.locality, selection.name) || isArea(event.locality, of: selection.name)
        }
    }

    /// Community filter for the place chosen in the picker. "Near you" keeps the 10 km rule;
    /// any other choice lists the parents who live in that area, city or country.
    static func matchesCommunity(_ parent: Parent, selection: Place, home: Place) -> Bool {
        switch selection.kind {
        case .nearby:
            return matchesCommunity(parent, home: home)
        case .world:
            return true
        case .country:
            return isSame(parent.country, selection.country) || isSame(parent.country, selection.name)
        case .area:
            return isSame(parent.place, selection.name)
        case .city:
            if isSame(parent.city, selection.name) || isSame(parent.place, selection.name) { return true }
            if isArea(parent.place, of: selection.name) { return true }
            // Places found through map search can come back as "Panaji, Goa" style names.
            return !selection.name.isEmpty
                && (parent.city.localizedCaseInsensitiveContains(selection.name)
                    || selection.name.localizedCaseInsensitiveContains(parent.city)
                    || selection.name.localizedCaseInsensitiveContains(parent.place))
        }
    }

    /// "Near you" for parents: within 10 km, and in or around the home place the family set.
    static func matchesCommunity(_ parent: Parent, home: Place) -> Bool {
        guard parent.distanceKm <= CommunityOptions.nearKm else { return false }
        switch home.kind {
        case .world:   return true
        case .country: return home.country.isEmpty || isSame(parent.country, home.country)
        case .nearby, .area, .city:
            return isSame(parent.city, home.name) || isNearby(parent.place, home: home)
        }
    }

    /// Area names that count as "near" a home location.
    static func nearbyNames(around home: Place) -> Set<String> {
        if nearby.contains(where: { $0.name == home.name }) { return Set(nearby.map(\.name)) }
        if mumbaiAreas.contains(where: { $0.name == home.name }) { return Set(mumbaiAreas.map(\.name)) }
        return (areasByCity[home.name] ?? []).union([home.name])
    }

    private static func isNearby(_ area: String, home: Place) -> Bool {
        nearbyNames(around: home).contains { isSame($0, area) }
    }

    private static func isArea(_ area: String, of city: String) -> Bool {
        areasByCity[city]?.contains(area) ?? false
    }

    /// The same name, whether or not it uses capital letters.
    private static func isSame(_ first: String, _ second: String) -> Bool {
        first.localizedCaseInsensitiveCompare(second) == .orderedSame
    }
}
