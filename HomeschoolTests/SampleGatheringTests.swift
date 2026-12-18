import Foundation
import XCTest
@testable import Homeschool

/// The sample gatherings moved ten weeks later so Gather isn't empty; what families saved before follows them.
@MainActor
final class SampleGatheringTests: XCTestCase {
    func testSampleGatheringsAreInTheComingWeeks() {
        let starts = MockData.events.map(\.start).sorted()
        let calendar = Calendar.current
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: starts.first!),
                       DateComponents(year: 2026, month: 12, day: 27))
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: starts.last!),
                       DateComponents(year: 2027, month: 2, day: 14))
        for event in MockData.events { expect(event.end > event.start, "\(event.title) ends after it starts") }
    }

    func testEveryOldKeyLeadsToItsGatheringTenWeeksLater() throws {
        XCTAssertEqual(MockData.movedSampleKeys.count, Set(MockData.events.map(\.storageKey)).count)
        for event in MockData.events {
            let old = try XCTUnwrap(MockData.previousSampleKeys[event.storageKey], event.title)
            XCTAssertEqual(MockData.movedSampleKeys[old], event.storageKey)
            let oldStart = try XCTUnwrap(Double(old.split(separator: "|").last.map(String.init) ?? ""))
            XCTAssertEqual(Calendar.current.date(byAdding: .day, value: 70, to: Date(timeIntervalSince1970: oldStart)),
                           event.start, "\(event.title): same weekday, ten weeks later")
        }
    }

    func testSavedCopiesMoveButHostedGatheringsStay() throws {
        let catalogue = MockData.events
        var old = catalogue[0]
        old.start = Calendar.current.date(byAdding: .day, value: -70, to: old.start)!
        old.end = Calendar.current.date(byAdding: .day, value: -70, to: old.end)!
        old.isRegistered = true
        var hosted = catalogue[1]
        hosted.start = Calendar.current.date(byAdding: .day, value: -70, to: hosted.start)!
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
