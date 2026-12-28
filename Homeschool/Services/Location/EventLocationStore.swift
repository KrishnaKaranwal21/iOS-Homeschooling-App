import SwiftUI
import MapKit

/// Where a gathering is: the venue itself, or only the middle of its area when the venue can't be found.
struct ResolvedEventPlace {
    let coordinate: CLLocationCoordinate2D
    let isVenue: Bool
}

/// Finds gatherings on the map. The feed and the detail page share the results, so they always agree.
@MainActor @Observable
final class EventLocationStore {
    private var places: [String: ResolvedEventPlace] = [:]
    /// Searches that are running, so two views never search for the same place at once.
    private var searches: [String: Task<ResolvedEventPlace?, Never>] = [:]

    func resolve(_ event: Event) async -> ResolvedEventPlace? {
        guard event.mode == .inPerson else { return nil }
        if let known = place(for: event) { return known }
        let key = key(for: event)
        if let running = searches[key] { return await running.value }
        let search = Task { await Self.findPlace(of: event) }
        searches[key] = search
        let found = await search.value
        searches[key] = nil
        if let found { places[key] = found }
        return found
    }

    /// "2.4 km" from the family to the venue. Nil until the venue is known.
    func distanceText(for event: Event, from origin: CLLocation?) -> String? {
        guard event.mode == .inPerson, let origin, let place = place(for: event), place.isVenue else { return nil }
        let kilometers = origin.distance(from: CLLocation(place.coordinate)) / 1000
        return kilometers < 0.1 ? "< 0.1 km" : "\(kilometers.formatted(.number.precision(.fractionLength(1)))) km"
    }

    private func place(for event: Event) -> ResolvedEventPlace? {
        guard let venue = event.venueCoordinate else { return places[key(for: event)] }
        return ResolvedEventPlace(coordinate: CLLocationCoordinate2D(latitude: venue.latitude, longitude: venue.longitude),
                                  isVenue: true)
    }

    private func key(for event: Event) -> String {
        "\(event.storageKey)|\(event.location)|\(event.locality)|\(event.country)"
    }

    // MARK: - Searching in Apple Maps

    /// Finds the area first, then the venue near it.
    private static func findPlace(of event: Event) async -> ResolvedEventPlace? {
        let areaName = "\(event.locality), \(event.country)"
        guard let area = await search(areaName, types: .address) else { return nil }
        let center = coordinate(of: area)

        let address = event.location.replacingOccurrences(of: "\n", with: ", ")
        let nearby = MKCoordinateRegion(center: center, latitudinalMeters: 20_000, longitudinalMeters: 20_000)
        if let venue = await search("\(address), \(areaName)", types: [.address, .pointOfInterest], in: nearby),
           hasName(of: event, venue),
           CLLocation(coordinate(of: venue)).distance(from: CLLocation(center)) <= 15_000 {
            return ResolvedEventPlace(coordinate: coordinate(of: venue), isVenue: true)
        }
        return ResolvedEventPlace(coordinate: center, isVenue: false)
    }

    private static func search(_ query: String, types: MKLocalSearch.ResultType,
                               in region: MKCoordinateRegion? = nil) async -> MKMapItem? {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = types
        if let region { request.region = region }
        return try? await MKLocalSearch(request: request).start().mapItems.first
    }

    /// Whether the place found has the venue's name in its own. Very short names match too easily, so they never count.
    private static func hasName(of event: Event, _ found: MKMapItem) -> Bool {
        let venueName = lettersAndDigits(event.locationLines.title)
        return venueName.count > 5 && lettersAndDigits(found.name ?? "").contains(venueName)
    }

    private static func lettersAndDigits(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .components(separatedBy: CharacterSet.alphanumerics.inverted).joined()
    }

    private static func coordinate(of item: MKMapItem) -> CLLocationCoordinate2D {
        if #available(iOS 26, *) {
            item.location.coordinate
        } else {
            item.placemark.coordinate
        }
    }
}

private extension CLLocation {
    convenience init(_ coordinate: CLLocationCoordinate2D) {
        self.init(latitude: coordinate.latitude, longitude: coordinate.longitude)
    }
}
