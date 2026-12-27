import SwiftUI

// MARK: - CommunityFilter

/// The ways to narrow down the parents in Community.
enum CommunityFilter: String, CaseIterable {
    case nearby = "Nearby"
    case similarAges = "Similar ages"
    case sharedInterests = "Shared interests"
}

// MARK: - CommunityView

/// The Community tab: find families nearby and ask them to connect.
struct CommunityView: View {
    @Environment(AppState.self) private var state
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var searchText = ""
    @State private var filter = CommunityFilter.nearby
    @State private var place = Place.nearYou
    @State private var showLocationPicker = false

    private var isWide: Bool { sizeClass == .regular }

    private var childAges: [Int] { state.children.compactMap(\.age) }

    /// The parents in the chosen area who match the search and the filter, nearest first. Connected parents are left out.
    private var visibleParents: [Parent] {
        let text = searchText.trimmed
        let ages = childAges
        let interests = state.familyInterests
        return state.communityParents
            .filter { parent in
                guard state.connection(with: parent) != .connected,
                      PlaceCatalog.matchesCommunity(parent, selection: place, home: state.homeLocation),
                      text.isEmpty || parent.searchText.localizedCaseInsensitiveContains(text) else { return false }
                switch filter {
                case .nearby: return true
                case .similarAges: return parent.children.contains { child in ages.contains { abs($0 - child.age) <= 2 } }
                case .sharedInterests: return !interests.isDisjoint(with: parent.interests)
                }
            }
            .sorted { $0.distanceKm < $1.distanceKm }
    }

    /// The parent who shares the most interests with the family, to mark on their card.
    private func bestMatch(in parents: [Parent]) -> Parent.ID? {
        let interests = state.familyInterests
        let matches = parents.map { parent in (id: parent.id, count: parent.interests.count(where: interests.contains)) }
        guard let best = matches.max(by: { $0.count < $1.count }), best.count > 0 else { return nil }
        return best.id
    }

