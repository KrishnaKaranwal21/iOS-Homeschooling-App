import StoreKit
import SwiftUI

/// What cloud backup gives a family, the two plans and the button to start. Shown until they subscribe.
struct CloudBackupOffer: View {
    let store: CloudBackupStore
    let isSignedIn: Bool
    let onSubscribed: () async -> Void
    /// The plan the parent picked, the yearly one at first.
    @State private var selectedID = CloudBackupStore.productIDs[0]

    var body: some View {
        VStack(spacing: 18) {
            ProfileCard(symbol: "sparkles", title: "What you get") {
                VStack(alignment: .leading, spacing: 14) {
                    ProfilePoint(symbol: "arrow.triangle.2.circlepath.icloud", title: "Backed up for you",
                                 text: "Each child’s profile, this week’s plan and their whole learning history, copied when you open the app.")
                    ProfilePoint(symbol: "iphone.and.arrow.forward", title: "Move to a new phone",
                                 text: "Sign in on the new phone and restore everything in one tap.")
                    ProfilePoint(symbol: "lock.shield", title: "Private to your family",
                                 text: "Never shown to other parents and never used to train any model. Your children’s names stay with you.")
                    ProfilePoint(symbol: "hand.raised", title: "Cancel any time",
                                 text: "In your Apple ID settings. Your cloud copy stays readable after you cancel, so you can still restore.")
                }
            }
            ProfileCard(symbol: "calendar", title: "Choose a plan", subtitle: "Your first month is free.") {
                VStack(spacing: 10) { plans }
            }
            VStack(spacing: 10) {
                startButton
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

    // MARK: - Plans

    /// The plans from the App Store. Until they are loaded, the usual prices.
    @ViewBuilder
    private var plans: some View {
        if store.products.isEmpty {
            planRow(id: CloudBackupStore.productIDs[0], isYearly: true, price: "₹399")
            planRow(id: CloudBackupStore.productIDs[1], isYearly: false, price: "₹49")
        } else {
            ForEach(store.products, id: \.id) { product in
                planRow(id: product.id, isYearly: product.subscription?.subscriptionPeriod.unit == .year, price: product.displayPrice)
            }
        }
    }

    private func planRow(id: String, isYearly: Bool, price: String) -> some View {
        let isSelected = selectedID == id
        return Button { selectedID = id } label: {
            HStack(spacing: 14) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .scaledFont(22)
                    .foregroundStyle(isSelected ? Theme.accent : Theme.checkBorder)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isYearly ? "Yearly" : "Monthly")
                        .scaledFont(17, weight: .semibold, maxScale: 1.25).foregroundStyle(Theme.ink)
                    Text("\(price) a \(isYearly ? "year" : "month")")
                        .scaledFont(14, maxScale: 1.3).foregroundStyle(Theme.gatherText)
                }
                Spacer(minLength: 8)
                if isYearly {
                    Text("Save 30%")
                        .scaledFont(12, weight: .semibold, maxScale: 1.2)
                        .foregroundStyle(Theme.gatherAccent)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Theme.lilac, in: Capsule())
                }
            }
            .padding(14)
            .borderedCard(isSelected ? Theme.lilac.opacity(0.6) : Theme.background, cornerRadius: 18,
                          border: isSelected ? Theme.accent : Theme.cardBorder, lineWidth: isSelected ? 2 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Starting

    /// Nil while nobody is signed in or the plans aren't loaded. Then nothing can be bought.
    private var selectedPlan: Product? {
        isSignedIn ? store.products.first { $0.id == selectedID } : nil
    }

    private var startButton: some View {
        Button {
            guard let selectedPlan else { return }
            Task { if await store.buy(selectedPlan) { await onSubscribed() } }
        } label: {
            HStack(spacing: 8) {
                if store.isWorking { ProgressView().tint(Theme.buttonText) }
                Text("Start free month")
            }
        }
        .buttonStyle(.primaryHomeschool(isDimmed: selectedPlan == nil))
        .disabled(selectedPlan == nil || store.isWorking)
        .accessibilityHint(isSignedIn ? "" : "Sign in first")
    }

    private var smallPrint: String {
        if !isSignedIn { return "Sign in to your Learnook account to use cloud backup." }
        if store.products.isEmpty {
            return "Plans couldn’t be loaded. In development, run the app from Xcode so its test store is used."
        }
        return "After the free month, the plan renews automatically at the price shown until you cancel, at least a day before it renews, in Settings → Apple ID → Subscriptions. Payment goes through your Apple ID."
    }
}
