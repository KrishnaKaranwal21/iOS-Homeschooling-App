import Foundation
import Supabase

/// Uploads and restores a family's learning data: each child, their current week plan and their learning log.
/// Writing needs an active cloud backup subscription (checked by the server); reading back is always allowed.
enum CloudBackupService {
    private struct ChildRow: Codable {
        let id: UUID
        let ownerID: UUID
        let record: Child
        enum CodingKeys: String, CodingKey { case id, record; case ownerID = "owner_id" }
    }

    private struct PlanRow: Codable {
        let childID: UUID
        let ownerID: UUID
        let weekStart: String
        let record: WeeklyPlan
        enum CodingKeys: String, CodingKey {
            case record
            case childID = "child_id"
            case ownerID = "owner_id"
            case weekStart = "week_start"
        }
    }

    private struct EventRow: Codable {
        let id: UUID
        let childID: UUID
        let ownerID: UUID
        let occurredAt: Date
        let record: LearningEvent
        enum CodingKeys: String, CodingKey {
            case id, record
            case childID = "child_id"
            case ownerID = "owner_id"
            case occurredAt = "occurred_at"
        }
    }

    struct Backup {
        var children: [Child] = []
        var plans: [UUID: WeeklyPlan] = [:]
        var events: [UUID: [LearningEvent]] = [:]
    }

    enum Failure: Error { case notSignedIn, notSubscribed }

    private static func day(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 2000, parts.month ?? 1, parts.day ?? 1)
    }

    static func isSubscribed() async -> Bool {
        guard let client = Backend.client, AuthService.currentUserID != nil else { return false }
        return (try? await client.rpc("has_cloud_backup").execute().value as Bool) ?? false
    }

    /// Copies everything up. Uploading twice is harmless: rows are matched by the app's own ids.
    static func backUp(children: [Child], plans: [String: WeeklyPlan], events: (UUID) -> [LearningEvent]) async throws {
        guard let client = Backend.client, let me = AuthService.currentUserID else { throw Failure.notSignedIn }
        guard await isSubscribed() else { throw Failure.notSubscribed }
        let real = children.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        try await client.from("cloud_children")
            .upsert(real.map { ChildRow(id: $0.id, ownerID: me, record: $0) }).execute()
        let planRows = real.compactMap { child in
            plans[child.id.uuidString].map { PlanRow(childID: child.id, ownerID: me, weekStart: day($0.weekStart), record: $0) }
        }
        if !planRows.isEmpty { try await client.from("cloud_week_plans").upsert(planRows).execute() }
        for child in real {
            let rows = events(child.id).map { EventRow(id: $0.id, childID: child.id, ownerID: me,
                                                       occurredAt: $0.occurredAt, record: $0) }
            // The log only grows, so rows already in the cloud are skipped.
            for start in stride(from: 0, to: rows.count, by: 500) {
                try await client.from("cloud_learning_events")
                    .upsert(Array(rows[start..<min(start + 500, rows.count)]), ignoreDuplicates: true).execute()
            }
        }
    }

    /// Everything in this parent's cloud copy (newest plan per child).
    static func download() async throws -> Backup {
        guard let client = Backend.client, AuthService.currentUserID != nil else { throw Failure.notSignedIn }
        var backup = Backup()
        let children: [ChildRow] = try await client.from("cloud_children").select().execute().value
        backup.children = children.map(\.record)
        let plans: [PlanRow] = try await client.from("cloud_week_plans").select().order("week_start").execute().value
        for plan in plans { backup.plans[plan.childID] = plan.record }
        let events: [EventRow] = try await client.from("cloud_learning_events").select().order("occurred_at")
            .limit(20_000).execute().value
        backup.events = Dictionary(grouping: events.map(\.record), by: \.childID)
        return backup
    }
}
