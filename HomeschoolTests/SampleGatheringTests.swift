import Foundation
import XCTest
@testable import Homeschool

/// The sample gatherings moved ten weeks later so Gather isn't empty; what families saved before follows them.
@MainActor
final class SampleGatheringTests: XCTestCase {
    func testSampleGatheringsAreInTheComingWeeks() {
        let starts = MockData.events.map(\.start).sorted()
        XCTAssertEqual(starts.first?.dayKey(), "2026-12-27")
        XCTAssertEqual(starts.last?.dayKey(), "2027-02-14")
        for event in MockData.events { expect(event.end > event.start, "\(event.title) ends after it starts") }
    }

    func testEveryOldKeyLeadsToItsGatheringTenWeeksLater() throws {
        XCTAssertEqual(MockData.movedSampleKeys.count, Set(MockData.events.map(\.storageKey)).count)
        for event in MockData.events {
            let old = try XCTUnwrap(MockData.previousSampleKeys[event.storageKey], event.title)
            XCTAssertEqual(MockData.movedSampleKeys[old], event.storageKey)
            let oldStart = try XCTUnwrap(Double(old.split(separator: "|").last.map(String.init) ?? ""))
            XCTAssertEqual(Date(timeIntervalSince1970: oldStart).adding(days: 70),
                           event.start, "\(event.title): same weekday, ten weeks later")
        }
    }

    func testSavedCopiesMoveButHostedGatheringsStay() throws {
        let catalogue = MockData.events
        var old = catalogue[0]
        old.start = old.start.adding(days: -70)
        old.end = old.end.adding(days: -70)
        old.isRegistered = true
        var hosted = catalogue[1]
        hosted.start = hosted.start.adding(days: -70)
        hosted.isHostedByMe = true
        let moved = AppState.movingPastSamples([old, hosted], catalogue: catalogue)
        XCTAssertEqual(moved[0].start, catalogue[0].start, "A saved sample copy takes the new date")
        XCTAssertEqual(moved[0].end, catalogue[0].end)
        expect(moved[0].isRegistered, "and keeps the family's registration")
        XCTAssertEqual(moved[1].start, hosted.start, "A gathering the family hosted is never moved")

        let bookmarks = AppState.movingSampleKeys([old.storageKey, "Our own picnic|123"])
        XCTAssertEqual(bookmarks, [catalogue[0].storageKey, "Our own picnic|123"], "Saved bookmarks follow")
    }
}
