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
}
