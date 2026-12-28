import SwiftUI

/// One group of subjects in child setup: its title, how many are chosen, any problem, and a row per subject.
struct SubjectGroupSection: View {
    let group: SubjectGroup
    let curriculum: LevelCurriculum
    let selected: Set<String>
    let issue: String?
    let onToggle: (SubjectOption) -> Void

    private var chosen: Int { curriculum.count(in: group, selected: selected) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            rows
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(group.title)
                    .cardTitle()
                Spacer(minLength: 8)
                StatusPill(text: statusText, state: pillState)
            }
            if let issue {
                Label(issue, systemImage: "exclamationmark.circle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.red)
            }
        }
    }

    private var pillState: StatusPill.State {
        if group.locked { return .required }
        if issue != nil { return .problem }
        return chosen > 0 && curriculum.isGroupSatisfied(group, selected: selected) ? .done : .pending
    }

    /// Short and numeric, e.g. "0 of 1–2".
    private var statusText: String {
        if group.locked { return "Required" }
        let least = curriculum.effectiveMin(group, selected: selected)
        if let most = group.maxPick {
            return least == most || least == 0 ? "\(chosen) of \(most)" : "\(chosen) of \(least)–\(most)"
        }
        return least > 0 ? "\(chosen) of \(least)+" : "\(chosen) chosen"
    }

    // MARK: - Rows

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(group.options) { option in
                SubjectRow(group: group, option: option, isOn: curriculum.isSelected(group, option, in: selected)) {
                    onToggle(option)
                }
                if option.id != group.options.last?.id {
                    Rectangle()
                        .fill(Theme.cardBorder)
                        .frame(height: 1)
                        .padding(.leading, 52)
                }
            }
        }
        .insetCard()
    }
}
