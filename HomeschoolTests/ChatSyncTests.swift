import Foundation
import XCTest
@testable import Homeschool

/// Server chats merge into the chat list without duplicates or lost messages.
@MainActor
final class ChatSyncTests: XCTestCase {
    private let me = UUID()
    private let asha = UUID()
    private let thread = UUID()

    private func snapshot(_ messages: [ChatService.MessageRow], ashaRead: Date = .distantPast,
                          meRead: Date = .distantPast) -> ChatService.Snapshot {
        var s = ChatService.Snapshot()
        s.threads = [try! JSONDecoder().decode(ChatService.ThreadRow.self, from: Data(
            #"{"id":"\#(thread.uuidString)","title":"","is_group":false}"#.utf8))]
        s.members = [member(me, meRead), member(asha, ashaRead)]
        s.messages = messages
        s.names = [asha: "Asha Patel", me: "Me"]
        return s
    }

    private func member(_ id: UUID, _ read: Date) -> ChatService.MemberRow {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try! decoder.decode(ChatService.MemberRow.self, from: Data(
            #"{"thread_id":"\#(thread.uuidString)","member_id":"\#(id.uuidString)","last_read_at":\#(read.timeIntervalSince1970)}"#.utf8))
    }

    private func message(from sender: UUID, _ text: String, at seconds: TimeInterval) -> ChatService.MessageRow {
        .init(id: UUID(), threadID: thread, senderID: sender, body: text, createdAt: Date(timeIntervalSince1970: seconds))
    }

    func testTheServerChatAdoptsTheOldPhoneChatAndCountsUnread() {
        // Its own storage name, so the test never touches a real family's chats.
        let account = "unit-test-\(UUID().uuidString)"
        let store = ChatStore(account: account)
        defer { LocalArchive.remove("chats", account: account) }
        store.threads = [ChatThread(title: "Asha Patel")]   // made on this phone before chats moved to the server
        let old = store.threads[0].id
        let hello = message(from: asha, "Hello!", at: 100)
        let reply = message(from: me, "Hi Asha", at: 200)
        let arrived = store.mergeRemote(snapshot([hello, reply], ashaRead: Date(timeIntervalSince1970: 250)), me: me)
        XCTAssertEqual(store.threads.count, 1, "No duplicate chat")
        let chat = store.threads[0]
        XCTAssertEqual(chat.id, old)
        XCTAssertEqual(chat.remoteID, thread)
        XCTAssertEqual(chat.partnerID, asha)
        XCTAssertEqual(chat.messages.map(\.text), ["Hello!", "Hi Asha"])
        XCTAssertEqual(chat.messages.map(\.isMine), [false, true])
        XCTAssertEqual(chat.messages.last?.status, .read, "Asha read it")
        XCTAssertEqual(chat.unreadCount, 1)
        XCTAssertEqual(arrived.count, 1)

        // A message still being sent stays; nothing new arrives on a second merge.
        store.threads[0].messages.append(ChatMessage(text: "On my way", date: Date(timeIntervalSince1970: 300),
                                                     isMine: true, status: .sent))
        let again = store.mergeRemote(snapshot([hello, reply], meRead: Date(timeIntervalSince1970: 150)), me: me)
        XCTAssertEqual(store.threads[0].messages.map(\.text), ["Hello!", "Hi Asha", "On my way"])
        XCTAssertEqual(store.threads[0].unreadCount, 0, "Read up to after Asha's message")
        XCTAssertEqual(again.count, 0)
    }
}
