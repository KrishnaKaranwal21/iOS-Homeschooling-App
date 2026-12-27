import Foundation
import Supabase

/// Chats on the server (`chat_threads`, `chat_members`, `chat_messages`). Only members can read a chat or post to
/// it (Row Level Security). Photos and voice messages are files in the private `chat-media` bucket.
enum ChatService {
    struct MemberRow: Decodable {
        let threadID: UUID
        let memberID: UUID
        let lastReadAt: Date

        enum CodingKeys: String, CodingKey {
            case threadID = "thread_id"
            case memberID = "member_id"
            case lastReadAt = "last_read_at"
        }
    }

    struct ThreadRow: Decodable {
        let id: UUID
        let title: String
        let isGroup: Bool

        enum CodingKeys: String, CodingKey {
            case id, title
            case isGroup = "is_group"
        }
    }

    struct MessageRow: Codable, Equatable {
        let id: UUID
        let threadID: UUID
        let senderID: UUID
        var body: String
        let createdAt: Date?
        /// "text", "photo" or "voice"; photos and voice messages are files in the `chat-media` bucket.
        var kind = "text"
        var mediaPath: String? = nil
        var mediaSeconds: Double? = nil

        enum CodingKeys: String, CodingKey {
            case id, body, kind
            case threadID = "thread_id"
            case senderID = "sender_id"
            case createdAt = "created_at"
            case mediaPath = "media_path"
            case mediaSeconds = "media_seconds"
        }

    }

    /// What a photo or voice message without words says on the server, where a message can't be empty.
    static let placeholders = ["photo": "📷 Photo", "voice": "🎤 Voice message"]

    /// Where the files of photos and voice messages are.
    private static let bucket = "chat-media"

    /// Uploads a photo (JPEG) or voice message (M4A) for a message; returns its path in the bucket.
    static func uploadMedia(_ data: Data, thread: UUID, message: UUID, isVoice: Bool) async throws -> String {
        guard let client else { throw URLError(.notConnectedToInternet) }
        let path = "\(thread.uuidString.lowercased())/\(message.uuidString.lowercased()).\(isVoice ? "m4a" : "jpg")"
        _ = try await client.storage.from(bucket)
            .upload(path, data: data, options: FileOptions(contentType: isVoice ? "audio/mp4" : "image/jpeg", upsert: true))
        return path
    }

    static func downloadMedia(_ path: String) async throws -> Data {
        guard let client else { throw URLError(.notConnectedToInternet) }
        return try await client.storage.from(bucket).download(path: path)
    }

    private struct NameRow: Decodable {
        let id: UUID
        let displayName: String
        enum CodingKeys: String, CodingKey { case id; case displayName = "display_name" }
    }

    /// Everything the chat list needs for the signed-in parent.
    struct Snapshot {
        var threads: [ThreadRow] = []
        var members: [MemberRow] = []
        var messages: [MessageRow] = []
        var names: [UUID: String] = [:]
    }

    private static var client: SupabaseClient? { Backend.client }

    /// The chat with a connected parent, created the first time.
    static func startDirectChat(with parentID: UUID) async throws -> UUID {
        guard let client else { throw AuthService.Failure.notConfigured }
        return try await client.rpc("start_direct_chat", params: ["other": parentID]).execute().value
    }

    static func send(_ message: MessageRow) async throws {
        guard let client else { return }
        try await client.from("chat_messages").insert(message).execute()
    }

    static func markRead(_ threadID: UUID) async {
        guard let client, let me = AuthService.currentUserID else { return }
        _ = try? await client.from("chat_members").update(["last_read_at": Date.now.ISO8601Format()])
            .eq("thread_id", value: threadID).eq("member_id", value: me).execute()
    }

    /// The signed-in parent's chats, their members' names and the latest 1,000 messages.
    static func load() async throws -> Snapshot {
        guard let client, let me = AuthService.currentUserID else { return Snapshot() }
        let mine: [MemberRow] = try await client.from("chat_members").select("thread_id, member_id, last_read_at")
            .eq("member_id", value: me).execute().value
        let ids = mine.map(\.threadID)
        guard !ids.isEmpty else { return Snapshot() }
        var snapshot = Snapshot()
        snapshot.threads = try await client.from("chat_threads").select("id, title, is_group")
            .in("id", values: ids).execute().value
        snapshot.members = try await client.from("chat_members").select("thread_id, member_id, last_read_at")
            .in("thread_id", values: ids).execute().value
        let newest: [MessageRow] = try await client.from("chat_messages")
            .select("id, thread_id, sender_id, body, created_at, kind, media_path, media_seconds")
            .in("thread_id", values: ids).order("created_at", ascending: false).limit(1000).execute().value
        snapshot.messages = newest.reversed()
        let people = Array(Set(snapshot.members.map(\.memberID)))
        let names: [NameRow] = try await client.from("profiles").select("id, display_name")
            .in("id", values: people).execute().value
        snapshot.names = Dictionary(names.map { ($0.id, $0.displayName) }, uniquingKeysWith: { first, _ in first })
        return snapshot
    }
}

extension ChatService.MessageRow {
    /// Messages from before photos and voice messages existed have no kind.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        threadID = try values.decode(UUID.self, forKey: .threadID)
        senderID = try values.decode(UUID.self, forKey: .senderID)
        body = try values.decode(String.self, forKey: .body)
        createdAt = try values.decodeIfPresent(Date.self, forKey: .createdAt)
        kind = try values.decodeIfPresent(String.self, forKey: .kind) ?? "text"
        mediaPath = try values.decodeIfPresent(String.self, forKey: .mediaPath)
        mediaSeconds = try values.decodeIfPresent(Double.self, forKey: .mediaSeconds)
    }
}
