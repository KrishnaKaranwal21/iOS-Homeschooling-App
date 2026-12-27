import SwiftUI

// Pieces the cards of the task form share.

// MARK: - TaskHeadingCard

/// A grey card with a small heading.
struct TaskHeadingCard<Content: View>: View {
    let heading: String
    let spacing: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            Text(heading)
                .scaledFont(11, weight: .semibold, maxScale: 1.2)
                .foregroundStyle(WeekStyle.secondary).tracking(0.5)
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paleGray, in: .rect(cornerRadius: 16))
    }
}

// MARK: - TaskSubjectMenu

/// The pill that shows a task's subject and opens a menu with the others.
struct TaskSubjectMenu: View {
    let subjects: [String]
    @Binding var selection: String
    let symbol: String

    var body: some View {
        Menu {
            Picker("Subject", selection: $selection) {
                ForEach(subjects, id: \.self) { Text($0).tag($0) }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                Text(selection)
                Image(systemName: "chevron.down").accessibilityHidden(true).scaledFont(11)
            }
            .scaledFont(14, weight: .medium, maxScale: 1.2)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Color(hex: 0xECEAF6), in: Capsule())
            .overlay(Capsule().strokeBorder(.white, lineWidth: 1))
        }
        .accessibilityLabel("Subject, \(selection)")
    }
}
