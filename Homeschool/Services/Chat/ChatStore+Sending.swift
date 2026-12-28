import Foundation

/// Starting chats and sending messages.
extension ChatStore {
    // MARK: - Starting a chat

    /// The chat with this parent, made the first time. The chat with a real parent moves to the server with its first
    /// message.
    func startChat(with parent: Parent) -> ChatThread.ID {
        guard AuthService.currentUserID != nil else {
            // The sample parents get new ids at every launch, so their chats are found by name.
            if let existing = threads.first(where: { !$0.isGroup && $0.title == parent.name }) { return existing.id }
            return addThread(ChatThread(title: parent.name, about: parent.role))
        }
        if let existing = threads.first(where: { !$0.isGroup && $0.partnerID == parent.id }) { return existing.id }
        if let linkedID = linkLocalChat(to: parent) { return linkedID }
        return addThread(ChatThread(title: parent.name, about: parent.role, partnerID: parent.id))
    }

    func createGroup(title: String, members: [String]) -> ChatThread.ID {
        addThread(ChatThread(title: title, isGroup: true, members: members))
    }

    private func addThread(_ thread: ChatThread) -> ChatThread.ID {
        threads.append(thread)
        return thread.id
    }

    // MARK: - Sending

    func send(text: String, image: PickedImage? = nil, in id: ChatThread.ID) {
        guard !text.isBlank || image != nil else { return }
        deliver(ChatMessage(text: text.trimmed, date: .now, isMine: true, status: .sent, image: image), in: id)
    }

    func sendVoiceNote(_ data: Data, duration: TimeInterval, in id: ChatThread.ID) {
        deliver(ChatMessage(text: "", date: .now, isMine: true, status: .sent,
                            audioData: data, audioDuration: duration), in: id)
    }

    /// Sends the same message to every chat in a list, one by one. Blocked chats are skipped.
    func broadcast(_ text: String, to labelID: String) {
        guard let label = labels.first(where: { $0.id == labelID }) else { return }
        for thread in threads(for: label) where !thread.isBlocked { send(text: text, in: thread.id) }
    }

    private func deliver(_ message: ChatMessage, in id: ChatThread.ID) {
        update(id) { $0.messages.append(message) }
        if thread(id)?.isWithRealParent == true {
            Task { [weak self] in await self?.sendToServer(message, in: id) }
        } else {
            simulateTicks(for: message.id, in: id)
        }
    }

    /// Sends a message to a real parent. Its tick turns to "delivered" once the server has it.
    private func sendToServer(_ message: ChatMessage, in id: ChatThread.ID) async {
        guard let remoteID = await ensureRemote(id), let me = AuthService.currentUserID else { return }
        do {
            let row = try await serverRow(for: message, threadID: remoteID, senderID: me)
            try await ChatService.send(row)
            updateMessage(message.id, in: id) { $0.status = .delivered }
        } catch {
            AppLog.failed("Sending a message", error, in: .chats)
        }
    }

    /// The message as the server stores it. A photo or voice message is uploaded first, because the row points to it.
    private func serverRow(for message: ChatMessage, threadID: UUID, senderID: UUID) async throws -> ChatService.MessageRow {
        var row = ChatService.MessageRow(id: message.id, threadID: threadID, senderID: senderID, body: message.text,
                                         createdAt: nil)
        if let audio = message.audioData {
            row.kind = "voice"
            row.mediaSeconds = message.audioDuration
            row.mediaPath = try await ChatService.uploadMedia(audio, thread: threadID, message: message.id, isVoice: true)
        } else if let image = message.image {
            row.kind = "photo"
            row.mediaPath = try await ChatService.uploadMedia(image.data, thread: threadID, message: message.id,
                                                              isVoice: false)
        }
        if row.body.isEmpty { row.body = ChatService.placeholders[row.kind] ?? "" }
        return row
    }

    /// In a chat that is only on this phone, the ticks move on by themselves: sent, then delivered, then read.
    private func simulateTicks(for messageID: ChatMessage.ID, in id: ChatThread.ID) {
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(900))
            self?.updateMessage(messageID, in: id) { $0.status = .delivered }
            try? await Task.sleep(for: .milliseconds(1700))
            self?.updateMessage(messageID, in: id) { $0.status = .read }
        }
    }
}
