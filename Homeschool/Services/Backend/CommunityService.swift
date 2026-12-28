import Foundation
import Supabase

/// Profiles and connection requests on the server (`profiles`, `profile_private`, `profile_children`,
/// `connections`). What each parent may see is decided by Row Level Security, not here.
enum CommunityService {
    struct ProfileRow: Codable, Equatable {
        var id: UUID
        var displayName: String
        var bio: String
        var lookingFor: [String]
        var interests: [String]
        var place: String
        var city: String
        var country: String
        var isDiscoverable: Bool

        enum CodingKeys: String, CodingKey {
            case id, bio, interests, place, city, country
            case displayName = "display_name"
            case lookingFor = "looking_for"
            case isDiscoverable = "is_discoverable"
        }
    }

    struct ChildRow: Codable, Equatable {
        var parentID: UUID
        var firstName: String
        var age: Int?
        var level: String
        var interests: [String]

        enum CodingKeys: String, CodingKey {
            case age, level, interests
            case parentID = "parent_id"
            case firstName = "first_name"
        }
    }

    struct ConnectionRow: Codable, Equatable {
        var requesterID: UUID
        var addresseeID: UUID
        var status: String
        var note: String?

        enum CodingKeys: String, CodingKey {
            case status, note
            case requesterID = "requester_id"
            case addresseeID = "addressee_id"
        }
    }

    private struct MobileRow: Encodable { let mobile: String }

    private static var client: SupabaseClient? { Backend.client }

    /// Saves the signed-in parent's profile, private mobile number and the children they share.
    /// The rows exist from sign-up (a database trigger), so this updates them.
    static func saveProfile(_ profile: ProfileRow, mobile: String, children: [ChildRow]) async throws {
        guard let client, let me = AuthService.currentUserID else { return }
        var row = profile
        row.id = me
        try await client.from("profiles").update(row).eq("id", value: me).execute()
        try await client.from("profile_private").update(MobileRow(mobile: mobile)).eq("id", value: me).execute()
        try await client.from("profile_children").delete().eq("parent_id", value: me).execute()
        let mine = children.map { child -> ChildRow in
            var copy = child
            copy.parentID = me
            return copy
        }
        if !mine.isEmpty { try await client.from("profile_children").insert(mine).execute() }
    }

    /// Other parents the signed-in parent may see, with the children they share.
    static func parents() async throws -> (profiles: [ProfileRow], children: [ChildRow]) {
        guard let client, let me = AuthService.currentUserID else { return ([], []) }
        let profiles: [ProfileRow] = try await client.from("profiles").select()
            .neq("id", value: me).neq("display_name", value: "").limit(500).execute().value
        guard !profiles.isEmpty else { return ([], []) }
        let children: [ChildRow] = try await client.from("profile_children").select()
            .in("parent_id", values: profiles.map(\.id)).execute().value
        return (profiles, children)
    }

    /// Every connection the signed-in parent is part of, sent or received.
    static func connections() async throws -> [ConnectionRow] {
        guard let client, AuthService.currentUserID != nil else { return [] }
        return try await client.from("connections").select().execute().value
    }

    static func request(to parentID: UUID, note: String) async throws {
        guard let client, let me = AuthService.currentUserID else { return }
        try await client.from("connections")
            .insert(ConnectionRow(requesterID: me, addresseeID: parentID, status: "pending", note: note)).execute()
    }

    /// Withdraws a request the signed-in parent sent, or removes a connection.
    static func remove(with parentID: UUID) async throws {
        guard let client, let me = AuthService.currentUserID else { return }
        try await client.from("connections").delete()
            .or("and(requester_id.eq.\(me),addressee_id.eq.\(parentID)),and(requester_id.eq.\(parentID),addressee_id.eq.\(me))")
            .execute()
    }

    /// Accepts or declines a request someone sent to the signed-in parent.
    static func answer(from parentID: UUID, accept: Bool) async throws {
        guard let client, let me = AuthService.currentUserID else { return }
        try await client.from("connections").update(["status": accept ? "accepted" : "declined"])
            .eq("requester_id", value: parentID).eq("addressee_id", value: me).execute()
    }
}
