import SwiftUI

/// A child's date of birth. Tapping the row opens the calendar straight away, as in child setup.
struct ChildDOBRow: View {
    let child: Child
    /// Called when the new date moved the child to another level, so the subjects need choosing again.
    let onLevelChanged: () -> Void

    @Environment(AppState.self) private var state
    @State private var showCalendar = false

    private var text: String { child.birthDate?.formatted(date: .long, time: .omitted) ?? "Not set" }

    var body: some View {
        ProfileButtonRow(symbol: "calendar", title: "Date of birth", value: text) { showCalendar = true }
            .accessibilityLabel("Date of birth, \(text). Edit")
            .birthDateCalendar(isPresented: $showCalendar, date: child.birthDate, onPick: save)
    }

    /// Saves the date. While the level still follows the age, a new level also clears the subjects.
    private func save(_ date: Date) {
        var changed = child
        changed.birthDate = date
        let level = child.levelChosenManually ? child.level : AgeRules.suggestedLevel(for: date)
        if level != child.level {
            changed.level = level
            changed.selectedSubjects = []
        }
        state.updateChild(changed)
        if level != child.level { onLevelChanged() }
    }
}
