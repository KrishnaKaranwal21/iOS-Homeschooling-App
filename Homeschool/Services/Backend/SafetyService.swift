import Foundation
import Supabase

/// Report and block on the server (Apple guideline 1.2). Reports are reviewed by the team in the dashboard;
/// blocking hides two parents from each other and stops messages between them.
enum SafetyService {
    enum Target: String { case profile, event, message, question }

    private struct ReportRow: Encodable {
        let reporterID: UUID
        let targetType: String
        let targetID: UUID
        let reason: String
        let details: String
        enum CodingKeys: String, CodingKey {
            case reason, details
            case reporterID = "reporter_id"
            case targetType = "target_type"
            case targetID = "target_id"
        }
    }

    private struct BlockRow: Codable {
        let blockerID: UUID
        let blockedID: UUID
        enum CodingKeys: String, CodingKey {
            case blockerID = "blocker_id"
            case blockedID = "blocked_id"
        }
    }

    /// Saves a report about an event on this device, and sends it to the team when the parent is signed in there.
    static func report(_ event: Event, reason: EventReportReason, details: String) throws {
        let key = "gather.eventReports"
        let saved = UserDefaults.standard.data(forKey: key) ?? Data()
        var reports = saved.isEmpty ? [] : try JSONDecoder().decode([EventReport].self, from: saved)
        reports.append(EventReport(eventKey: event.storageKey, eventTitle: event.title, reason: reason,
                                   details: details, createdAt: .now))
        UserDefaults.standard.set(try JSONEncoder().encode(reports), forKey: key)
        Task { try? await report(.event, id: event.id, reason: reason.rawValue, details: details) }
    }

    /// Sends a report to the team. Without a sign-in to the server nothing is sent.
    static func report(_ target: Target, id: UUID, reason: String, details: String = "") async throws {
        guard let client = Backend.client, let me = AuthService.currentUserID else { return }
        try await client.from("reports").insert(ReportRow(reporterID: me, targetType: target.rawValue, targetID: id,
                                                          reason: String(reason.prefix(1000)),
                                                          details: String(details.prefix(2000)))).execute()
    }

    static func block(_ parentID: UUID) async throws {
        guard let client = Backend.client, let me = AuthService.currentUserID else { return }
        try await client.from("blocks").upsert(BlockRow(blockerID: me, blockedID: parentID)).execute()
    }

    static func unblock(_ parentID: UUID) async throws {
        guard let client = Backend.client, let me = AuthService.currentUserID else { return }
        try await client.from("blocks").delete().eq("blocker_id", value: me).eq("blocked_id", value: parentID).execute()
    }

    /// Parents this parent has blocked.
    static func blocked() async throws -> Set<UUID> {
        guard let client = Backend.client, AuthService.currentUserID != nil else { return [] }
        let rows: [BlockRow] = try await client.from("blocks").select().execute().value
        return Set(rows.map(\.blockedID))
    }
}
