import SwiftUI

/// One subject of a group, with a round check mark. Compulsory subjects can't be tapped.
struct SubjectRow: View {
    let group: SubjectGroup
    let option: SubjectOption
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        if group.locked {
            row
        } else {
            Button(action: action) { row }
                .buttonStyle(.plain)
        }
    }

    private var row: some View {
        HStack(spacing: 12) {
            Image(systemName: SubjectIcon.symbol(for: option.name, groupId: group.id))
                .scaledFont(18)
                .frame(width: 24)
                .foregroundStyle(Theme.obsidian)
            Text(option.name).foregroundStyle(Theme.obsidian)
            if let code = option.code {
                Text("(\(code))").font(.caption).foregroundStyle(Theme.systemGray)
            }
            Spacer(minLength: 8)
            checkMark
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 54)
        .contentShape(Rectangle())
    }

    private var checkMark: some View {
        ZStack {
            Circle().fill(isOn ? Theme.pink : Color.clear)
            Circle().stroke(isOn ? Color.clear : Theme.checkBorder, lineWidth: 1.5)
            if isOn {
                Image(systemName: "checkmark")
                    .scaledFont(12, weight: .bold)
                    .foregroundStyle(Theme.obsidian)
            }
        }
        .frame(width: 28, height: 28)
    }
}