    var body: some View {
        let parents = visibleParents
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Group {
                    header
                    if isWide {
                        HStack(spacing: 14) {
                            locationButton
                            searchField
                        }
                    } else {
                        locationButton
                        searchField
                    }
                }
                .padding(.horizontal, TabPageLayout.horizontalInset)
                filterChips
                Group {
                    if !state.preferences.showProfile { hiddenProfileNote }
                    Text(listTitle)
                        .sectionTitle()
                        .padding(.top, 4)
                    if !parents.isEmpty { cards(for: parents) }
                }
                .padding(.horizontal, TabPageLayout.horizontalInset)
                if parents.isEmpty { nobodyFound }
            }
            .padding(.top, TabPageLayout.topInset)
            .padding(.bottom, 24)
        }
        .scrollTitleBar("Community")
        .scrollDismissesKeyboard(.interactively)
        // Real parents and requests come from the server. Pulling down checks again.
        .task { await state.syncCommunity() }
        .refreshable { await state.syncCommunity() }
        .background(Theme.background)
        .navigationTitle("Community")
        .toolbarVisibility(.hidden, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Parent.self) { ConnectView(parent: $0) }
        .sheet(isPresented: $showLocationPicker) {
            LocationPickerSheet(selection: place, home: state.homeLocation) { place = $0 }
        }
    }

    // MARK: - Top of the page

    private var header: some View {
        TabPageHeader(title: "Community") {
            HStack(spacing: 10) {
                NavigationLink { MyConnectionsView() } label: {
                    headerIcon("person.fill.checkmark").accessibilityLabel("My connections")
                }
                NavigationLink { NotificationsView() } label: { bell }
            }
            .buttonStyle(.plain)
        }
    }

    /// The bell, with the number of new notifications.
    private var bell: some View {
        let newCount = state.unreadNotificationCount
        return headerIcon("bell")
            .overlay(alignment: .topTrailing) {
                if newCount > 0 {
                    Text("\(newCount)")
                        .scaledFont(11, weight: .bold, maxScale: 1.2)
                        .foregroundStyle(.white)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(Circle().fill(Theme.buttonFill))
                }
            }
            .accessibilityLabel(newCount > 0 ? "Notifications, \(newCount) new" : "Notifications")
    }

    private func headerIcon(_ symbol: String) -> some View {
        RoundIcon(symbol: symbol).scaledFont(18, weight: .semibold, maxScale: 1.3)
    }

    private var locationButton: some View {
        Button { showLocationPicker = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "mappin.and.ellipse")
                    .foregroundStyle(Theme.gatherAccent)
                Text(place.name)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                Image(systemName: "chevron.down").accessibilityHidden(true)
                    .font(.footnote.weight(.bold))
            }
            .scaledFont(15, maxScale: 1.3)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 38)
            .gatherGlass(in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(place.kind == .nearby ? "Near you, based on \(state.homeLocation.name). Change area"
                                                  : "\(place.name). Change area")
    }

    private var searchField: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.gatherText)
            TextField("Search parents or interests", text: $searchText)
                .scaledFont(16, maxScale: 1.3)
                .submitLabel(.search)
                .accessibilityLabel("Search parents or interests")
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 28, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear parent search")
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 50)
        .background(Theme.field, in: Capsule())
        .frame(maxWidth: .infinity)
    }

    private var filterChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(CommunityFilter.allCases, id: \.self) { chip(for: $0) }
            }
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, TabPageLayout.horizontalInset, for: .scrollContent)
        .animation(.snappy, value: filter)
    }

    private func chip(for item: CommunityFilter) -> some View {
        let isSelected = item == filter
        return Button { filter = item } label: {
            Text(item.rawValue)
                .scaledFont(15, weight: isSelected ? .semibold : .regular, maxScale: 1.3)
                .foregroundStyle(isSelected ? Theme.ink : Theme.gatherText)
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(Capsule().fill(isSelected ? Theme.lavender : Theme.field))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - The parents

    private var hiddenProfileNote: some View {
        Label("Your profile is hidden. You can still browse and message your connections.", systemImage: "eye.slash")
            .caption()
            .accessibilityIdentifier("community.profileHidden")
    }

    private var listTitle: String {
        switch place.kind {
        case .nearby: "Parents near you"
        case .world: "Parents everywhere"
        case .area, .city, .country: "Parents in \(place.name)"
        }
    }

    /// One column on iPhone, two on iPad.
    @ViewBuilder
    private func cards(for parents: [Parent]) -> some View {
        let bestMatchID = bestMatch(in: parents)
        let cards = ForEach(parents) { ParentCard(parent: $0, isBestMatch: $0.id == bestMatchID) }
        if isWide {
            let column = GridItem(.flexible(), spacing: 18, alignment: .top)
            LazyVGrid(columns: [column, column], spacing: 18) { cards }
        } else {
            VStack(spacing: 16) { cards }
        }
    }

    private var nobodyFound: some View {
        VStack(spacing: 8) {
            Image(systemName: "person.3")
                .font(.title2)
                .foregroundStyle(Theme.gatherText)
            Text(nobodyFoundText)
                .rowDetail()
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }

    private var nobodyFoundText: String {
        switch filter {
        case .nearby:
            switch place.kind {
            case .nearby: "No parents found near you yet."
            case .world: "No parents found in this area yet."
            case .area, .city, .country: "No parents found in \(place.name) yet."
            }
        case .similarAges:
            childAges.isEmpty
                ? "Add your child’s date of birth in their profile to find families with similar ages."
                : "No families with children of a similar age nearby yet."
        case .sharedInterests:
            state.familyInterests.isEmpty
                ? "Pick your child’s interests in their profile to find families who share them."
                : "No families with shared interests nearby yet."
        }
    }
}

#Preview("Community") {
    CommunityView()
        .environment(AppState())
}
