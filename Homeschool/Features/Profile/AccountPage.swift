import SwiftUI

/// The accounts on this phone: switch, add another one, sign out or delete.
struct AccountPage: View {
    @Environment(AppState.self) private var state
    @State private var confirmAddAccount = false
    @State private var confirmSignOut = false
    @State private var confirmDelete = false

    var body: some View {
        ProfileCard(symbol: "person.crop.circle", title: "Account") {
            VStack(spacing: 12) {
                if let current = state.account {
                    row(for: current) { ProfileBadge(text: "Signed in") }
                }
                ForEach(state.otherAccounts, id: \.email) { other in
                    ProfileDivider()
                    row(for: other) {
                        SmallCapsuleButton(title: "Switch", color: Theme.chipFill) { state.switchAccount(to: other.email) }
                    }
                }
                ProfileDivider()
                ProfileButtonRow(symbol: "person.badge.plus", title: "Add another account") { confirmAddAccount = true }
                ProfileDivider()
                ProfileButtonRow(symbol: "rectangle.portrait.and.arrow.right", title: "Sign out") { confirmSignOut = true }
                ProfileDivider()
                deleteButton
            }
        }
        .confirmationDialog("Add another account?", isPresented: $confirmAddAccount, titleVisibility: .visible) {
            Button("Continue") { state.signOut() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You’ll sign in with a different email. This account stays on your device, and you can switch back to it from Settings.")
        }
        .confirmationDialog("Sign out?", isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button("Sign out", role: .destructive) { state.signOut() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can sign back in with your email. Your family’s details stay on this device.")
        }
        .confirmationDialog("Delete your account?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete account", role: .destructive) { state.deleteAccount() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes your account, your children’s details and learning history, your chats and your registrations from this device. It can’t be undone.")
        }
    }

    private func row(for account: Account, @ViewBuilder trailing: () -> some View) -> some View {
        HStack(spacing: 12) {
            ProfileInitial(letter: account.initial, size: 44, fontSize: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(account.name.isEmpty ? "Your account" : account.name)
                    .scaledFont(16, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(account.email)
                    .scaledFont(13, maxScale: 1.3)
                    .foregroundStyle(Theme.gatherText)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            trailing()
        }
    }

    private var deleteButton: some View {
        Button { confirmDelete = true } label: {
            HStack(spacing: 12) {
                IconTile(symbol: "trash", color: .red, background: .red.opacity(0.1))
                Text("Delete account")
                    .scaledFont(16, maxScale: 1.25)
                    .foregroundStyle(Color.red)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
