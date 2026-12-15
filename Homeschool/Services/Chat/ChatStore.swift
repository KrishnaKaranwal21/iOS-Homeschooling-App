import SwiftUI

@MainActor
@Observable
final class ChatStore {
    var threads: [ChatThread] {
        didSet {
            guard !isRestoring else { return }
            LocalArchive.save(threads, category: "chats", account: archiveAccount)
        }
    }
    @ObservationIgnored private var isRestoring = true
    @ObservationIgnored private var archiveAccount = "local-family"
    @ObservationIgnored var onIncomingMessage: ((ChatThread) -> Void)?

    /// The chips above the chat list, in order. `All` is always first.
    var labels: [ChatLabel] {
        didSet { saveLabels() }
    }

    /// The chip that is selected. Kept here, not in the view, so it survives switching tabs and relaunching.
    var selectedLabelID: String {
        didSet { storedSelectedLabel = selectedLabelID }
    }

    /// Persisted mirrors of the properties above. `@Observable` requires `@ObservationIgnored` on property wrappers,
    /// so the observed properties write into these.
    @ObservationIgnored @AppStorage("chat.labels") private var storedLabels = Data()
    @ObservationIgnored @AppStorage("chat.selectedLabel") private var storedSelectedLabel = ChatLabel.allID
    @ObservationIgnored @AppStorage("chat.tagsByTitle") private var storedTags = Data()
    @ObservationIgnored @AppStorage("chat.favourites") private var storedFavourites = Data()

    init(account: String? = nil) {
        // Every stored property needs a value before `self` (and so `@AppStorage`) can be read.
        threads = []
        labels = ChatLabel.defaultBar
        selectedLabelID = ChatLabel.allID

        var loaded = ChatLabel.defaultBar
        if !storedLabels.isEmpty,
           let saved = try? JSONDecoder().decode([ChatLabel].self, from: storedLabels), !saved.isEmpty {
            loaded = saved
        }
        if !loaded.contains(where: { $0.id == ChatLabel.allID }) { loaded.insert(.all, at: 0) }
        labels = loaded

        let savedSelection = storedSelectedLabel
        selectedLabelID = loaded.contains { $0.id == savedSelection } ? savedSelection : ChatLabel.allID

        archiveAccount = account ?? AccountStore.current.map { AccountStore.normalized($0.email) } ?? "local-family"
        threads = LegacyFixtures.cleaned(LocalArchive.load([ChatThread].self, category: "chats", account: archiveAccount) ?? [])
        isRestoring = false
        LocalArchive.save(threads, category: "chats", account: archiveAccount)
    }

    func reload(account: String? = nil) {
        isRestoring = true
        archiveAccount = account ?? AccountStore.current.map { AccountStore.normalized($0.email) } ?? "local-family"
        threads = LegacyFixtures.cleaned(LocalArchive.load([ChatThread].self, category: "chats", account: archiveAccount)
            ?? [])
        isRestoring = false
        LocalArchive.save(threads, category: "chats", account: archiveAccount)
        purgeExpired()
    }

    func deleteSavedChats() {
        isRestoring = true
        threads = []
        LocalArchive.remove("chats", account: archiveAccount)
        isRestoring = false
    }

