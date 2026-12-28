import SwiftUI

/// Invites a parent to host an event of their own. It can be closed.
struct EventHostBanner: View {
    let onCreate: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Become an organizer for free!")
                    .scaledFont(14, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Theme.ink)
                Text("Create an event today!")
                    .scaledFont(13, maxScale: 1.25)
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 0)
            Button(action: onCreate) {
                Text("Create")
                    .scaledFont(12, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 34)
                    .background(Theme.accentFill, in: Capsule())
            }
        }
        .padding(16)
        .frame(minHeight: 76)
        .background(LinearGradient(colors: [Theme.lilac, Theme.lavender.opacity(0.5)],
                                   startPoint: .leading, endPoint: .trailing), in: .rect(cornerRadius: 24))
        .overlay(alignment: .topTrailing) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .scaledFont(10, weight: .medium)
                    .foregroundStyle(Theme.ink)
                    .frame(width: 28, height: 28)
                    .background(Theme.field, in: Circle())
            }
            .offset(x: 6, y: -6)
            .accessibilityLabel("Dismiss organizer suggestion")
        }
        .buttonStyle(.plain)
    }
}
