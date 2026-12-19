import Foundation
import Supabase

/// Gatherings on the server (`events`, `event_bookings`, `event_questions`). Everyone signed in can browse events;
/// hosts manage their own; bookings are private to the parent and the host (Row Level Security).
enum GatherService {
    struct EventRow: Codable, Equatable {
        var id: UUID
        var hostID: UUID
        var hostName: String
        var hostRole: String
        var title: String
        var category: String
        var kind: String
        var startsAt: Date
        var endsAt: Date
        var mode: String
        var locality: String
        var location: String
        var country: String
        var latitude: Double?
        var longitude: Double?
        var ages: String
        var parentPresence: String
        var about: String
        var faqs: [EventFAQ]
        var price: Int?
        var symbol: String
        var coverName: String?

        enum CodingKeys: String, CodingKey {
            case id, title, category, kind, mode, locality, location, country, latitude, longitude, ages, about, faqs
            case price, symbol
            case hostID = "host_id"
            case hostName = "host_name"
            case hostRole = "host_role"
            case startsAt = "starts_at"
            case endsAt = "ends_at"
            case parentPresence = "parent_presence"
            case coverName = "cover_name"
        }
    }

    struct BookingRow: Codable, Equatable {
        var id: UUID
        var eventID: UUID
        var parentID: UUID
        var registrant: Registrant
        var places: Int
        var accompanying: Bool
        var amountPaid: Int?
        var createdAt: Date?

        enum CodingKeys: String, CodingKey {
            case id, registrant, places, accompanying
            case eventID = "event_id"
            case parentID = "parent_id"
            case amountPaid = "amount_paid"
            case createdAt = "created_at"
        }
    }

    struct QuestionRow: Codable, Equatable {
        var id: UUID
        var eventID: UUID
        var askerID: UUID
        var askerName: String
        var question: String
        var answer: String?
        var createdAt: Date?

        enum CodingKeys: String, CodingKey {
            case id, question, answer
            case eventID = "event_id"
            case askerID = "asker_id"
            case askerName = "asker_name"
            case createdAt = "created_at"
        }
    }

    struct CountRow: Decodable {
        let eventID: UUID
        let places: Int
        enum CodingKeys: String, CodingKey { case places; case eventID = "event_id" }
    }

    /// A gathering one of my connections booked.
    struct FriendBooking: Decodable, Equatable {
        let eventID: UUID
        let parentID: UUID
        let parentName: String
        let bookedAt: Date
        enum CodingKeys: String, CodingKey {
            case eventID = "event_id"
            case parentID = "parent_id"
            case parentName = "parent_name"
            case bookedAt = "booked_at"
        }
    }

    struct Snapshot {
        var events: [EventRow] = []
        var bookings: [BookingRow] = []
        var questions: [QuestionRow] = []
        var counts: [UUID: Int] = [:]
        var friendBookings: [FriendBooking] = []
    }

    private static var client: SupabaseClient? { Backend.client }

    /// Upcoming and recent gatherings (from a month ago), with this parent's bookings, questions and place counts.
    static func load() async throws -> Snapshot {
        guard let client, AuthService.currentUserID != nil else { return Snapshot() }
        let since = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .now
        var snapshot = Snapshot()
        snapshot.events = try await client.from("events").select()
            .eq("is_cancelled", value: false).gte("ends_at", value: since.ISO8601Format())
            .order("starts_at").limit(300).execute().value
        let ids = snapshot.events.map(\.id)
        guard !ids.isEmpty else { return snapshot }
        // Bookings this parent can see: their own, and bookings on events they host.
        snapshot.bookings = try await client.from("event_bookings").select().in("event_id", values: ids).execute().value
        snapshot.questions = try await client.from("event_questions").select().in("event_id", values: ids)
            .order("created_at").execute().value
        let counts: [CountRow] = try await client.rpc("event_booking_counts", params: ["ids": ids]).execute().value
        // Older servers without the function still load the rest.
        snapshot.friendBookings = (try? await client.rpc("connection_bookings").execute().value) ?? []
        snapshot.counts = Dictionary(counts.map { ($0.eventID, $0.places) }, uniquingKeysWith: { first, _ in first })
        return snapshot
    }

    static func host(_ event: EventRow) async throws {
        guard let client else { return }
        try await client.from("events").insert(event).execute()
    }

    static func book(_ booking: BookingRow) async throws {
        guard let client else { return }
        try await client.from("event_bookings").insert(booking).execute()
    }

    static func cancelBooking(eventID: UUID) async throws {
        guard let client, let me = AuthService.currentUserID else { return }
        try await client.from("event_bookings").delete().eq("event_id", value: eventID).eq("parent_id", value: me)
            .execute()
    }

    static func ask(_ question: QuestionRow) async throws {
        guard let client else { return }
        try await client.from("event_questions").insert(question).execute()
    }

    private struct AnswerUpdate: Encodable {
        let answer: String
        let answeredAt: Date
        enum CodingKeys: String, CodingKey { case answer; case answeredAt = "answered_at" }
    }

    static func answer(_ questionID: UUID, with text: String) async throws {
        guard let client else { return }
        try await client.from("event_questions").update(AnswerUpdate(answer: text, answeredAt: .now))
            .eq("id", value: questionID).execute()
    }

    private struct FAQUpdate: Encodable { let faqs: [EventFAQ] }

    static func updateFAQs(of eventID: UUID, to faqs: [EventFAQ]) async throws {
        guard let client else { return }
        try await client.from("events").update(FAQUpdate(faqs: faqs)).eq("id", value: eventID).execute()
    }
}
