import SwiftUI

/// Chooses a place: nearby areas first, then India, then the rest of the world, or a search for any other place.
struct LocationPickerSheet: View {
    /// Also offers "Near you" and "All over the world". A host has to choose a real place instead.
    var allowsWorld = true
    let selection: Place?
    /// The family's home area, shown under "Near you".
    var home = Place.potheri
    let onSelect: (Place) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var suggester = PlaceSuggester()

    var body: some View {
        NavigationStack {
            List {
                if query.isBlank { allPlaces } else { searchResults }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle(allowsWorld ? "Choose a location" : "Where is it?")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Search any city, area or country")
            .onChange(of: query) { _, newValue in suggester.update(newValue) }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .presentationDetents([.large])
    }

    @ViewBuilder private var allPlaces: some View {
        if allowsWorld {
            Section {
                row(.nearYou)
                row(.world)
            }
        }
        section("Nearby areas", PlaceCatalog.nearby)
        section("India", PlaceCatalog.india)
        section("All over the world", PlaceCatalog.worldCountries + PlaceCatalog.worldCities)
    }

    @ViewBuilder private var searchResults: some View {
        let search = query.trimmed
        let matches = PlaceCatalog.all.filter {
            $0.name.localizedCaseInsensitiveContains(search) || $0.country.localizedCaseInsensitiveContains(search)
        }
        // Places from Apple Maps that aren't in the app's own list.
        let names = Set(matches.map { $0.name.lowercased() })
        let others = suggester.suggestions.filter { !names.contains($0.name.lowercased()) }

        if !matches.isEmpty { section("Matches", matches) }
        if !others.isEmpty { section("More places", others) }
        if matches.isEmpty && others.isEmpty {
            Section {
                row(Place(name: search, detail: "Use exactly what you typed", country: "", kind: .city))
            }
        }
    }

    private func section(_ title: String, _ places: [Place]) -> some View {
        Section(title) {
            ForEach(places) { row($0) }
        }
    }

    private func row(_ place: Place) -> some View {
        Button {
            onSelect(place)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol(for: place.kind))
                    .foregroundStyle(Theme.gatherAccent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name)
                        .scaledFont(16, weight: .medium, maxScale: 1.3)
                        .foregroundStyle(Theme.ink)
                    Text(place.kind == .nearby ? "Around \(home.name)" : place.detail)
                        .scaledFont(13, maxScale: 1.3)
                        .foregroundStyle(Theme.gatherText)
                }
                Spacer(minLength: 0)
                if selection?.id == place.id {
                    Image(systemName: "checkmark").foregroundStyle(Theme.gatherAccent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func symbol(for kind: Place.Kind) -> String {
        switch kind {
        case .nearby: "location.fill"
        case .world: "globe"
        case .country: "flag"
        case .city: "building.2"
        case .area: "mappin.and.ellipse"
        }
    }
}
