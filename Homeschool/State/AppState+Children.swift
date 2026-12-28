import Foundation

/// The family's children: finding, choosing, adding, editing and removing them.
extension AppState {
    func findChild(_ id: Child.ID) -> Child? {
        children.first { $0.id == id }
    }

    /// Shows this child on every tab.
    func selectChild(_ id: Child.ID) {
        guard findChild(id) != nil else { return }
        selectedChildID = id
    }

    /// Adds a child and switches to them.
    func addChild(_ newChild: Child) {
        children.append(newChild)
        selectedChildID = newChild.id
    }

    /// Removes a child and everything saved for them. The last remaining child can't be removed.
    func removeChild(_ id: Child.ID) {
        guard children.count > 1, findChild(id) != nil else { return }
        removeWeeks(of: [id])
        learningEvents.removeAll(for: id)
        pilot.remove(id)
        children.removeAll { $0.id == id }
        if selectedChildID == id, let first = children.first { selectedChildID = first.id }
    }

    /// Switches a child's NIOS level. Subjects depend on the level, so they are cleared and chosen again.
    @discardableResult
    func changeLevel(of id: Child.ID, to level: String) -> Child? {
        guard var changed = findChild(id), changed.level != level else { return nil }
        changed.level = level
        changed.levelChosenManually = true
        changed.selectedSubjects = []
        updateChild(changed)
        return changed
    }

    /// Saves an edited child. Their week follows when the learning days, hours or subjects changed.
    func updateChild(_ updated: Child) {
        guard let index = children.firstIndex(where: { $0.id == updated.id }) else { return }
        let previous = children[index]
        children[index] = updated
        if previous.learningDays != updated.learningDays
            || previous.hoursPerDay != updated.hoursPerDay
            || previous.selectedSubjects != updated.selectedSubjects {
            syncWeek(with: updated)
        }
    }

    /// Brings the saved week in line with the child's learning days, hours and subjects.
    /// Without a saved week there is nothing to do, because screens then build the week from the profile.
    private func syncWeek(with child: Child) {
        guard currentWeek(for: child.id) != nil else { return }
        // Moves on to this calendar week first, if the saved one is older.
        prepareHomeWeek(for: child.id)
        guard let saved = currentWeek(for: child.id) else { return }
        let updated = saved.reconciled(with: child, completedTopicIDs: completedTopicIDs(for: child.id),
                                       engine: planEngine(for: child))
        if updated != saved { saveWeek(updated, for: child.id, cause: .planner) }
    }

    func saveChildren() {
        storedChildren = Self.encode(children)
        syncExamReminders()
    }

    /// Schedules the "exam form closes soon" reminders again.
    private func syncExamReminders() {
        // Reminders start once the family has reached the main app.
        guard stage == .main else { return }
        let snapshot = children
        Task { await ExamReminders.sync(children: snapshot) }
    }
}
