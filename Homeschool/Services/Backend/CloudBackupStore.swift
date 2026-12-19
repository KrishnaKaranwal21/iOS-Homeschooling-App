import Foundation
import Observation
import StoreKit
import Supabase

/// The Cloud backup subscription (Apple In-App Purchase, StoreKit 2) and the backup status shown in Settings.
/// In development the products come from `StoreKit/Learnook.storekit` (Xcode's test store: no real money).
@MainActor @Observable
final class CloudBackupStore {
    static let productIDs = ["KK.Homeschool.cloudbackup.yearly", "KK.Homeschool.cloudbackup.monthly"]

    enum Status: Equatable { case unknown, notSubscribed, subscribed(renews: Date?, productID: String) }

    private(set) var products: [Product] = []
    private(set) var status: Status = .unknown
    private(set) var isWorking = false
    var message: String?

    /// When this phone last finished a backup.
    var lastBackup: Date? {
        get { access(keyPath: \.lastBackup); return UserDefaults.standard.object(forKey: Self.lastBackupKey) as? Date }
        set {
            withMutation(keyPath: \.lastBackup) { UserDefaults.standard.set(newValue, forKey: Self.lastBackupKey) }
        }
    }
    static let lastBackupKey = "cloudBackup.lastBackup"

    @ObservationIgnored private var updates: Task<Void, Never>?

    var isSubscribed: Bool { if case .subscribed = status { true } else { false } }

    /// Loads the plans and the current subscription, and keeps listening for renewals and refunds.
    func start() async {
        if updates == nil {
            updates = Task { [weak self] in
                for await result in Transaction.updates {
                    if case .verified(let transaction) = result { await transaction.finish() }
                    await self?.refresh()
                }
            }
        }
        if products.isEmpty {
            products = ((try? await Product.products(for: Self.productIDs)) ?? [])
                .sorted { $0.price > $1.price }     // yearly first
        }
        await refresh()
    }

    /// The active subscription, from Apple's signed record on this phone. It is also recorded on the server so the
    /// server lets backups through.
    func refresh() async {
        var active: Transaction?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, Self.productIDs.contains(transaction.productID),
                  transaction.revocationDate == nil else { continue }
            if transaction.expirationDate.map({ $0 > .now }) ?? true { active = transaction }
        }
        guard let active else { status = .notSubscribed; return }
        status = .subscribed(renews: active.expirationDate, productID: active.productID)
        await Self.recordOnServer(active)
    }

    /// Test purchases (Xcode, sandbox) are recorded directly; App Store purchases will be checked by a server
    /// function with Apple before backups are allowed (not written yet).
    private static func recordOnServer(_ transaction: Transaction) async {
        guard transaction.environment != .production, let client = Backend.client,
              AuthService.currentUserID != nil else { return }
        let expires = (transaction.expirationDate ?? .now.addingTimeInterval(31 * 86_400)).ISO8601Format()
        _ = try? await client.rpc("record_test_cloud_backup", params: [
            "product_id": transaction.productID,
            "transaction_id": String(transaction.originalID),
            "expires_at": expires,
        ]).execute()
    }

    /// Buys a plan. Returns true when the parent is now subscribed.
    func buy(_ product: Product) async -> Bool {
        isWorking = true
        defer { isWorking = false }
        do {
            let options: Set<Product.PurchaseOption> = AuthService.currentUserID
                .map { [.appAccountToken($0)] } ?? []
            switch try await product.purchase(options: options) {
            case .success(.verified(let transaction)):
                await transaction.finish()
                await refresh()
                return isSubscribed
            case .success(.unverified):
                message = "Apple couldn’t confirm this purchase. You haven’t been charged twice; please try again."
            case .pending:
                message = "Your purchase is waiting for approval. Cloud backup turns on once it’s approved."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = "The purchase didn’t go through. Please try again."
        }
        return false
    }

    /// "Restore purchases": asks Apple for this Apple ID's purchases again.
    func restore() async {
        isWorking = true
        defer { isWorking = false }
        try? await AppStore.sync()
        await refresh()
        message = isSubscribed ? "Your cloud backup is active again." : "No cloud backup subscription was found for this Apple ID."
    }
}
