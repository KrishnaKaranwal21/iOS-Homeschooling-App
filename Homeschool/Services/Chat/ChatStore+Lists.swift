import Foundation

/// The lists above the chats: the built-in ones, such as Unread and Groups, and the ones the family makes.
extension ChatStore {
    // MARK: - The chats in a list

    var selectedLabel: ChatLabel {
        labels.first { $0.id == selectedLabelID } ?? .all
    }

    func matches(_ thread: ChatThread, label: ChatLabel) -> Bool {
        switch label.id {
        case ChatLabel.all.id: return true
        case ChatLabel.unread.id: return thread.hasUnread
        case ChatLabel.groups.id: return thread.isGroup
        case ChatLabel.direct.id: return !thread.isGroup
        case ChatLabel.muted.id: return thread.isMuted
        case ChatLabel.favourites.id: return thread.isFavourite
        default: return thread.labelIDs.contains(label.id)
        }
    }

    /// Chats with the people the parent blocked.
    var blockedThreads: [ChatThread] { threads.filter(\.isBlocked) }

    /// Locked chats are left out of every list. They open from "Locked chats".
    func threads(for label: ChatLabel) -> [ChatThread] {
        sortedThreads.filter { !$0.isLocked && matches($0, label: label) }
    }

    /// Puts a chat in a list or takes it out. The other built-in lists fill themselves.
    func setMember(_ isMember: Bool, threadID: ChatThread.ID, label: ChatLabel) {
        if label.id == ChatLabel.favourites.id {
            update(threadID) { $0.isFavourite = isMember }
        } else if !label.isBuiltIn {
            update(threadID) { thread in
                if isMember { thread.labelIDs.insert(label.id) } else { thread.labelIDs.remove(label.id) }
            }
        } else {
            return
        }
        saveTags()
    }

    func toggleLabel(_ labelID: String, on threadID: ChatThread.ID) {
        update(threadID) { thread in
            if thread.labelIDs.contains(labelID) {
                thread.labelIDs.remove(labelID)
            } else {
                thread.labelIDs.insert(labelID)
            }
        }
        saveTags()
    }

    func toggleFavourite(_ id: ChatThread.ID) {
        update(id) { $0.isFavourite.toggle() }
        saveTags()
    }

    /// True when the list has chats and every one of them is muted.
    func isMuted(_ label: ChatLabel) -> Bool {
        let members = threads(for: label)
        return !members.isEmpty && members.allSatisfy(\.isMuted)
    }

    func setMuted(_ muted: Bool, for label: ChatLabel) {
        for thread in threads(for: label) { update(thread.id) { $0.isMuted = muted } }
    }

    // MARK: - Editing the lists

    var customLabels: [ChatLabel] { labels.filter { !$0.isBuiltIn } }

    /// Built-in lists that are not shown right now.
    var removedBuiltIns: [ChatLabel] {
        ChatLabel.builtIns.filter { builtIn in !labels.contains { $0.id == builtIn.id } }
    }

    func addBuiltIn(_ label: ChatLabel) {
        guard !labels.contains(where: { $0.id == label.id }) else { return }
        labels.append(label)
    }

    /// Returns nil when the name is empty or already used.
    @discardableResult
    func addCustomLabel(name: String, colorIndex: Int) -> ChatLabel? {
        let isTaken = labels.contains { $0.name.caseInsensitiveCompare(name.trimmed) == .orderedSame }
        guard !name.isBlank, !isTaken else { return nil }
        let label = ChatLabel(id: UUID().uuidString, name: name.trimmed, colorIndex: colorIndex)
        labels.append(label)
        showToast("List was created", actionTitle: "Manage lists")
        return label
    }

    func updateLabel(_ id: String, name: String, colorIndex: Int) {
        guard !name.isBlank, let index = labels.firstIndex(where: { $0.id == id }) else { return }
        labels[index].name = name.trimmed
        labels[index].colorIndex = colorIndex
    }

    /// Deletes a list the family made, also from every chat. A built-in list is only hidden.
    func removeLabel(_ id: String) {
        guard id != ChatLabel.allID else { return }
        let isCustom = customLabels.contains { $0.id == id }
        labels.removeAll { $0.id == id }
        if isCustom {
            for thread in threads where thread.labelIDs.contains(id) { update(thread.id) { $0.labelIDs.remove(id) } }
            saveTags()
        }
        if selectedLabelID == id { selectedLabelID = ChatLabel.allID }
    }

    /// Saves the order and the set of lists from the "Reorder lists" sheet. `All` always stays first.
    func applyBar(_ ordered: [ChatLabel]) {
        let keptIDs = Set(ordered.map(\.id))
        for label in labels where !keptIDs.contains(label.id) { removeLabel(label.id) }
        labels = [ChatLabel.all] + ordered
    }

    /// Shows a short message at the bottom of the chat list for a few seconds.
    func showToast(_ message: String, actionTitle: String? = nil) {
        let newToast = ChatToast(message: message, actionTitle: actionTitle)
        toast = newToast
        Task {
            try? await Task.sleep(for: .seconds(4))
            if toast?.id == newToast.id { toast = nil }
        }
    }
}
