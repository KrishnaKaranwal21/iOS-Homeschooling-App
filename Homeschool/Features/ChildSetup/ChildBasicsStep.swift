import SwiftUI

/// Child-setup page for the name, date of birth and NIOS level.
struct ChildBasicsStep: View {
    @Binding var child: Child
    @State private var showCalendar = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SetupHeader(title: "Who are we planning for?", subtitle: "Start with one child. We'll keep this simple.")
            nameCard
            detailsCard
            if let birthDate = child.birthDate { ageNotes(for: birthDate) }
        }
        .animation(.snappy, value: child.level)
        .animation(.snappy, value: child.birthDate)
    }

    private var nameCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("FIRST NAME OR NICKNAME")
                .font(.caption2).tracking(0.8).foregroundStyle(Theme.systemGray)
            TextField("Enter name", text: $child.name)
                .scaledFont(32, weight: .heavy, maxScale: 1.15)
                .tracking(-1)
                .textInputAutocapitalization(.words)
            Text("A nickname is absolutely fine.")
                .font(.footnote)
                .foregroundStyle(Theme.systemGray)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.lavender, in: .rect(cornerRadius: Theme.insetRadius))
    }

    // MARK: - Curriculum, date of birth and level

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Curriculum")
                Spacer()
                Text("NIOS").foregroundStyle(Theme.systemGray)
            }
            line
            HStack {
                Text("Date of birth")
                Spacer()
                birthDateButton
            }
            line
            HStack {
                Text("Starting level")
                Spacer()
                levelMenu
            }
        }
        .padding(16)
        .insetCard()
    }

    private var line: some View { Rectangle().fill(Theme.cardBorder).frame(height: 1) }

    private var birthDateButton: some View {
        Button { showCalendar = true } label: {
            pickerLabel(child.birthDate?.formatted(date: .abbreviated, time: .omitted))
                .frame(minWidth: 130, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .birthDateCalendar(isPresented: $showCalendar, date: child.birthDate) { date in
            child.birthDate = date
            if !child.levelChosenManually { child.level = AgeRules.suggestedLevel(for: date) }
        }
    }

    private var levelMenu: some View {
        Menu {
            LevelMenuButtons { level in
                child.level = level
                child.levelChosenManually = true
            }
        } label: {
            pickerLabel(child.level.isEmpty ? nil : Curriculum.displayName(for: child.level))
        }
    }

    /// The chosen value, or a grey "Select".
    private func pickerLabel(_ value: String?) -> some View {
        HStack(spacing: 4) {
            Text(value ?? "Select")
            Image(systemName: "chevron.up.chevron.down").accessibilityHidden(true).font(.footnote)
        }
        .foregroundStyle(value == nil ? Theme.systemGray : Theme.obsidian)
    }

    // MARK: - Notes about the age

    /// These only inform. The parent can continue with any level.
    private func ageNotes(for birthDate: Date) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            note(AgeRules.typicalNote(for: birthDate), symbol: "graduationcap")
                .font(.footnote)
                .foregroundStyle(Theme.systemGray)
            if !child.level.isEmpty,
               let warning = AgeRules.minimumAgeWarning(level: child.level, birthDate: birthDate, name: child.name) {
                note(warning, symbol: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.red)
            }
        }
        .padding(.horizontal, 4)
        .transition(.opacity)
    }

    private func note(_ text: String, symbol: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol)
            Text(text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
