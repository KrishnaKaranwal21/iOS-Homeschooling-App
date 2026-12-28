import Foundation

/// What can be done with one chat: reading, muting, blocking, disappearing messages and deleting.
extension ChatStore {
    // MARK: - Reading

    func markRead(_ id: ChatThread.ID) {
        update(id) { $0.unreadCount = 0; $0.markedUnread = false }
        if let remoteID = thread(id)?.remoteID {
            Task { await ChatService.markRead(remoteID) }
        }
    }

    func markUnread(_ id: ChatThread.ID) { update(id) { $0.markedUnread = true } }

    // MARK: - Settings

    func toggleMute(_ id: ChatThread.ID) { update(id) { $0.isMuted.toggle() } }

    func togglePin(_ id: ChatThread.ID) { update(id) { $0.isPinned.toggle() } }

    func toggleLock(_ id: ChatThread.ID) { update(id) { $0.isLocked.toggle() } }

    func setHidesMedia(_ hide: Bool, for id: ChatThread.ID) { update(id) { $0.hidesMedia = hide } }

    /// Blocks or unblocks. A real parent is also blocked on the server: the two no longer see or message each other.
    func toggleBlock(_ id: ChatThread.ID) {
        update(id) { $0.isBlocked.toggle() }
        guard let thread = thread(id), let partnerID = thread.partnerID, AuthService.currentUserID != nil else { return }
        Task {
            do {
                if thread.isBlocked {
                    try await SafetyService.block(partnerID)
                } else {
                    try await SafetyService.unblock(partnerID)
                }
            } catch {
                AppLog.failed("Blocking", error, in: .safety)
            }
        }
    }

    // MARK: - Disappearing messages

    /// Turns disappearing messages on (`interval` in seconds) or off (`nil`). Only new messages are affected.
    func setDisappearing(_ interval: TimeInterval?, for id: ChatThread.ID) {
        update(id) {
            $0.disappearAfter = interval
            $0.disappearSince = .now
        }
        purgeExpired()
    }

    /// Removes messages that have outlived their chat's disappearing timer. Starred messages stay.
    func purgeExpired(now: Date = .now) {
        for thread in threads {
            guard let interval = thread.disappearAfter else { continue }
            update(thread.id) {
                $0.messages.removeAll { message in
                    let isExpired = now.timeIntervalSince(message.date) > interval
                    return isExpired && message.date >= thread.disappearSince && !message.isStarred
                }
            }
        }
    }

    // MARK: - Messages

    func toggleStar(_ messageID: ChatMessage.ID, in id: ChatThread.ID) {
        updateMessage(messageID, in: id) { $0.isStarred.toggle() }
    }

    func deleteMessage(_ messageID: ChatMessage.ID, in id: ChatThread.ID) {
        update(id) { $0.messages.removeAll { $0.id == messageID } }
    }

    /// Deletes every message but keeps the chat.
    func clear(_ id: ChatThread.ID) {
        update(id) { $0.messages = []; $0.unreadCount = 0; $0.markedUnread = false }
    }

    func delete(_ id: ChatThread.ID) { threads.removeAll { $0.id == id } }

    // MARK: - Group members

    func addMembers(_ names: [String], to id: ChatThread.ID) {
        update(id) { thread in
            for name in names where !thread.members.contains(name) { thread.members.append(name) }
        }
    }

    func removeMember(_ name: String, from id: ChatThread.ID) {
        update(id) { $0.members.removeAll { $0 == name } }
    }
}
