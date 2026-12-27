import SwiftUI

// MARK: - ChatAvatar

/// The round badge with a chat's initials.
struct ChatAvatar: View {
    let thread: ChatThread
    let size: CGFloat

    var body: some View {
        Text(thread.initials)
            .font(.system(size: size * 0.34, weight: .bold))
            .foregroundStyle(Theme.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(Theme.pink))
            .accessibilityHidden(true)
    }
}

// MARK: - ReadTicks

/// One tick when sent, two when delivered, two in the accent colour once read.
struct ReadTicks: View {
    let status: MessageStatus

    var body: some View {
        HStack(spacing: -6) {
            Image(systemName: "checkmark")
            if status != .sent { Image(systemName: "checkmark") }
        }
        .scaledFont(11, weight: .bold)
        .foregroundStyle(status == .read ? Theme.tabSelected : Theme.secondary)
        .accessibilityLabel(label)
    }

    private var label: String {
        switch status {
        case .sent: "Sent"
        case .delivered: "Delivered"
        case .read: "Read"
        }
    }
}

// MARK: - ListColorDot

/// The colour of a list the parent made.
struct ListColorDot: View {
    let color: Color
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .overlay(Circle().stroke(Theme.ink.opacity(0.12), lineWidth: 0.5))
    }
}

// MARK: - SelectionCircle

/// The circle at the end of a row: filled with a check mark once the row is chosen.
struct SelectionCircle: View {
    let isOn: Bool

    var body: some View {
        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
            .foregroundStyle(isOn ? Theme.tabSelected : Theme.dotInactive)
    }
}

// MARK: - RoundRowIcon

/// A symbol in a lavender circle, at the start of a row such as "New group" or "Locked chats".
struct RoundRowIcon: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .foregroundStyle(Theme.ink)
            .frame(width: 48, height: 48)
            .background(Circle().fill(Theme.lavender))
    }
}

// MARK: - ChatToastView

/// The dark bar at the bottom of the chat list, like "List was created", with an optional button.
struct ChatToastView: View {
    let toast: ChatToast
    let onAction: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(toast.message)
                .scaledFont(15, maxScale: 1.3)
                .foregroundStyle(Color.white)
            Spacer(minLength: 8)
            if let title = toast.actionTitle {
                Button(action: onAction) {
                    Text(title)
                        .scaledFont(15, weight: .semibold, maxScale: 1.3)
                        .foregroundStyle(Theme.buttonText)
                        .underline()
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
        .background(Theme.buttonFill, in: .rect(cornerRadius: 16))
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
        .accessibilityElement(children: .combine)
    }
}
