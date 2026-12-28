import SwiftUI
import MapKit

/// Where an event is: a small map with the address, or how to join when it is online.
struct EventLocationSection: View {
    let event: Event
    @Environment(AppState.self) private var state
    @State private var found: ResolvedEventPlace?
    @State private var isLoading = true

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            heading
            if event.mode == .online {
                onlineDetails
            } else {
                mapLink
                address
            }
        }
        .padding(.top, 8)
        .task(id: event.storageKey) {
            isLoading = true
            found = await state.eventLocations.resolve(event)
            isLoading = false
        }
        .accessibilityIdentifier("event.location")
    }

    private var heading: some View {
        HStack {
            Text("Location")
                .scaledFont(23, weight: .bold, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
            Spacer()
            Image(systemName: event.mode == .online ? "video" : "mappin.and.ellipse")
                .scaledFont(24, weight: .light)
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
        }
    }

    private var onlineDetails: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Online event", systemImage: "video.fill").font(.headline).foregroundStyle(Theme.ink)
            if event.isRegistered, let url = event.onlineURL {
                Link("Join online event", destination: url).foregroundStyle(Theme.accent)
            } else {
                Text("The organizer shares joining details with registered attendees.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
            }
        }
    }

    // MARK: - Map

    /// The map can't be moved. A tap opens the place in Apple Maps.
    private var mapLink: some View {
        Link(destination: mapsURL) {
            ZStack {
                if let found { map(of: found) } else { mapPlaceholder }
            }
            .frame(height: 220)
            .clipShape(.rect(cornerRadius: 24))
            .contentShape(.rect(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open \(event.locationLines.title) in Maps")
    }

    private func map(of place: ResolvedEventPlace) -> some View {
        // Without the exact venue, the map shows the whole area.
        let meters: CLLocationDistance = place.isVenue ? 1600 : 4500
        let region = MKCoordinateRegion(center: place.coordinate, latitudinalMeters: meters, longitudinalMeters: meters)
        return Map(initialPosition: .region(region)) {
            Annotation(place.isVenue ? event.locationLines.title : event.locality, coordinate: place.coordinate) {
                pin
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .including([.park, .school, .library])))
        .mapControlVisibility(.hidden)
        .allowsHitTesting(false)
    }

    /// A map pin with the number of families going above it.
    private var pin: some View {
        VStack(spacing: 0) {
            if event.registeredCount > 0 {
                Text("\(event.registeredCount)")
                    .font(.caption.bold())
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Theme.surface, in: Capsule())
            }
            Image(systemName: "mappin.circle.fill")
                .scaledFont(42)
                .foregroundStyle(Color(hex: 0xF2A070), .white)
        }
    }

    @ViewBuilder private var mapPlaceholder: some View {
        Theme.field
        VStack(spacing: 12) {
            if isLoading { ProgressView() }
            Image(systemName: "map")
                .scaledFont(34, weight: .light)
                .foregroundStyle(Theme.accent)
            Text(isLoading ? "Finding the event location…" : "Open location in Maps")
                .font(.subheadline)
                .foregroundStyle(Theme.secondary)
        }
    }

    private var mapsURL: URL {
        var components = URLComponents(string: "https://maps.apple.com")!
        let search = "\(event.locationOnOneLine), \(event.locality), \(event.country)"
        components.queryItems = [URLQueryItem(name: "q", value: search)]
        if let found, found.isVenue {
            let position = "\(found.coordinate.latitude),\(found.coordinate.longitude)"
            components.queryItems?.append(URLQueryItem(name: "ll", value: position))
        }
        return components.url!
    }

    // MARK: - Address

    private var address: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(event.locationLines.title)
                .scaledFont(17, weight: .semibold, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
            HStack(alignment: .top, spacing: 14) {
                RoundedRectangle(cornerRadius: 2).fill(Theme.ink).frame(width: 3)
                VStack(alignment: .leading, spacing: 7) {
                    Text(event.addressDetailText)
                    if let found, !found.isVenue {
                        Text("The map shows the event area. Use the venue address above for your visit.")
                    }
                }
                .scaledFont(15, maxScale: 1.35)
                .foregroundStyle(Theme.secondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
            }
            .fixedSize(horizontal: false, vertical: true)
            Link("Open in Maps", destination: mapsURL)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
        }
    }
}
