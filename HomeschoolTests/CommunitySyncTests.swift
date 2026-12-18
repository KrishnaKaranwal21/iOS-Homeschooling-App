import Foundation
import XCTest
@testable import Homeschool

/// Server profiles become Community cards, and connection rows become requests, connections and notifications.
@MainActor
final class CommunitySyncTests: XCTestCase {
    private let me = UUID()
    private let asha = UUID()
    private let ravi = UUID()

    private func row(_ id: UUID, _ name: String, place: String, bio: String = "") -> CommunityService.ProfileRow {
        CommunityService.ProfileRow(id: id, displayName: name, bio: bio, lookingFor: ["Playdates"],
                                    interests: ["Art", "Nature"], place: place, city: "Chennai", country: "India",
                                    isDiscoverable: true)
    }

    func testProfilesBecomeCardsWithTheirChildren() throws {
        let children = [CommunityService.ChildRow(parentID: asha, firstName: "Arya", age: 13, level: "Grade 10",
                                                  interests: ["Space"])]
        let parents = AppState.parents(from: [row(asha, "Asha Patel", place: "Potheri", bio: "Art days.\nMore."),
                                              row(ravi, "Ravi Kumar", place: "Mumbai")],
                                       children: children, home: .potheri)
        let card = try XCTUnwrap(parents.first { $0.id == asha })
        XCTAssertEqual(card.role, "Parent to Arya, 13")
        XCTAssertEqual(card.about, "Art days.", "First line of the bio on the card")
        XCTAssertEqual(card.children.map(\.name), ["Arya"])
        expect(PlaceCatalog.matchesCommunity(card, home: .potheri), "Same area counts as near")
        let far = try XCTUnwrap(parents.first { $0.id == ravi })
        XCTAssertEqual(far.role, "Homeschooling parent")
        expect(!PlaceCatalog.matchesCommunity(far, home: .potheri), "Another city is not near")
        XCTAssertEqual(AppState.city(of: .potheri), "Chennai")
    }

    func testConnectionsSplitIntoSentConnectedAndReceived() {
        let state = AppState()
        state.communityParents = AppState.parents(from: [row(asha, "Asha Patel", place: "Potheri"),
                                                         row(ravi, "Ravi Kumar", place: "Potheri")],
                                                  children: [], home: .potheri)
        let other = UUID()
        state.applyConnections([
            .init(requesterID: me, addresseeID: asha, status: "pending", note: ""),
            .init(requesterID: other, addresseeID: me, status: "accepted", note: nil),
            .init(requesterID: ravi, addresseeID: me, status: "pending", note: "Hello from Ravi")
        ], me: me)
        XCTAssertEqual(state.requestedParents, [asha])
        XCTAssertEqual(state.connectedParents, [other])
        let requests = state.notifications.filter { if case .connectionRequest = $0.action { return true }; return false }
        XCTAssertEqual(requests.map(\.action), [.connectionRequest(ravi)], "Only real requests, none from samples")
        XCTAssertEqual(requests.first?.detail, "“Hello from Ravi”")

        // Ravi withdraws: the notification goes on the next refresh.
        state.applyConnections([], me: me)
        expect(!state.notifications.contains { $0.action == .connectionRequest(ravi) }, "Withdrawn request disappears")
    }
}
