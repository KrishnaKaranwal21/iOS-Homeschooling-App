import StoreKit
import SwiftUI

/// Settings → Privacy → Cloud backup: an optional paid copy of the children's learning in the cloud.
/// Purchases go through Apple (In-App Purchase); in development they use Xcode's test store, with no real money.
struct CloudBackupView: View {
    @Environment(AppState.self) private var state
    @State private var isBackingUp = false
    @State private var isRestoring = false
    @State private var confirmRestore = false
    /// How a backup or a restore ended, for the alert.
    @State private var notice: String?

    private var store: CloudBackupStore { state.cloudBackup }
    private var isSignedIn: Bool { AuthService.currentUserID != nil }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                hero
                if store.isSubscribed {
                    subscribedCard
                } else {
                    CloudBackupOffer(store: store, isSignedIn: isSignedIn, onSubscribed: backUp)
                }
                restoreCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 8).padding(.bottom, 32)
        }
        .background(Theme.background)
        .navigationTitle("Cloud backup")
        .navigationBarTitleDisplayMode(.inline)
        .task { await store.start() }
        .confirmationDialog("Restore from the cloud?", isPresented: $confirmRestore, titleVisibility: .visible) {
            Button("Restore") { Task { await restore() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Children, plans and learning history missing from this phone are added back. Nothing on this phone is deleted.")
        }
        .messageAlert("Cloud backup", message: alertText)
    }

    /// This page's own notice, or a message from the store.
    private var alertText: Binding<String?> {
        Binding(get: { notice ?? store.message }, set: { notice = $0; store.message = $0 })
    }

    // MARK: - Top

    private var hero: some View {
        VStack(spacing: 10) {
            IconTile(symbol: store.isSubscribed ? "checkmark.icloud.fill" : "icloud.and.arrow.up",
                     size: 76, fontSize: 34, cornerRadius: 24)
            Text("Keep a safe copy of your children’s learning")
                .scaledFont(22, weight: .bold, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text("Your plans and progress always stay on this phone. Cloud backup adds a private copy you can bring back on a new phone.")
                .scaledFont(15, maxScale: 1.3)
                .foregroundStyle(Theme.gatherText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    // MARK: - Subscribed

    private var subscribedCard: some View {
        let hasOneChild = state.children.filter { !$0.name.isEmpty }.count == 1
        return ProfileCard(symbol: "checkmark.seal", title: "Cloud backup is on", subtitle: planText) {
            VStack(alignment: .leading, spacing: 14) {
                Label(lastBackupText, systemImage: "clock.arrow.circlepath")
                    .scaledFont(15, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
                Text("Backs up \(hasOneChild ? "your child" : "all your children") automatically when you open the app.")
                    .scaledFont(14, maxScale: 1.3)
                    .foregroundStyle(Theme.gatherText)
                Button { Task { await backUp() } } label: {
                    HStack(spacing: 8) {
                        if isBackingUp { ProgressView().tint(Theme.buttonText) }
                        Text(isBackingUp ? "Backing up…" : "Back up now")
                    }
                }
                .buttonStyle(.primaryHomeschool)
                .disabled(isBackingUp)
                Button("Manage subscription", action: openSubscriptions)
                    .scaledFont(15, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Theme.gatherAccent)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }

    private var planText: String {
        guard case .subscribed(let renews, let productID) = store.status else { return "" }
        let plan = productID.hasSuffix("yearly") ? "Yearly plan" : "Monthly plan"
        guard let renews else { return plan }
        return "\(plan) · renews \(renews.formatted(date: .abbreviated, time: .omitted))"
    }

    private var lastBackupText: String {
        guard let last = store.lastBackup else { return "Not backed up yet" }
        return "Backed up \(last.formatted(.relative(presentation: .named)))"
    }

    // MARK: - Restore (always available)

    private var restoreCard: some View {
        ProfileCard(symbol: "arrow.down.circle", title: "Restore from the cloud",
                    subtitle: "On a new phone, or after reinstalling. Works even if your plan has ended.") {
            Button { confirmRestore = true } label: {
                HStack(spacing: 8) {
                    if isRestoring { ProgressView() }
                    Text(isRestoring ? "Restoring…" : "Restore my children’s learning")
                        .scaledFont(16, weight: .semibold, maxScale: 1.25)
                }
                .foregroundStyle(Theme.gatherAccent)
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.plain)
            .disabled(!isSignedIn || isRestoring)
        }
    }

    // MARK: - Actions

    private func backUp() async {
        isBackingUp = true
        defer { isBackingUp = false }
        if let problem = await state.backUpToCloud() { notice = problem }
    }

    private func restore() async {
        isRestoring = true
        defer { isRestoring = false }
        do {
            let count = try await state.restoreFromCloud()
            notice = count == 0 ? "Your learning history is up to date with the cloud copy."
                : "Restored \(count) \(count == 1 ? "child" : "children") and their learning history."
        } catch {
            notice = "Nothing could be restored. Check your connection, and that you’re signed in to the right account."
        }
    }

    /// Opens Apple's own page for changing or cancelling the plan.
    private func openSubscriptions() {
        Task {
            guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
            try? await AppStore.showManageSubscriptions(in: scene)
        }
    }
}
