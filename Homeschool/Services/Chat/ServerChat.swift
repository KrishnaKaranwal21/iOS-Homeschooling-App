import Foundation

/// One chat as the server has it, ready to be merged into the same chat on this phone.
struct ServerChat {
    let id: UUID
    let isGroup: Bool
    let title: String
    /// The other parent, in a one-to-one chat.
    let partnerID: UUID?
    let partnerName: String?
    /// Everyone but the signed-in parent.
    let memberNames: [String]
    let messages: [ChatMessage]
    /// Messages from others since the signed-in parent last read the chat.
    let unreadMessages: [ChatMessage]

    init(_ thread: ChatService.ThreadRow, in snapshot: ChatService.Snapshot, me: UUID) {
        let members = snapshot.members.filter { $0.threadID == thread.id }
        let others = members.filter { $0.memberID != me }
        let partnerID = thread.isGroup ? nil : others.first?.memberID
        id = thread.id
        isGroup = thread.isGroup
        title = thread.title
        self.partnerID = partnerID
        partnerName = partnerID.flatMap { snapshot.names[$0] }
        memberNames = others.compactMap { snapshot.names[$0.memberID] }

        // My message counts as read once everyone else has read up to it.
        let readByAll = others.map(\.lastReadAt).min() ?? .distantPast
        let readByMe = members.first { $0.memberID == me }?.lastReadAt ?? .distantPast
        messages = snapshot.messages.filter { $0.threadID == thread.id }.map { row in
            var message = Self.message(from: row, me: me, readByAll: readByAll)
            if thread.isGroup, !message.isMine { message.sender = snapshot.names[row.senderID] }
            return message
        }
        unreadMessages = messages.filter { !$0.isMine && $0.date > readByMe }
    }

    private static func message(from row: ChatService.MessageRow, me: UUID, readByAll: Date) -> ChatMessage {
        let date = row.createdAt ?? .now
        let isMine = row.senderID == me
        // A photo or voice message that was sent without words shows only the photo or player.
        let text = row.body == ChatService.placeholders[row.kind] ? "" : row.body
        var message = ChatMessage(id: row.id, text: text, date: date, isMine: isMine,
                                  status: isMine && date <= readByAll ? .read : .delivered, senderID: row.senderID)
        if row.kind != "text", let path = row.mediaPath {
            message.mediaPath = path
            message.audioDuration = row.mediaSeconds ?? 0
        }
        return message
    }

    /// Where this chat is on the phone: found by its server id, then by the other parent, and then by name, for a chat
    /// that was started on the phone before chats moved to the server.
    func index(in threads: [ChatThread]) -> Int? {
        if let index = threads.firstIndex(where: { $0.remoteID == id }) { return index }
        if let partnerID, let index = threads.firstIndex(where: { !$0.isGroup && $0.partnerID == partnerID }) { return index }
        guard let partnerName else { return nil }
        return threads.firstIndex { $0.isOnlyOnThisPhone && $0.title == partnerName }
    }

    /// The phone's chat with the server's messages. Messages that are still being sent stay, and so does what only this
    /// phone has: stars, and photos and voice messages that were already downloaded.
    func merged(into chat: ChatThread) -> ChatThread {
        let oldMessages = Dictionary(chat.messages.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let serverIDs = Set(messages.map(\.id))
        let stillSending = chat.messages.filter { $0.isMine && $0.status == .sent && !serverIDs.contains($0.id) }

        var updated = chat
        updated.remoteID = id
        updated.partnerID = partnerID
        updated.title = isGroup ? title : (partnerName ?? chat.title)
        if isGroup { updated.members = memberNames }
        updated.unreadCount = unreadMessages.count
        updated.messages = (messages + stillSending).sorted { $0.date < $1.date }.map { message in
            guard let old = oldMessages[message.id] else { return message }
            return Self.keepingLocalParts(of: old, in: message)
        }
        return updated
    }

    private static func keepingLocalParts(of old: ChatMessage, in message: ChatMessage) -> ChatMessage {
        var updated = message
        updated.isStarred = old.isStarred
        if old.image != nil || old.audioData != nil {
            updated.image = old.image
            updated.audioData = old.audioData
            if old.audioDuration > 0 { updated.audioDuration = old.audioDuration }
            updated.mediaPath = nil     // already here, so nothing to download
        }
        return updated
    }
}
