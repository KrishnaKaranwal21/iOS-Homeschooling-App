import CoreLocation

/// Finds the family's approximate area. It asks for "while using the app" access and only needs a rough position.
/// The app needs a "Privacy - Location When In Use Usage Description" in its Info settings.
@MainActor @Observable
final class LocationService: NSObject {
    enum Status { case idle, locating, denied, failed }

    private(set) var lastLocation: CLLocation?
    private(set) var status: Status = .idle
    /// Called with the area that was found.
    var onPlace: ((Place) -> Void)?

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func request() {
        switch manager.authorizationStatus {
        case .notDetermined:
            status = .locating
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            status = .locating
            manager.requestLocation()
        default:
            showDenied()
        }
    }

    private func authorizationChanged() {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            if status == .locating { manager.requestLocation() }
        case .denied, .restricted:
            showDenied()
        default:
            break
        }
    }

    private func showDenied() {
        lastLocation = nil
        status = .denied
    }

    private func locationFound(_ location: CLLocation) async {
        lastLocation = location
        do {
            guard let mark = try await geocoder.reverseGeocodeLocation(location).first else { status = .failed; return }
            status = .idle
            onPlace?(Self.place(from: mark))
        } catch {
            status = .failed
        }
    }

    /// For example "Potheri" with the detail "Chennai, Tamil Nadu".
    private static func place(from mark: CLPlacemark) -> Place {
        let detail = [mark.locality, mark.administrativeArea].compactMap(\.self).filter { !$0.isEmpty }
        return Place(name: mark.subLocality ?? mark.locality ?? mark.administrativeArea ?? "Your area",
                     detail: detail.joined(separator: ", "), country: mark.country ?? "",
                     kind: mark.subLocality != nil ? .area : .city)
    }
}

// MARK: - CLLocationManagerDelegate

extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in authorizationChanged() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coordinate = locations.last?.coordinate else { return }
        Task { @MainActor in
            await locationFound(CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in status = .failed }
    }
}