    var sortedThreads: [ChatThread] {
        threads.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned }
            return $0.lastDate > $1.lastDate
        }
    }

    /// How many chats have something unread (not how many messages). Muted chats aren't counted.
    var unreadChatCount: Int {
        threads.filter { $0.hasUnread && !$0.isMuted && !$0.isLocked }.count
    }

    /// A chat to open as soon as the Chats tab appears, for example after messaging an event host.
    var pendingOpenID: ChatThread.ID?

    func thread(_ id: ChatThread.ID) -> ChatThread? {
        threads.first { $0.id == id }
    }

    private func update(_ id: ChatThread.ID, _ change: (inout ChatThread) -> Void) {
        guard let index = threads.firstIndex(where: { $0.id == id }) else { return }
        change(&threads[index])
    }

    // MARK: Labels

    var selectedLabel: ChatLabel {
        labels.first { $0.id == selectedLabelID } ?? .all
    }

    func matches(_ thread: ChatThread, label: ChatLabel) -> Bool {
        switch label.id {
        case "all":        return true
        case "unread":     return thread.hasUnread
        case "groups":     return thread.isGroup
        case "direct":     return !thread.isGroup
        case "muted":      return thread.isMuted
        case "favourites": return thread.isFavourite
        default:           return thread.labelIDs.contains(label.id)
        }
    }

    /// Locked chats are left out of every list. They open from "Locked chats".
    func threads(for label: ChatLabel) -> [ChatThread] {
        sortedThreads.filter { !$0.isLocked && matches($0, label: label) }
    }

    var lockedThreads: [ChatThread] { sortedThreads.filter(\.isLocked) }

    /// Built-in labels that are not on the bar right now.
    var removedBuiltIns: [ChatLabel] {
        ChatLabel.builtIns.filter { builtIn in !labels.contains { $0.id == builtIn.id } }
    }

    var customLabels: [ChatLabel] { labels.filter { !$0.isBuiltIn } }

    func select(_ id: String) { selectedLabelID = id }

    func addBuiltIn(_ label: ChatLabel) {
        guard !labels.contains(where: { $0.id == label.id }) else { return }
        labels.append(label)
    }

    @discardableResult
    func addCustomLabel(name: String, colorIndex: Int) -> ChatLabel? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty,
              !labels.contains(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) else { return nil }
        let label = ChatLabel(id: UUID().uuidString, name: trimmed, colorIndex: colorIndex)
        labels.append(label)
        showToast("List was created", actionTitle: "Manage lists")
        return label
    }

    func updateLabel(_ id: String, name: String, colorIndex: Int) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let index = labels.firstIndex(where: { $0.id == id }) else { return }
        labels[index].name = trimmed
        labels[index].colorIndex = colorIndex
    }

    /// Moves a chip one place left (-1) or right (+1). `All` stays first.
    func moveLabel(_ id: String, by offset: Int) {
        guard id != ChatLabel.allID,
              let index = labels.firstIndex(where: { $0.id == id }) else { return }
        let target = index + offset
        guard target >= 1, target < labels.count else { return }
        labels.swapAt(index, target)
    }

    /// Custom labels are deleted and removed from every chat. Built-in ones only leave the bar.
    func removeLabel(_ id: String) {
        guard id != ChatLabel.allID else { return }
        let wasCustom = !(labels.first { $0.id == id }?.isBuiltIn ?? true)
        labels.removeAll { $0.id == id }
        if wasCustom {
            for index in threads.indices { threads[index].labelIDs.remove(id) }
            saveTags()
        }
        if selectedLabelID == id { selectedLabelID = ChatLabel.allID }
    }

    func toggleLabel(_ labelID: String, on threadID: ChatThread.ID) {
        update(threadID) { thread in
            if thread.labelIDs.contains(labelID) { thread.labelIDs.remove(labelID) }
            else { thread.labelIDs.insert(labelID) }
        }
        saveTags()
    }

    func toggleFavourite(_ id: ChatThread.ID) {
        update(id) { $0.isFavourite.toggle() }
        saveTags()
    }

    // MARK: Lists: mute, members and order

    /// True when the list has chats and every one of them is muted.
    func isMuted(_ label: ChatLabel) -> Bool {
        let members = threads(for: label)
        return !members.isEmpty && members.allSatisfy(\.isMuted)
    }

    /// Mutes or unmutes every chat in the list.
    func setMuted(_ muted: Bool, for label: ChatLabel) {
        for thread in threads(for: label) { update(thread.id) { $0.isMuted = muted } }
    }

    /// Puts a chat in a list or takes it out. Favourites and custom lists can be edited this way.
    func setMember(_ isMember: Bool, threadID: ChatThread.ID, label: ChatLabel) {
        switch label.id {
        case ChatLabel.favourites.id:
            update(threadID) { $0.isFavourite = isMember }
        case ChatLabel.allID, "unread", "groups", "direct", "muted":
            return
        default:
            update(threadID) { thread in
                if isMember { thread.labelIDs.insert(label.id) } else { thread.labelIDs.remove(label.id) }
            }
        }
        saveTags()
    }

    /// Saves the order and the set of lists from the "Reorder lists" sheet. `All` always stays first.
    func applyBar(_ ordered: [ChatLabel]) {
        let keep = Set(ordered.map(\.id))
        for label in labels where label.id != ChatLabel.allID && !keep.contains(label.id) {
            removeLabel(label.id)
        }
        labels = [ChatLabel.all] + ordered
    }

    // MARK: Message at the bottom ("List was created")

    var toast: ChatToast?

    func showToast(_ message: String, actionTitle: String? = nil) {
        let item = ChatToast(message: message, actionTitle: actionTitle)
        toast = item
        Task {
            try? await Task.sleep(for: .seconds(4))
            if toast?.id == item.id { toast = nil }
        }
    }

    // MARK: Per-chat settings

    func toggleStar(_ messageID: ChatMessage.ID, in id: ChatThread.ID) {
        update(id) { thread in
            if let index = thread.messages.firstIndex(where: { $0.id == messageID }) {
                thread.messages[index].isStarred.toggle()
            }
        }
    }

    func toggleLock(_ id: ChatThread.ID) { update(id) { $0.isLocked.toggle() } }

    func setHidesMedia(_ hide: Bool, for id: ChatThread.ID) { update(id) { $0.hidesMedia = hide } }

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
        for index in threads.indices {
            guard let interval = threads[index].disappearAfter else { continue }
            let since = threads[index].disappearSince
            threads[index].messages.removeAll {
                $0.date >= since && now.timeIntervalSince($0.date) > interval && !$0.isStarred
            }
        }
    }

    /// What a chat holds, for the "Manage storage" page.
    func storage(for id: ChatThread.ID) -> (photos: Int, voiceNotes: Int, voiceBytes: Int)? {
        guard let thread = thread(id) else { return nil }
        let voice = thread.messages.compactMap(\.audioData)
        return (thread.messages.filter { $0.image != nil }.count, voice.count, voice.reduce(0) { $0 + $1.count })
    }

    /// Removes photos from a chat. Messages that also have text keep the text.
    func clearPhotos(in id: ChatThread.ID) {
        update(id) { thread in
            for index in thread.messages.indices.reversed() where thread.messages[index].image != nil {
                if thread.messages[index].text.isEmpty && thread.messages[index].audioData == nil {
                    thread.messages.remove(at: index)
                } else {
                    thread.messages[index].image = nil
                }
            }
        }
    }

    func clearVoiceNotes(in id: ChatThread.ID) {
        update(id) { thread in
            thread.messages.removeAll { $0.audioData != nil && $0.text.isEmpty && $0.image == nil }
        }
    }

    private func saveLabels() {
        storedLabels = (try? JSONEncoder().encode(labels)) ?? Data()
    }

    private func saveTags() {
        var tags: [String: [String]] = [:]
        for thread in threads where !thread.labelIDs.isEmpty { tags[thread.title] = Array(thread.labelIDs) }
        storedTags = (try? JSONEncoder().encode(tags)) ?? Data()
        storedFavourites = (try? JSONEncoder().encode(threads.filter(\.isFavourite).map(\.title))) ?? Data()
    }

    /// Sends the same message to every chat under a label, one by one. Blocked chats are skipped.
    @discardableResult
    func broadcast(_ text: String, to labelID: String) -> (sent: Int, skipped: Int) {
        guard let label = labels.first(where: { $0.id == labelID }) else { return (0, 0) }
        var sent = 0, skipped = 0
        for thread in threads(for: label) {
            if thread.isBlocked { skipped += 1 } else {
                send(text: text, in: thread.id)
                sent += 1
            }
        }
        return (sent, skipped)
    }

    // MARK: Reading

    func markRead(_ id: ChatThread.ID) {
        update(id) { $0.unreadCount = 0; $0.markedUnread = false }
    }

    func markUnread(_ id: ChatThread.ID) {
        update(id) { $0.markedUnread = true }
    }

    // MARK: Settings

    func toggleMute(_ id: ChatThread.ID) { update(id) { $0.isMuted.toggle() } }
    func togglePin(_ id: ChatThread.ID) { update(id) { $0.isPinned.toggle() } }
    func toggleBlock(_ id: ChatThread.ID) { update(id) { $0.isBlocked.toggle() } }
    func clear(_ id: ChatThread.ID) { update(id) { $0.messages = []; $0.unreadCount = 0; $0.markedUnread = false } }

    func delete(_ id: ChatThread.ID) {
        threads.removeAll { $0.id == id }
    }

    func deleteMessage(_ messageID: ChatMessage.ID, in id: ChatThread.ID) {
        update(id) { $0.messages.removeAll { $0.id == messageID } }
    }

    // MARK: Sending

    func send(text: String, image: PickedImage? = nil, in id: ChatThread.ID) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || image != nil else { return }
        deliver(ChatMessage(text: trimmed, date: .now, isMine: true, status: .sent, image: image), in: id)
    }

    func sendVoiceNote(_ data: Data, duration: TimeInterval, in id: ChatThread.ID) {
        deliver(ChatMessage(text: "", date: .now, isMine: true, status: .sent,
                            audioData: data, audioDuration: duration), in: id)
    }

    private func deliver(_ message: ChatMessage, in id: ChatThread.ID) {
        update(id) { $0.messages.append(message) }
    }

    // MARK: Creating chats

    /// Opens the chat with this parent, creating it the first time.
    func startChat(with parent: Parent) -> ChatThread.ID {
        if let existing = threads.first(where: { !$0.isGroup && $0.title == parent.name }) {
            return existing.id
        }
        let thread = ChatThread(title: parent.name, about: parent.role)
        threads.append(thread)
        return thread.id
    }

    /// Opens the chat with an event host, creating it the first time.
    func startChat(withHost name: String, role: String) -> ChatThread.ID {
        if let existing = threads.first(where: { !$0.isGroup && $0.title == name }) { return existing.id }
        let thread = ChatThread(title: name, about: role)
        threads.append(thread)
        return thread.id
    }

    func createGroup(title: String, members: [String]) -> ChatThread.ID {
        let thread = ChatThread(title: title, isGroup: true, members: members)
        threads.append(thread)
        return thread.id
    }

    func addMembers(_ names: [String], to id: ChatThread.ID) {
        update(id) { thread in
            for name in names where !thread.members.contains(name) { thread.members.append(name) }
        }
    }

    func removeMember(_ name: String, from id: ChatThread.ID) {
        update(id) { $0.members.removeAll { $0 == name } }
    }
}
