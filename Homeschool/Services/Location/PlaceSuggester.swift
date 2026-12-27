import SwiftUI
import MapKit

/// Suggests places while the parent types. Typing "mumbai" or "paris" finds real places beyond the built-in list.
@Observable
final class PlaceSuggester: NSObject, MKLocalSearchCompleterDelegate {
    private(set) var suggestions: [Place] = []
    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = .address
    }

    func update(_ text: String) {
        if text.trimmed.count < 2 {
            suggestions = []
            completer.queryFragment = ""
        } else {
            completer.queryFragment = text.trimmed
        }
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        suggestions = completer.results.prefix(8).map { result in
            let country = result.subtitle.split(separator: ",").last?.trimmed ?? ""
            return Place(name: result.title, detail: result.subtitle.isEmpty ? "Place" : result.subtitle,
                         country: country, kind: .city)
        }
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        suggestions = []
    }
}
