import Foundation
import Testing
@testable import Homeschool

/// Tapping a push notification opens the right place: a chat by its server id, a gathering by its server id.
@MainActor
struct PushLinkTests {
    @Test func aMessageNotificationOpensItsChat() throws {
        let state = AppState()
        let remote = UUID()
        var thread = ChatThread(title: "Asha Patel")
        thread.remoteID = remote
        state.chats.threads.append(thread)
        var opened: AppTab?
        state.openWidgetLink(try #require(URL(string: "learnook://chat/\(remote.uuidString.lowercased())"))) { opened = $0 }
        #expect(opened == .chats)
        #expect(state.chats.pendingOpenID == thread.id)
    }

    @Test func aQuestionNotificationOpensTheGathering() throws {
        let state = AppState()
        let event = try #require(state.events.first)
        var opened: AppTab?
        state.openWidgetLink(try #require(URL(string: "learnook://event/\(event.id.uuidString.lowercased())?questions=1"))) {
            opened = $0
        }
        #expect(opened == .gather)
    }

    @Test func aRequestNotificationOpensCommunity() throws {
        let state = AppState()
        var opened: AppTab?
        state.openWidgetLink(try #require(URL(string: "learnook://community"))) { opened = $0 }
        #expect(opened == .community)
    }

    @Test func deviceTokensAreSentAsHex() {
        #expect(PushService.hex(Data([0x0a, 0xff, 0x00])) == "0aff00")
    }
}
