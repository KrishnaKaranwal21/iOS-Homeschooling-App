import SwiftUI

/// Reminds the parent of each child whose exam form is due within a month.
struct ExamBanner: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let children = state.children.filter(\.examNeedsAttention)
        if !children.isEmpty {
            VStack(spacing: 10) {
                ForEach(children) { row(for: $0) }
            }
        }
    }

    private func row(for child: Child) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.title3)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(child.displayName)’s exam form")
                    .scaledFont(16, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Theme.ink)
                if let days = child.daysUntilExamDeadline {
                    Text(text(daysLeft: days))
                        .scaledFont(14, maxScale: 1.3)
                        .foregroundStyle(Theme.gatherText)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0xFFEBD9), in: .rect(cornerRadius: 22))
        .accessibilityElement(children: .combine)
    }

    private func text(daysLeft days: Int) -> String {
        switch days {
        case 0: "The last date to register is today."
        case 1: "The last date to register is tomorrow."
        default: "\(days) days left to register for the exams."
        }
    }
}
