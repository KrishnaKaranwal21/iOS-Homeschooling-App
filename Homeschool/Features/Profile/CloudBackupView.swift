import StoreKit
import SwiftUI

/// Settings → Privacy → Cloud backup: an optional paid copy of the children's learning in the cloud.
/// Purchases go through Apple (In-App Purchase); in development they use Xcode's test store, with no real money.
struct CloudBackupView: View {
    @Environment(AppState.self) private var state
    @State private var selectedID = CloudBackupStore.productIDs[0]     // yearly
    @State private var isBackingUp = false
    @State private var isRestoring = false
    @State private var confirmRestore = false
    @State private var notice: String?

    private var store: CloudBackupStore { state.cloudBackup }
    private var signedIn: Bool { AuthService.currentUserID != nil }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                hero
                if store.isSubscribed { active } else { offer }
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
        .alert("Cloud backup", isPresented: Binding(get: { notice != nil || store.message != nil },
                                                   set: { if !$0 { notice = nil; store.message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(notice ?? store.message ?? "")
        }
    }

    // MARK: - Top

    private var hero: some View {
        VStack(spacing: 10) {
            Image(systemName: store.isSubscribed ? "checkmark.icloud.fill" : "icloud.and.arrow.up")
                .scaledFont(34, weight: .semibold)
                .foregroundStyle(Theme.gatherAccent)
                .frame(width: 76, height: 76)
                .background(Theme.lilac, in: .rect(cornerRadius: 24))
                .accessibilityHidden(true)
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

    // MARK: - Not subscribed

    private var offer: some View {
        VStack(spacing: 18) {
            ProfileCard(symbol: "sparkles", title: "What you get") {
                VStack(alignment: .leading, spacing: 14) {
                    point("arrow.triangle.2.circlepath.icloud", "Backed up for you",
                          "Each child’s profile, this week’s plan and their whole learning history, copied when you open the app.")
                    point("iphone.and.arrow.forward", "Move to a new phone",
                          "Sign in on the new phone and restore everything in one tap.")
                    point("lock.shield", "Private to your family",
                          "Never shown to other parents and never used to train any model. Your children’s names stay with you.")
                    point("hand.raised", "Cancel any time",
                          "In your Apple ID settings. Your cloud copy stays readable after you cancel, so you can still restore.")
                }
            }

            ProfileCard(symbol: "calendar", title: "Choose a plan", subtitle: "Your first month is free.") {
                VStack(spacing: 10) {
                    if store.products.isEmpty {
                        planRow(id: CloudBackupStore.productIDs[0], name: "Yearly", price: "₹399 a year",
                                note: "Save 30%")
                        planRow(id: CloudBackupStore.productIDs[1], name: "Monthly", price: "₹49 a month", note: nil)
                    } else {
                        ForEach(store.products, id: \.id) { product in
                            let yearly = product.subscription?.subscriptionPeriod.unit == .year
                            planRow(id: product.id, name: yearly ? "Yearly" : "Monthly",
                                    price: "\(product.displayPrice) a \(yearly ? "year" : "month")",
                                    note: yearly ? "Save 30%" : nil)
                        }
                    }
                }
            }

            VStack(spacing: 10) {
                Button {
                    Task { await buy() }
                } label: {
                    HStack(spacing: 8) {
                        if store.isWorking { ProgressView().tint(Theme.buttonText) }
                        Text("Start free month")
                    }
                }
                .buttonStyle(.primaryHomeschool(isDimmed: !canBuy))
                .disabled(!canBuy || store.isWorking)
                .accessibilityHint(signedIn ? "" : "Sign in first")

                Button("Restore purchases") { Task { await store.restore() } }
                    .scaledFont(15, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Theme.gatherAccent)
                    .frame(minHeight: 44)
                    .disabled(store.isWorking)

                Text(smallPrint)
                    .scaledFont(12, maxScale: 1.3)
                    .foregroundStyle(Theme.gatherText)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var canBuy: Bool {
        signedIn && store.products.contains { $0.id == selectedID }
    }

    private var smallPrint: String {
        if !signedIn { return "Sign in to your Learnook account to use cloud backup." }
        if store.products.isEmpty {
            return "Plans couldn’t be loaded. In development, run the app from Xcode so its test store is used."
        }
        return "After the free month, the plan renews automatically at the price shown until you cancel, at least a day before it renews, in Settings → Apple ID → Subscriptions. Payment goes through your Apple ID."
    }

    private func planRow(id: String, name: String, price: String, note: String?) -> some View {
        let selected = selectedID == id
        return Button { selectedID = id } label: {
            HStack(spacing: 14) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .scaledFont(22)
                    .foregroundStyle(selected ? Theme.accent : Theme.checkBorder)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).scaledFont(17, weight: .semibold, maxScale: 1.25).foregroundStyle(Theme.ink)
                    Text(price).scaledFont(14, maxScale: 1.3).foregroundStyle(Theme.gatherText)
                }
                Spacer(minLength: 8)
                if let note {
                    Text(note)
                        .scaledFont(12, weight: .semibold, maxScale: 1.2)
                        .foregroundStyle(Theme.gatherAccent)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Theme.lilac, in: Capsule())
                }
            }
            .padding(14)
            .background(selected ? Theme.lilac.opacity(0.6) : Theme.background, in: .rect(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18)
                .strokeBorder(selected ? Theme.accent : Theme.cardBorder, lineWidth: selected ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Subscribed

    private var active: some View {
        ProfileCard(symbol: "checkmark.seal", title: "Cloud backup is on", subtitle: planText) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label(lastBackupText, systemImage: "clock.arrow.circlepath")
                        .scaledFont(15, maxScale: 1.3)
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                }
                Text("Backs up \(state.children.filter { !$0.name.isEmpty }.count == 1 ? "your child" : "all your children") automatically when you open the app.")
                    .scaledFont(14, maxScale: 1.3)
                    .foregroundStyle(Theme.gatherText)
                Button {
                    Task { await backUp() }
                } label: {
                    HStack(spacing: 8) {
                        if isBackingUp { ProgressView().tint(Theme.buttonText) }
                        Text(isBackingUp ? "Backing up…" : "Back up now")
                    }
                }
                .buttonStyle(.primaryHomeschool)
                .disabled(isBackingUp)
                Button("Manage subscription") {
                    Task {
                        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
                        try? await AppStore.showManageSubscriptions(in: scene)
                    }
                }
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
            Button {
                confirmRestore = true
            } label: {
                HStack(spacing: 8) {
                    if isRestoring { ProgressView() }
                    Text(isRestoring ? "Restoring…" : "Restore my children’s learning")
                        .scaledFont(16, weight: .semibold, maxScale: 1.25)
                }
                .foregroundStyle(Theme.gatherAccent)
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.plain)
            .disabled(!signedIn || isRestoring)
        }
    }

    // MARK: - Actions

    private func buy() async {
        guard let product = store.products.first(where: { $0.id == selectedID }) else { return }
        if await store.buy(product) {
            await backUp()
        }
    }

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

    private func point(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .scaledFont(14, weight: .semibold)
                .foregroundStyle(Theme.gatherAccent)
                .frame(width: 32, height: 32)
                .background(Theme.lilac, in: .rect(cornerRadius: 10))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).scaledFont(16, weight: .semibold, maxScale: 1.25).foregroundStyle(Theme.ink)
                Text(text).scaledFont(14, maxScale: 1.3).foregroundStyle(Theme.gatherText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
