import SwiftUI

/// The Gather tab: gatherings and workshops to search, save and book.
struct GatherView: View {
    private static let pageSize = 3
    private static let topID = "gather.top"

    @Environment(AppState.self) private var state
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var filter = GatherFeedFilter()
    @State private var place = Place.nearYou
    @State private var showFilters = false
    @State private var showLocationPicker = false
    @State private var hosting = HostEventFlow()
    /// How many events are shown. More appear when the parent reaches the loading card at the end.
    @State private var shownCount = Self.pageSize
    /// Changes with every new list, so that the loading card starts waiting again.
    @State private var listID = UUID()

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    Color.clear.frame(height: 0).id(Self.topID)
                    header.padding(.bottom, 12)
                    searchRow.padding(.bottom, 20)
                    categoryChips
                    feed
                }
                .padding(.top, TabPageLayout.topInset)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .scrollTitleBar("Gather")
            .toolbarVisibility(.hidden, for: .navigationBar)
            // Gatherings, bookings and questions from the server. Pull down to check for new ones.
            .task { await state.syncGather() }
            .refreshable { await state.syncGather() }
            .navigationDestination(for: Event.self) { EventDetailView(event: $0) }
            .hostEventFlow($hosting)
            .sheet(isPresented: $showFilters) { filtersSheet }
            .sheet(isPresented: $showLocationPicker) {
                LocationPickerSheet(selection: place, home: state.homeLocation) { place = $0 }
            }
            .onChange(of: filter) { startNewList() }
            .onChange(of: place) { startNewList() }
            .onChange(of: state.child.id) { startNewList() }
            .onChange(of: state.child.interests) { startNewList() }
            // Another category starts at the top, not where the last one was scrolled to.
            .onChange(of: filter.category) { proxy.scrollTo(Self.topID, anchor: .top) }
        }
    }

    // MARK: - Title

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            TabPageHeader(title: "Gather") {
                savedEventsButton
                hostButton
            }
            // With large text the buttons don't fit next to each other.
            VStack(alignment: .leading, spacing: 8) {
                TabPageHeader(title: "Gather") { savedEventsButton }
                hostButton.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.horizontal, TabPageLayout.horizontalInset)
    }

    private var savedEventsButton: some View {
        let count = state.savedEvents.count
        return NavigationLink {
            SavedEventsView()
        } label: {
            Image(systemName: count == 0 ? "heart" : "heart.fill")
                .scaledFont(20)
                .foregroundStyle(Theme.accent)
                .frame(width: 44, height: 44)
                .gatherGlass(in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Liked events, \(count) saved")
        .accessibilityIdentifier("gather.likedEvents")
    }

    private var hostButton: some View {
        Button(action: startHosting) {
            Label("Host an event", systemImage: "plus")
                .scaledFont(14, weight: .semibold, maxScale: 1.3)
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 15)
                .frame(minHeight: 44)
                .background(Theme.lilac, in: Capsule())
                .fixedSize(horizontal: true, vertical: false)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("gather.hostEvent")
    }

    private func startHosting() {
        hosting.start(missing: state.missingProfileItems)
    }

    // MARK: - Search and filters

    private var searchRow: some View {
        HStack(spacing: 14) {
            searchField
            filterButton
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .scaledFont(20, maxScale: 1.35)
                .foregroundStyle(Theme.secondary)
            TextField("Search events or activities…", text: $filter.query)
                .scaledFont(16, maxScale: 1.35)
                .submitLabel(.search)
                .accessibilityIdentifier("gather.search")
            if !filter.query.isEmpty {
                Button { filter.query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.secondary)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 50)
        .background(Theme.field, in: Capsule())
    }

    private var filterButton: some View {
        // The search text and the category aren't counted: the parent sees them on the page.
        let activeFilters = [filter.freeOnly, filter.onlineOnly, place != .nearYou].filter { $0 }.count
        return Button { showFilters = true } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .scaledFont(23, maxScale: 1.35)
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 48)
                .overlay(alignment: .topTrailing) {
                    if activeFilters > 0 {
                        Text("\(activeFilters)")
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .frame(width: 17, height: 17)
                            .background(Theme.accentFill, in: Circle())
                    }
                }
        }
        .accessibilityLabel("Filters and your events")
        .accessibilityIdentifier("gather.filters")
    }

    private var filtersSheet: some View {
        GatherFiltersSheet(filter: $filter, place: $place) {
            showFilters = false
            showLocationPicker = true
        } onHost: {
            showFilters = false
            startHosting()
        }
    }

    private var categoryChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(GatherFeedCategory.ordered(interests: state.child.interests)) { category in
                    CategoryChip(title: category.rawValue, isSelected: filter.category == category) {
                        filter.category = category
                    }
                }
            }
            .padding(.horizontal, 20)
        }
        .scrollIndicators(.hidden)
        .padding(.vertical, 8)
    }

    // MARK: - The events

    /// Everything that fits the filters. What the child likes comes first.
    private var matchingEvents: [Event] {
        let events = state.events.filter {
            filter.includes($0) && PlaceCatalog.matches($0, selection: place, home: state.homeLocation)
        }
        return GatherFeedCategory.prioritize(events, interests: state.child.interests)
    }

    @ViewBuilder private var feed: some View {
        let events = matchingEvents
        if events.isEmpty {
            noEvents.padding(.top, 44)
        } else {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
                ForEach(events.prefix(shownCount)) { GatherFeedCard(event: $0) }
                if events.count > shownCount {
                    GatherLoadingCard()
                        .id("\(listID)-\(shownCount)")
                        .task { await showMore() }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
    }

    private var columns: [GridItem] {
        let column = GridItem(.flexible(), spacing: 18, alignment: .top)
        return sizeClass == .regular ? [column, column] : [column]
    }

    private var noEvents: some View {
        ContentUnavailableView {
            Label("A little quiet here", systemImage: "sparkles")
        } description: {
            Text("Try another location or category to find your next gathering.")
        } actions: {
            Button("Explore all upcoming events") {
                filter = GatherFeedFilter()
                place = .world
            }
            .buttonStyle(.bordered)
            .tint(Theme.accent)
        }
    }

    private func startNewList() {
        listID = UUID()
        shownCount = Self.pageSize
    }

    /// Shows the next few events after a moment. They are already on this device, so nothing is really loaded.
    private func showMore() async {
        // Waiting stops with an error when the loading card goes away, for example because of a new filter.
        do { try await Task.sleep(for: .milliseconds(750)) } catch { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
            shownCount = min(shownCount + Self.pageSize, matchingEvents.count)
        }
    }
}

#Preview("Gather") {
    GatherView()
        .environment(AppState())
}
