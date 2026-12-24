import SwiftUI

/// Child-setup step for choosing interests and subjects.
struct SubjectsStep: View {
    @Binding var child: Child
    /// True after the parent tapped Continue too early: every group then shows its problem.
    var showErrors = false
    @State private var showMore = false
    /// Groups the parent has tapped in. A group shows its problem only after that.
    @State private var touched: Set<String> = []
    @State private var alertMessage: String?

    private var curriculum: LevelCurriculum { Curriculum.data(for: child.level) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SetupHeader(title: "Follow their rabbit holes.")
            InterestsCard(interests: $child.interests, showMore: $showMore)
            ForEach(curriculum.groups) { group in
                SubjectGroupSection(group: group, curriculum: curriculum, selected: child.selectedSubjects,
                                    issue: issue(for: group)) { option in
                    toggle(option, in: group)
                }
            }
        }
        .onAppear(perform: keepOnlyThisLevelsSubjects)
        .messageAlert("Selection rule", message: $alertMessage)
    }

    private func issue(for group: SubjectGroup) -> String? {
        guard touched.contains(group.id) || showErrors else { return nil }
        return curriculum.groupIssue(group, selected: child.selectedSubjects)
    }

    // MARK: - Selecting

    private func toggle(_ option: SubjectOption, in group: SubjectGroup) {
        guard !group.locked else { return }
        touched.insert(group.id)
        let key = SubjectKey.make(group, option)
        var selected = child.selectedSubjects

        // Deselecting is always allowed. Problems show in red and when tapping Continue.
        if selected.contains(key) {
            selected.remove(key)
            child.selectedSubjects = selected
            alertMessage = fullLoadWarning(for: selected)
            return
        }

        if let reason = reasonNotToSelect(option, in: group) {
            alertMessage = reason
            return
        }
        selected.insert(key)
        child.selectedSubjects = selected
        if let usualMost = group.maxPick, curriculum.count(in: group, selected: selected) > usualMost {
            alertMessage = fullLoadWarning(for: selected)
        }
    }

    /// Why one more subject doesn't fit, or nil when it does.
    private func reasonNotToSelect(_ option: SubjectOption, in group: SubjectGroup) -> String? {
        let selected = child.selectedSubjects
        // A subject already chosen in another group doesn't add to the total.
        let isAlreadyCounted = curriculum.groups.contains { otherGroup in
            otherGroup.options.contains { $0.name == option.name && curriculum.isSelected(otherGroup, $0, in: selected) }
        }
        if !isAlreadyCounted, curriculum.uniqueTotal(selected: selected) >= curriculum.maxSubjects {
            return "You can select at most \(curriculum.maxSubjects) subjects in total."
        }

        guard let usualMost = group.maxPick else { return nil }
        let most = group.maxPickAtFullLoad ?? usualMost
        guard curriculum.count(in: group, selected: selected) >= most else { return nil }
        if usualMost == 1 {
            return "Only 1 \(group.unit) can be selected in \(group.title). Remove the current one first."
        }
        return "Only \(usualMost) \(Curriculum.plural(usualMost, group.unit)) can be selected in \(group.title)."
    }

    /// Warns when a 3rd language is selected but the total is below the full subject ceiling.
    private func fullLoadWarning(for selected: Set<String>) -> String? {
        let ceiling = curriculum.maxSubjects
        guard curriculum.uniqueTotal(selected: selected) < ceiling else { return nil }
        for group in curriculum.groups where group.maxPickAtFullLoad != nil {
            if let usualMost = group.maxPick, curriculum.count(in: group, selected: selected) > usualMost {
                return "A 3rd \(group.unit) counts only when you register all \(ceiling) subjects. Add more subjects to reach \(ceiling)."
            }
        }
        return nil
    }

    /// Drops subjects chosen for another level and adds this level's compulsory ones.
    private func keepOnlyThisLevelsSubjects() {
        var offered: Set<String> = []
        var compulsory: Set<String> = []
        for group in curriculum.groups {
            let keys = group.options.map { SubjectKey.make(group, $0) }
            offered.formUnion(keys)
            if group.locked { compulsory.formUnion(keys) }
        }
        child.selectedSubjects = child.selectedSubjects.intersection(offered).union(compulsory)
    }
}
