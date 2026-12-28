import SwiftUI

/// Shown when there are no chats at all: where to find someone to talk to.
struct ChatsWelcomeCard: View {
    let onFindParents: () -> Void
    @Environment(\.openTab) private var openTab

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HomeMascotView()
                    .frame(width: 120)
                    .accessibilityHidden(true)
                Text("Your conversations start here")
                    .sectionTitle()
                Text("Connect with parents studying the same NIOS level or join a local gathering to start a conversation.")
                    .scaledFont(16, maxScale: 1.3)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    button("Find parents", textColor: .white, fill: Theme.buttonFill, action: onFindParents)
                    button("Join a gathering", textColor: Theme.ink, fill: Theme.surface) { openTab(.gather) }
                }
                .padding(.top, 4)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.lavenderPale, in: .rect(cornerRadius: 28))
            .padding(.horizontal, 18)
            .padding(.top, 12)
        }
    }

    private func button(_ title: String, textColor: Color, fill: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .scaledFont(15, weight: .semibold, maxScale: 1.2)
                .foregroundStyle(textColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(Capsule().fill(fill))
        }
        .buttonStyle(.plain)
    }
}
