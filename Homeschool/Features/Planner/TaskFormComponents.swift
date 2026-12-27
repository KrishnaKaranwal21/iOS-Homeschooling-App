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

// MARK: - TaskFieldRow

/// A title on the left and the current value in a pill on the right.
struct TaskFieldRow: View {
    let title: String
    var subtitle: String?
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).scaledFont(15, weight: .medium, maxScale: 1.2)
                if let subtitle {
                    Text(subtitle).scaledFont(11, maxScale: 1.2).foregroundStyle(WeekStyle.secondary)
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 7) {
                Text(value).scaledFont(14, maxScale: 1.2)
                Image(systemName: "chevron.down").accessibilityHidden(true).scaledFont(10)
            }
            .padding(.horizontal, 11).padding(.vertical, 5)
            .background(WeekStyle.field, in: Capsule())
        }
        .foregroundStyle(Theme.ink)
        .frame(minHeight: subtitle == nil ? 42 : 52)
        .contentShape(Rectangle())
    }
}

// MARK: - TaskTextRow

/// A row that unfolds a text field. When there is text already, it starts unfolded.
struct TaskTextRow: View {
    let title: String
    let subtitle: String
    let prompt: String
    @Binding var text: String
    @State private var isOpen: Bool

    init(_ title: String, subtitle: String, prompt: String, text: Binding<String>) {
        self.title = title
        self.subtitle = subtitle
        self.prompt = prompt
        _text = text
        _isOpen = State(initialValue: !text.wrappedValue.isEmpty)
    }

    var body: some View {
        let closedValue = text.isEmpty ? "Add" : "Edit"
        VStack(spacing: 0) {
            Button { withAnimation { isOpen.toggle() } } label: {
                TaskFieldRow(title: title, subtitle: subtitle, value: isOpen ? "Hide" : closedValue)
            }
            .buttonStyle(.plain)
            if isOpen {
                TextField(prompt, text: $text, axis: .vertical)
                    .lineLimit(3...6).bodyText().padding(.bottom, 12)
                    .accessibilityLabel(title)
            }
        }
    }
}

// MARK: - White cards

extension View {
    /// The white card around rows of the task form.
    func taskRowsCard() -> some View {
        padding(.horizontal, 14)
            .borderedCard(cornerRadius: 16, border: WeekStyle.border, lineWidth: 0.8)
    }
}

/// The line between two rows of a white card.
struct TaskRowDivider: View {
    var body: some View { Divider().overlay(WeekStyle.border) }
}
