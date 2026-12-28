import Foundation
import Testing
@testable import Homeschool

@MainActor
struct GatherSyncTests {
    private func sample() -> Event {
        var event = MockData.events.first { !$0.faqs.isEmpty } ?? MockData.events[0]
        event.price = 250
        event.parentPresence = .dropOffOnly
        event.mode = .inPerson
        return event
    }

    @Test func hostedEventSurvivesTheTripToTheServerAndBack() {
        let me = UUID()
        let event = sample()
        let row = AppState.row(from: event, host: me)
        #expect(row.parentPresence == "dropOffOnly")
        #expect(row.kind == event.kind.rawValue)
        #expect(row.mode == "inPerson")

        let back = AppState.event(from: row, me: me, snapshot: GatherService.Snapshot())
        #expect(back.id == event.id)
        #expect(back.title == event.title)
        #expect(back.start == event.start && back.end == event.end)
        #expect(back.parentPresence == .dropOffOnly)
        #expect(back.price == 250)
        #expect(back.faqs == event.faqs)
        #expect(back.isHostedByMe)
        #expect(!back.isRegistered)
    }

    @Test func bookingsCountsAndQuestionsComeFromTheSnapshot() {
        let me = UUID(), host = UUID()
        let row = AppState.row(from: sample(), host: host)
        var snapshot = GatherService.Snapshot()
        snapshot.events = [row]
        snapshot.counts = [row.id: 7]
        snapshot.bookings = [GatherService.BookingRow(id: UUID(), eventID: row.id, parentID: me, registrant: Registrant(),
                                                      places: 2, accompanying: true, amountPaid: 500, createdAt: .now)]
        snapshot.questions = [
            GatherService.QuestionRow(id: UUID(), eventID: row.id, askerID: me, askerName: "Me", question: "Parking?",
                                      answer: "Yes, at the gate.", createdAt: .now),
            GatherService.QuestionRow(id: UUID(), eventID: row.id, askerID: UUID(), askerName: "", question: "Snacks?",
                                      answer: nil, createdAt: .now),
        ]
        let event = AppState.event(from: row, me: me, snapshot: snapshot)
        #expect(!event.isHostedByMe)
        #expect(event.isRegistered)
        #expect(event.registeredCount == 7)
        #expect(event.questions.count == 2)
        #expect(event.questions[0].askedByMe && event.questions[0].answer == "Yes, at the gate.")
        #expect(event.questions[1].asker == "A parent" && !event.questions[1].askedByMe)
    }

    @Test func connectionsBookingsBecomeJoinedNotificationsAndSamplesGo() {
        let state = AppState()
        var event = sample()
        event.isHostedByMe = false
        state.events = [event]
        state.notifications = MockData.notifications
        let asha = UUID(), ravi = UUID()
        state.showFriendBookings([
            .init(eventID: event.id, parentID: asha, parentName: "Asha Rao", bookedAt: .now.addingTimeInterval(-600)),
            .init(eventID: event.id, parentID: ravi, parentName: "Ravi", bookedAt: .now.addingTimeInterval(-7_200)),
            .init(eventID: UUID(), parentID: ravi, parentName: "Ravi", bookedAt: .now),
        ])
        let joined = state.notifications.filter { $0.symbol == AppState.joinedSymbol }
        #expect(joined.count == 1)
        #expect(joined.first?.title == "Asha and 1 other joined \(event.title)")
        #expect(joined.first?.isNew == true)
        // Sample notifications about gatherings that aren't on the server are gone.
        #expect(!state.notifications.contains { $0.title.contains("Clay & create") || $0.title == "New gathering near you" })
    }

    @Test func faqsWithoutAnIDStillLoad() throws {
        let json = Data(#"[{"question":"What to bring?","answer":"Water"}]"#.utf8)
        let faqs = try JSONDecoder().decode([EventFAQ].self, from: json)
        #expect(faqs.first?.answer == "Water")
    }
}
