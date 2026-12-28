import SwiftUI

/// A small coloured label showing the state of a subject or a requirement.
struct StatusPill: View {
    enum State { case required, pending, done, problem }

    let text: String
    let state: State

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .scaledFont(12, weight: .semibold)
            Text(text)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .scaledFont(13, weight: .semibold)
        .foregroundStyle(foreground)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(background))
        .animation(.snappy, value: text)
        .animation(.snappy, value: state)
    }

    private var symbol: String {
        switch state {
        case .required: return "lock.fill"
        case .pending:  return "circle.dashed"
        case .done:     return "checkmark.circle.fill"
        case .problem:  return "exclamationmark.circle.fill"
        }
    }

    private var foreground: Color {
        switch state {
        case .required, .pending: return Theme.systemGray
        case .done:               return Color.green
        case .problem:            return Color.red
        }
    }

    private var background: Color {
        switch state {
        case .required, .pending: return Theme.pillFill
        case .done:               return Color.green.opacity(0.14)
        case .problem:            return Color.red.opacity(0.12)
        }
    }
}
