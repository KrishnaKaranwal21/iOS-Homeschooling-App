import SwiftUI

/// One child on the Children page. Tapping the top opens Home with this child, tapping a row changes that detail.
struct ChildProfileCard: View {
    let child: Child

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    /// The page of child setup that is open to change something.
    @State private var openPage: ChildSetupPage?
    @State private var showRename = false
    @State private var newName = ""
    @State private var showRemove = false
    @State private var showCannotRemove = false

    var body: some View {
        ProfileCard {
            header
            ProfileDivider()
            details
            ProfileDivider()
            interests
            ProfileDivider()
            exams
            removeButton
        }
        .fullScreenCover(item: $openPage) { EditChildFlow(child: child, page: $0) }
        .alert("Edit name", isPresented: $showRename) {
            TextField("Name", text: $newName)
                .textInputAutocapitalization(.words)
            Button("Cancel", role: .cancel) {}
            Button("Save", action: saveName)
        } message: {
            Text("A nickname is absolutely fine.")
        }
        .alert("Can't remove this child", isPresented: $showCannotRemove) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Add another child first. At least one child is needed.")
        }
        .alert("Remove \(child.displayName)?", isPresented: $showRemove) {
            Button("Remove", role: .destructive) { state.removeChild(child.id) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Their plan, subjects and progress will be deleted from this device. This can't be undone.")
        }
    }

    // MARK: - Opening Home

    private var header: some View {
        Button(action: openHome) {
            HStack(spacing: 14) {
                ProfileInitial(letter: child.displayName.firstLetter, size: 58, fontSize: 24)
                VStack(alignment: .leading, spacing: 3) {
                    Text(child.displayName)
                        .scaledFont(20, weight: .bold, maxScale: 1.2)
                        .foregroundStyle(Theme.ink)
                    Text(child.programmeText)
                        .scaledFont(14, maxScale: 1.3)
                        .foregroundStyle(Theme.gatherText)
                }
                Spacer(minLength: 8)
                if child.id == state.selectedChildID { ProfileBadge(text: "Viewing") }
                RowChevron()
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(child.displayName). Open Home")
    }

    private func openHome() {
        state.selectChild(child.id)
        dismiss()
    }

    // MARK: - Details

    private var details: some View {
        VStack(spacing: 4) {
            detailRow("person", "Name", child.displayName) {
                newName = child.name
                showRename = true
            }
            levelRow
            ChildDOBRow(child: child, onLevelChanged: openSubjectsSoon)
            detailRow("books.vertical", "Subjects", subjectsText) { openPage = .subjects }
            detailRow("clock", "Learning rhythm", rhythmText) { openPage = .rhythm }
        }
    }

    private func detailRow(_ symbol: String, _ title: String, _ value: String,
                           action: @escaping () -> Void) -> some View {
        ProfileButtonRow(symbol: symbol, title: title, value: value, action: action)
            .accessibilityLabel("\(title), \(value). Edit")
    }

    /// The same menu as in child setup, laid over the row. A new level clears the subjects, so they open next.
    private var levelRow: some View {
        ProfileInfoRow(symbol: "graduationcap", title: "NIOS level",
                       value: child.level.isEmpty ? "Not set" : Curriculum.displayName(for: child.level))
            .overlay {
                Menu {
                    LevelMenuButtons { level in
                        if state.changeLevel(of: child.id, to: level) != nil { openSubjectsSoon() }
                    }
                } label: {
                    Color.clear.contentShape(Rectangle())
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityHint("Opens a list of levels")
    }

    /// "English, Mathematics +3"
    private var subjectsText: String {
        let names = child.subjectNames
        guard !names.isEmpty else { return "None chosen yet" }
        let firstTwo = names.prefix(2).joined(separator: ", ")
        return names.count > 2 ? "\(firstTwo) +\(names.count - 2)" : firstTwo
    }

    private var rhythmText: String {
        child.learningDays.isEmpty ? "No days chosen" : "\(child.learningDays.count) days · \(child.hoursPerDay)h"
    }

    /// Opens the subjects once the menu or the calendar has closed.
    private func openSubjectsSoon() {
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            openPage = .subjects
        }
    }

    private func saveName() {
        guard !newName.isBlank else { return }
        var changed = child
        changed.name = newName.trimmed
        state.updateChild(changed)
    }

    // MARK: - Interests, exams and removing

    private var interests: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Interests")
            Text("Shown to other parents so they can find you.")
                .scaledFont(13, maxScale: 1.3)
                .foregroundStyle(Theme.gatherText)
            FlowLayout(spacing: 8) {
                ForEach(CommunityOptions.interests, id: \.self) { name in
                    SelectableChip(title: name, isOn: child.interests.contains(name)) { toggleInterest(name) }
                }
            }
        }
    }

    private func toggleInterest(_ name: String) {
        var changed = child
        if changed.interests.contains(name) { changed.interests.remove(name) } else { changed.interests.insert(name) }
        state.updateChild(changed)
    }

    private var exams: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("NIOS exams")
            ExamRows(child: child)
        }
    }

    private var removeButton: some View {
        Button {
            if state.children.count > 1 { showRemove = true } else { showCannotRemove = true }
        } label: {
            Label("Remove child", systemImage: "trash")
                .scaledFont(16, weight: .semibold, maxScale: 1.25)
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .scaledFont(16, weight: .semibold, maxScale: 1.25)
            .foregroundStyle(Theme.ink)
    }
}
