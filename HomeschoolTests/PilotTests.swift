import Foundation
import XCTest
@testable import Homeschool

/// Phase 6: pilot enrolment, the comparison arms and the anonymised file families send.
@MainActor
final class PilotTests: XCTestCase {
    func testArmsAreBalancedWithinAFamilyAndKept() {
        var generator = SeededRandom(seed: 42)
        var enrollment = PilotEnrollment(joinedOn: PlanFixtures.wednesday)
        let children = (0..<4).map { _ in UUID() }
        for child in children { enrollment.enroll(child, on: PlanFixtures.wednesday, using: &generator) }
        let arms = children.compactMap { enrollment.member(for: $0)?.arm }
        XCTAssertEqual(arms.filter { $0 == .adaptive }.count, 2, "Four children: two of each plan")
        let first = enrollment.member(for: children[0])
        enrollment.enroll(children[0], on: PlanFixtures.nextWednesday, using: &generator)
        XCTAssertEqual(enrollment.member(for: children[0]), first, "Joining again keeps the arm and pilot ID")
        XCTAssertEqual(Set(children.compactMap { enrollment.member(for: $0)?.pilotID }).count, 4, "Every child has their own pilot ID")
        enrollment.remove(children[0])
        XCTAssertNil(enrollment.member(for: children[0]))
    }

    func testStoreJoinsAddsNewChildrenAndLeaves() {
        let store = PilotStore(persists: false)
        let first = UUID(), second = UUID()
        store.includeNewChildren([first])
        XCTAssertNil(store.enrollment, "Nothing happens outside the pilot")
        store.join(childIDs: [first])
        store.includeNewChildren([first, second])
        XCTAssertNotNil(store.enrollment?.member(for: second), "A child added later joins too")
        XCTAssertNotEqual(store.enrollment?.member(for: first)?.arm, store.enrollment?.member(for: second)?.arm,
                          "Two children get one of each plan")
        store.leave()
        XCTAssertNil(store.enrollment)
    }

    func testExportIsAnonymisedAndReadableByTheBackend() throws {
        var child = PlanFixtures.levelC
        child.name = "Aarav Sharma"
        child.interests = ["Cricket"]
        child.birthDate = PlanFixtures.date(2015, 3, 9)
        child.examDate = PlanFixtures.date(2027, 3, 16)
        let outsider = PlanFixtures.grade10
        var generator = SeededRandom(seed: 1)
        var enrollment = PilotEnrollment(joinedOn: PlanFixtures.wednesday)
        enrollment.enroll(child.id, on: PlanFixtures.wednesday, using: &generator)
        let week = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        let events = LearningEvent.changes(from: nil, to: week, childID: child.id, cause: .planner, now: PlanFixtures.wednesday)

        let export = PilotExport.make(children: [child, outsider], enrollment: enrollment,
                                      events: { $0 == child.id ? events : [] }, smartPlanning: true,
                                      askAfterTicking: true, appVersion: "1.0", now: PlanFixtures.wednesday)
        let data = try export.data()
        let text = try XCTUnwrap(String(data: data, encoding: .utf8))
        for secret in ["Aarav", "Sharma", "Cricket", "2015-03", child.id.uuidString, outsider.id.uuidString] {
            expect(!text.contains(secret), "The file does not contain \(secret)")
        }

        // The fields learnook_ml/pilot.py reads.
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["format"] as? String, "learnook-pilot")
        XCTAssertEqual(object["version"] as? Int, 1)
        XCTAssertEqual(object["exportedOn"] as? String, "2026-12-16")
        XCTAssertEqual(object["smartPlanning"] as? Bool, true)
        let children = try XCTUnwrap(object["children"] as? [[String: Any]])
        XCTAssertEqual(children.count, 1, "Only children in the pilot")
        let record = children[0]
        let pilotID = try XCTUnwrap(enrollment.member(for: child.id)?.pilotID.uuidString)
        XCTAssertEqual(record["pilotID"] as? String, pilotID)
        XCTAssertEqual(record["arm"] as? String, enrollment.member(for: child.id)?.arm.rawValue)
        XCTAssertEqual(record["joinedOn"] as? String, "2026-12-16")
        XCTAssertEqual(record["level"] as? String, "Level C")
        XCTAssertEqual(record["daysUntilExam"] as? Int, 90)
        expect((record["subjects"] as? [String])?.contains("Mathematics") == true, "Subjects are listed")
        let logged = try XCTUnwrap(record["events"] as? [[String: Any]])
        XCTAssertEqual(logged.count, events.count)
        expect(logged.allSatisfy { $0["childID"] as? String == pilotID }, "Every event carries the pilot ID")
        expect(logged.allSatisfy { ($0["occurredAt"] as? String)?.contains("T") == true }, "Times keep the log's format")
    }
}

/// The simulation's seeded generator, usable wherever Swift takes a random number generator.
extension SeededRandom: RandomNumberGenerator {}
