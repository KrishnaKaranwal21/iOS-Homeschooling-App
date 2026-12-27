import Foundation

/// Chats with real parents: moving them to the server, and taking over what the server has.
extension ChatStore {
    // MARK: - Moving chats to the server

    /// Chats made on this phone with parents who are now connections become server chats, so new messages reach them.
    func adopt(connections parents: [Parent]) {
        for parent in parents where !threads.contains(where: { !$0.isGroup && $0.partnerID == parent.id }) {
            _ = linkLocalChat(to: parent)
        }
    }

    /// Links a chat that is only on this phone to the real parent of the same name. Returns nil when there is none.
    func linkLocalChat(to parent: Parent) -> ChatThread.ID? {
        guard let chat = threads.first(where: { $0.isOnlyOnThisPhone && $0.title == parent.name }) else { return nil }
        update(chat.id) { $0.partnerID = parent.id }
        return chat.id
    }

    /// The chat's id on the server. A one-to-one chat is created there the first time.
    func ensureRemote(_ id: ChatThread.ID) async -> UUID? {
        guard let thread = thread(id) else { return nil }
        if let remoteID = thread.remoteID { return remoteID }
        guard let partnerID = thread.partnerID else { return nil }
        do {
            let remoteID = try await ChatService.startDirectChat(with: partnerID)
            update(id) { $0.remoteID = remoteID }
            return remoteID
        } catch {
            AppLog.failed("Starting the chat", error, in: .chats)
            return nil
        }
    }

    // MARK: - Taking over what the server has

    /// Brings the chats up to date with the server and adds the ones this phone doesn't have. Chats that are only on
    /// this phone stay as they are. Returns the chats with new messages from someone else.
    @discardableResult
    func mergeRemote(_ snapshot: ChatService.Snapshot, me: UUID) -> [ChatThread] {
        var updated = threads
        var withNewMessages: [ChatThread] = []
        for row in snapshot.threads {
            let serverChat = ServerChat(row, in: snapshot, me: me)
            let index = serverChat.index(in: updated)
            let old = index.map { updated[$0] } ?? ChatThread(title: "", isGroup: serverChat.isGroup)
            let merged = serverChat.merged(into: old)
            if let index { updated[index] = merged } else { updated.append(merged) }

            let knownIDs = Set(old.messages.map(\.id))
            if serverChat.unreadMessages.contains(where: { !knownIDs.contains($0.id) }) { withNewMessages.append(merged) }
        }
        threads = updated
        return withNewMessages
    }

    /// Marks the chats with blocked parents, for a block made on another phone or before the app was reinstalled.
    func applyBlocks(_ blockedParents: Set<UUID>) {
        for thread in threads {
            guard let partnerID = thread.partnerID else { continue }
            let isBlocked = blockedParents.contains(partnerID)
            if thread.isBlocked != isBlocked { update(thread.id) { $0.isBlocked = isBlocked } }
        }
    }

    /// Downloads photos and voice messages that are still only on the server: the 40 newest at a time.
    func downloadMedia() async {
        let waiting = threads
            .flatMap { thread in thread.messages.filter { $0.mediaPath != nil }.map { (threadID: thread.id, message: $0) } }
            .sorted { $0.message.date > $1.message.date }
        for (threadID, message) in waiting.prefix(40) {
            guard let path = message.mediaPath, let data = try? await ChatService.downloadMedia(path) else { continue }
            updateMessage(message.id, in: threadID) { message in
                if path.hasSuffix(".m4a") {
                    message.audioData = data
                } else {
                    message.image = PickedImage(data: data)
                }
                message.mediaPath = nil
            }
        }
    }
}
