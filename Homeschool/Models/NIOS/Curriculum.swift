import Foundation

// MARK: - SubjectOption

/// One subject a family can choose, like "Hindi" with its NIOS code "201".
struct SubjectOption: Identifiable, Hashable {
    let name: String
    var code: String? = nil
    var id: String { name }
}

// MARK: - SubjectGroup

/// A list of subjects with a rule for how many to pick, like 1 or 2 languages.
struct SubjectGroup: Identifiable {
    let id: String
    let title: String
    /// What one choice is called in messages: "language", "skill" or "subject".
    var unit = "subject"
    let options: [SubjectOption]
    var minPick = 0
    /// Nil when the group has no limit of its own.
    var maxPick: Int? = nil
    /// Higher limit that is only valid when the learner registers the full subject ceiling.
    var maxPickAtFullLoad: Int? = nil
    /// Minimum depends on how many subjects the other groups already provide.
    var fillsTotal = false
    /// Compulsory subjects, which are always selected.
    var locked = false
}

// MARK: - SubjectKey

/// How a chosen subject is saved on the child: "groupId|Subject name".
enum SubjectKey {
    static func make(_ group: SubjectGroup, _ option: SubjectOption) -> String {
        group.id + "|" + option.name
    }
}

// MARK: - LevelCurriculum

/// The subjects one NIOS level offers, and the rules for choosing them.
/// `selected` is always the set of keys saved on the child (see `SubjectKey`).
struct LevelCurriculum {
    let minSubjects: Int
    let maxSubjects: Int
    let groups: [SubjectGroup]
}

// MARK: - Counting

extension LevelCurriculum {
    func isSelected(_ group: SubjectGroup, _ option: SubjectOption, in selected: Set<String>) -> Bool {
        group.locked || selected.contains(SubjectKey.make(group, option))
    }

    func count(in group: SubjectGroup, selected: Set<String>) -> Int {
        group.options.filter { isSelected(group, $0, in: selected) }.count
    }

    /// The same subject listed in two groups only counts once.
    func uniqueTotal(selected: Set<String>) -> Int {
        var names = Set<String>()
        for group in groups {
            for option in group.options where isSelected(group, option, in: selected) {
                names.insert(option.name)
            }
        }
        return names.count
    }

    /// The fewest subjects this group needs right now.
    func effectiveMin(_ group: SubjectGroup, selected: Set<String>) -> Int {
        guard group.fillsTotal else { return group.minPick }
        let others = uniqueTotal(selected: selected) - count(in: group, selected: selected)
        return max(group.minPick, minSubjects - others)
    }

    /// The most subjects this group allows right now, or nil when it has no limit.
    func allowedMax(_ group: SubjectGroup, selected: Set<String>) -> Int? {
        if let fullLoadLimit = group.maxPickAtFullLoad, uniqueTotal(selected: selected) == maxSubjects {
            return fullLoadLimit
        }
        return group.maxPick
    }

    func isGroupSatisfied(_ group: SubjectGroup, selected: Set<String>) -> Bool {
        let chosen = count(in: group, selected: selected)
        if chosen < effectiveMin(group, selected: selected) { return false }
        if let most = allowedMax(group, selected: selected), chosen > most { return false }
        return true
    }

    func isComplete(selected: Set<String>) -> Bool {
        (minSubjects...maxSubjects).contains(uniqueTotal(selected: selected))
            && groups.allSatisfy { isGroupSatisfied($0, selected: selected) }
    }
}

// MARK: - Messages

extension LevelCurriculum {
    /// What the learner still has to do, or nil when everything is fine.
    func hint(selected: Set<String>) -> String? {
        for group in groups where !group.locked {
            if let hint = groupHint(group, selected: selected) { return hint }
        }
        let total = uniqueTotal(selected: selected)
        if total < minSubjects {
            let missing = minSubjects - total
            return "Choose \(missing) more \(Curriculum.plural(missing, "subject")) to continue."
        }
        return total > maxSubjects ? tooManySubjectsText(total) : nil
    }

    private func groupHint(_ group: SubjectGroup, selected: Set<String>) -> String? {
        let chosen = count(in: group, selected: selected)
        let least = effectiveMin(group, selected: selected)
        if chosen < least {
            return "Pick at least \(least) \(Curriculum.plural(least, group.unit)) in \(group.title)."
        }
        guard let most = allowedMax(group, selected: selected), chosen > most else { return nil }
        if group.maxPickAtFullLoad != nil {
            return "\(chosen) \(Curriculum.plural(chosen, group.unit)) are only allowed with \(maxSubjects) subjects in total. Add subjects or remove one."
        }
        return "Remove \(chosen - most). Only \(most) \(Curriculum.plural(most, group.unit)) allowed in \(group.title)."
    }

    /// Shown only when the selection is valid and has more subjects than the minimum.
    /// It informs, it never discourages: choosing more is always fine up to the maximum.
    func extraSubjectsNote(selected: Set<String>) -> String? {
        let total = uniqueTotal(selected: selected)
        guard total > minSubjects, isComplete(selected: selected) else { return nil }
        let limit = total < maxSubjects ? "You can choose up to \(maxSubjects)." : "\(maxSubjects) is the maximum."
        return "Minimum is \(minSubjects). You’ve chosen \(total), \(total - minSubjects) more than the minimum. \(limit)"
    }

    /// Short red inline message for a group, or nil when the group is fine.
    func groupIssue(_ group: SubjectGroup, selected: Set<String>) -> String? {
        guard !group.locked else { return nil }
        let chosen = count(in: group, selected: selected)
        let least = effectiveMin(group, selected: selected)
        if chosen < least {
            if chosen == 0 { return "Select at least \(least) \(Curriculum.plural(least, group.unit))" }
            let missing = least - chosen
            return "Select \(missing) more \(Curriculum.plural(missing, group.unit))"
        }
        if let most = allowedMax(group, selected: selected), chosen > most {
            let extra = chosen - most
            return "Remove \(extra) \(Curriculum.plural(extra, group.unit))"
        }
        if let usualMost = group.maxPick, chosen > usualMost {
            return "Add more subjects to reach \(maxSubjects), or remove 1 \(group.unit)"
        }
        return nil
    }

    /// Full list of problems, shown when the learner taps Continue too early.
    func issues(selected: Set<String>) -> [String] {
        let groupIssues = groups.compactMap { group in
            groupIssue(group, selected: selected).map { "\($0) in \(group.title)." }
        }
        guard groupIssues.isEmpty else { return groupIssues }

        let total = uniqueTotal(selected: selected)
        if total < minSubjects {
            let missing = minSubjects - total
            return ["Select \(missing) more \(Curriculum.plural(missing, "subject")) in total."]
        }
        return total > maxSubjects ? [tooManySubjectsText(total)] : []
    }

    private func tooManySubjectsText(_ total: Int) -> String {
        let extra = total - maxSubjects
        return "Remove \(extra) \(Curriculum.plural(extra, "subject")). The maximum is \(maxSubjects)."
    }
}
