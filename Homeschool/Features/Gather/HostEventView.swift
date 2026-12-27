import SwiftUI
import PhotosUI

/// The form for hosting an event.
struct HostEventView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var draft = HostEventDraft()
    @State private var pickedCover: PhotosPickerItem?
    @State private var showLocationPicker = false

    /// Events are hosted in the name of the family, such as "Maya’s family".
    private var familyName: String {
        state.child.name.isBlank ? "Your family" : "\(state.child.name.trimmed)’s family"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Host an event").pageTitle()
                hostCard
                aboutSection
                whenAndWhereSection
                everyoneSection
                HostFAQEditor(faqs: $draft.faqs)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollNavigationTitle("Host an event")
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button("Create event", action: create)
                .buttonStyle(.primaryHomeschool(isDimmed: !draft.isComplete))
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .background(.bar)
        }
        .sheet(isPresented: $showLocationPicker) {
            LocationPickerSheet(allowsWorld: false, selection: draft.place) { draft.place = $0 }
        }
        .onChange(of: pickedCover) { _, item in
            Task {
                let data = try? await item?.loadTransferable(type: Data.self)
                draft.cover = data.flatMap { PickedImage(data: $0) }
            }
        }
    }

    private func create() {
        guard draft.isComplete else { return }
        state.add(draft.event(host: familyName))
        dismiss()
    }

    private var hostCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "person")
                .scaledFont(18, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Theme.pink))
            VStack(alignment: .leading, spacing: 1) {
                Text("Hosting as")
                    .scaledFont(12, maxScale: 1.3)
                    .foregroundStyle(Theme.gatherText)
                Text(familyName)
                    .scaledFont(16, weight: .semibold, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
            }
            Spacer(minLength: 8)
            Text("Parent host")
                .scaledFont(12, maxScale: 1.3)
                .foregroundStyle(Theme.gatherText)
        }
        .padding(14)
        .background(Theme.pinkLight, in: .rect(cornerRadius: 20))
    }

    // MARK: - Make it yours

    private var aboutSection: some View {
        section("Make it yours") {
            labelled("Event title") {
                TextField("Nature explorers", text: $draft.title).formField()
            }
            labelled("Type") {
                GatherSegmented(options: Event.Kind.allCases, selection: $draft.kind) { $0.rawValue }
            }
            labelled("Category") { categoryChips }
            labelled("A little about your event") {
                TextField("Tell families what to expect", text: $draft.about, axis: .vertical)
                    .lineLimit(4...8)
                    .formField(minHeight: 112)
            }
            coverPicker
        }
    }

    private var categoryChips: some View {
        FlowLayout(spacing: 10) {
            ForEach(Event.categories, id: \.self) { name in
                CategoryChip(title: name, symbol: Event.symbol(for: name), isSelected: draft.category == name,
                             maxScale: 1.3) {
                    draft.category = name
                }
            }
        }
        .animation(.snappy, value: draft.category)
    }

    private var coverPicker: some View {
        PhotosPicker(selection: $pickedCover, matching: .images) {
            HStack(spacing: 12) {
                if let cover = draft.cover {
                    cover.image
                        .resizable()
                        .scaledToFill()
                        .frame(width: 44, height: 44)
                        .clipShape(.rect(cornerRadius: 10))
                    Text("Change cover photo")
                } else {
                    Image(systemName: "photo.badge.plus").foregroundStyle(Theme.gatherText)
                    Text("Add a cover photo")
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.ink)
            .formField(minHeight: 56)
        }
        .buttonStyle(.plain)
    }

    // MARK: - When and where

    private var whenAndWhereSection: some View {
        section("When & where") {
            labelled("Date") { GatherDateField(date: $draft.day) }
            HStack(alignment: .top, spacing: 12) {
                labelled("Starts") { GatherTimeField(date: $draft.starts) }
                labelled("Ends") { GatherTimeField(date: $draft.ends) }
            }
            labelled("How we’ll meet") {
                GatherSegmented(options: Event.Mode.allCases, selection: $draft.mode) { $0.rawValue }
            }
            if draft.mode == .inPerson {
                labelled("Area") {
                    Button { showLocationPicker = true } label: {
                        choiceField(draft.place?.name ?? "Search a city or area", symbol: "mappin.and.ellipse",
                                    color: draft.place == nil ? Theme.gatherText : Theme.ink, arrow: "chevron.down")
                    }
                    .buttonStyle(.plain)
                }
            }
            labelled(draft.mode == .online ? "Meeting link" : "Venue") {
                TextField(draft.mode == .online ? "Link will be shared" : "Venue name and street address",
                          text: $draft.location, axis: .vertical)
                    .lineLimit(2...4)
                    .formField(minHeight: 64)
            }
        }
    }

    // MARK: - A place for everyone

    private var everyoneSection: some View {
        section("A place for everyone") {
            labelled("Age group") {
                VStack(alignment: .leading, spacing: 10) {
                    Menu {
                        Picker("Age group", selection: $draft.ageGroup) {
                            ForEach(HostEventDraft.ageGroups, id: \.self) { Text($0) }
                        }
                    } label: {
                        choiceField(draft.ageGroup)
                    }
                    if draft.usesCustomAges { customAges }
                }
                .animation(.snappy, value: draft.usesCustomAges)
            }

            labelled("Parents & guardians") {
                VStack(alignment: .leading, spacing: 8) {
                    Menu {
                        Picker("Parents & guardians", selection: $draft.parentPresence) {
                            ForEach(Event.ParentPresence.allCases) { Text($0.rawValue).tag($0) }
                        }
                    } label: {
                        choiceField(draft.parentPresence.rawValue, symbol: draft.parentPresence.symbol)
                    }
                    note(draft.parentPresence.detail)
                }
            }

            labelled("Pricing") {
                GatherSegmented(options: [false, true], selection: $draft.isPaid) { $0 ? "Paid" : "Free" }
            }
            if draft.isPaid {
                labelled("Price per child (₹)") {
                    TextField("200", text: $draft.price).keyboardType(.numberPad).formField()
                }
                .transition(.opacity)
            }
        }
        .animation(.snappy, value: draft.isPaid)
    }

    @ViewBuilder private var customAges: some View {
        HStack(spacing: 12) {
            TextField("From", text: $draft.minAge).keyboardType(.numberPad).formField()
            Text("to").foregroundStyle(Theme.gatherText)
            TextField("To (optional)", text: $draft.maxAge).keyboardType(.numberPad).formField()
        }
        if draft.areCustomAgesValid {
            note("Shown as “\(draft.ages)”. Leave “To” empty for an open range.")
        } else {
            note("Enter a starting age. “To” must be the same or higher.", color: .red)
        }
    }

    // MARK: - Building blocks

    private func section<Content: View>(_ heading: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(heading).formHeading()
            content()
        }
    }

    private func labelled<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .scaledFont(15, weight: .semibold, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A field that opens a menu or a sheet instead of the keyboard.
    private func choiceField(_ text: String, symbol: String? = nil, color: Color = Theme.ink,
                             arrow: String = "chevron.up.chevron.down") -> some View {
        HStack(spacing: 10) {
            if let symbol {
                Image(systemName: symbol).foregroundStyle(Theme.gatherAccent)
            }
            Text(text)
                .foregroundStyle(color)
                .multilineTextAlignment(.leading)
            Spacer()
            Image(systemName: arrow).accessibilityHidden(true)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.gatherText)
        }
        .formField()
        .contentShape(Rectangle())
    }

    private func note(_ text: String, color: Color = Theme.gatherText) -> some View {
        Text(text)
            .scaledFont(13, maxScale: 1.3)
            .foregroundStyle(color)
    }
}
