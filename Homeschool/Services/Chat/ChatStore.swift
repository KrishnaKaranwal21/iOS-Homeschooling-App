import SwiftUI

@MainActor
@Observable
final class ChatStore {
    var threads: [ChatThread] {
        didSet {
            guard !isRestoring else { return }
            LocalArchive.save(threads, category: "chats", account: archiveAccount)
            onThreadsChange?()
        }
    }
    /// Lets the app refresh the Chats widget when chats change.
    @ObservationIgnored var onThreadsChange: (() -> Void)?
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
    @ObservationIgnored @AppStorage("chat.seedSamples") private var storedSeedSamples = false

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

        // A new account has no conversations. Sample chats only exist for a returning login.
        archiveAccount = account ?? AccountStore.current.map { AccountStore.normalized($0.email) } ?? "local-family"
        threads = LocalArchive.load([ChatThread].self, category: "chats", account: archiveAccount)
            ?? (storedSeedSamples ? savedSample() : [])
        isRestoring = false
        LocalArchive.save(threads, category: "chats", account: archiveAccount)
    }

    /// Starts from an empty inbox, or from the sample conversations.
    func reload(withSamples: Bool, account: String? = nil) {
        isRestoring = true
        archiveAccount = account ?? AccountStore.current.map { AccountStore.normalized($0.email) } ?? "local-family"
        storedSeedSamples = withSamples
        threads = LocalArchive.load([ChatThread].self, category: "chats", account: archiveAccount)
            ?? (withSamples ? savedSample() : [])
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

    /// Sample chats with the labels and favourites the family saved earlier (matched by name).
    private func savedSample() -> [ChatThread] {
        var sample = ChatStore.sample()
        let tags = (try? JSONDecoder().decode([String: [String]].self, from: storedTags)) ?? [:]
        let favourites = Set((try? JSONDecoder().decode([String].self, from: storedFavourites)) ?? [])
        for index in sample.indices {
            sample[index].labelIDs = Set(tags[sample[index].title] ?? [])
            sample[index].isFavourite = favourites.contains(sample[index].title)
        }
        return sample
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
        if let remote = thread(id)?.remoteID {
            Task { await ChatService.markRead(remote) }
        }
    }

    func markUnread(_ id: ChatThread.ID) {
        update(id) { $0.markedUnread = true }
    }

    // MARK: Settings

    func toggleMute(_ id: ChatThread.ID) { update(id) { $0.isMuted.toggle() } }
    func togglePin(_ id: ChatThread.ID) { update(id) { $0.isPinned.toggle() } }
    func toggleBlock(_ id: ChatThread.ID) {
        update(id) { $0.isBlocked.toggle() }
        // A real parent is blocked on the server too: hidden from each other, and no messages either way.
        guard let thread = threads.first(where: { $0.id == id }), let partner = thread.partnerID,
              AuthService.currentUserID != nil else { return }
        let block = thread.isBlocked
        Task {
            do { if block { try await SafetyService.block(partner) } else { try await SafetyService.unblock(partner) } }
            catch { print("Learnook safety: block failed: \(error)") }
        }
    }

    /// Server blocks shown on this phone's chats (a block made on another phone, or before reinstalling).
    func applyBlocks(_ blocked: Set<UUID>) {
        for index in threads.indices {
            guard let partner = threads[index].partnerID else { continue }
            let isBlocked = blocked.contains(partner)
            if threads[index].isBlocked != isBlocked { threads[index].isBlocked = isBlocked }
        }
    }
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

        // A chat with a real parent goes through the server; the tick turns to delivered once it is saved there.
        if let current = thread(id), current.remoteID != nil || current.partnerID != nil {
            Task { [weak self] in
                guard let self, let remote = await self.ensureRemote(id),
                      let me = AuthService.currentUserID else { return }
                let body = message.text.isEmpty
                    ? (message.audioData != nil ? "🎤 Voice message" : "📷 Photo") : message.text
                do {
                    // Photos and voice messages: the file goes up first, then the message that points to it.
                    var kind = "text", path: String? = nil, seconds: Double? = nil
                    if let audio = message.audioData {
                        kind = "voice"; seconds = message.audioDuration
                        path = try await ChatService.uploadMedia(audio, thread: remote, message: message.id, isVoice: true)
                    } else if let image = message.image {
                        kind = "photo"
                        path = try await ChatService.uploadMedia(image.data, thread: remote, message: message.id, isVoice: false)
                    }
                    try await ChatService.send(.init(id: message.id, threadID: remote, senderID: me, body: body,
                                                     createdAt: nil, kind: kind, mediaPath: path, mediaSeconds: seconds))
                    self.setStatus(.delivered, for: message.id, in: id)
                } catch {
                    print("Learnook chats: sending failed: \(error)")
                }
            }
            return
        }

        // Ticks move on like in any messenger: sent, then delivered, then read.
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(900))
            self?.setStatus(.delivered, for: message.id, in: id)
            try? await Task.sleep(for: .milliseconds(1700))
            self?.setStatus(.read, for: message.id, in: id)
        }
    }

    private func setStatus(_ status: MessageStatus, for messageID: ChatMessage.ID, in id: ChatThread.ID) {
        update(id) { thread in
            if let index = thread.messages.firstIndex(where: { $0.id == messageID }) {
                thread.messages[index].status = status
            }
        }
    }

    // MARK: Creating chats

    /// Opens the chat with this parent, creating it the first time. With a real (server) parent the chat lives on
    /// the server; it is created there on the first message.
    func startChat(with parent: Parent) -> ChatThread.ID {
        let isReal = AuthService.currentUserID != nil
        if let existing = threads.first(where: { !$0.isGroup && (isReal ? $0.partnerID == parent.id : $0.title == parent.name) }) {
            return existing.id
        }
        // A chat made on this phone before it moved to the server: it becomes the server chat.
        if isReal, let old = threads.firstIndex(where: { !$0.isGroup && $0.partnerID == nil && $0.remoteID == nil
                                                         && $0.title == parent.name }) {
            threads[old].partnerID = parent.id
            return threads[old].id
        }
        var thread = ChatThread(title: parent.name, about: parent.role)
        if isReal { thread.partnerID = parent.id }
        threads.append(thread)
        return thread.id
    }

    /// One-to-one chats made on this phone with parents who are now connections become server chats, so new
    /// messages in them reach the other parent.
    func adopt(connections parents: [Parent]) {
        for parent in parents {
            guard !threads.contains(where: { !$0.isGroup && $0.partnerID == parent.id }),
                  let index = threads.firstIndex(where: { !$0.isGroup && $0.partnerID == nil && $0.remoteID == nil
                                                          && $0.title == parent.name }) else { continue }
            threads[index].partnerID = parent.id
        }
    }

    /// The chat's server id, asking the server for the one-to-one chat with the partner the first time.
    func ensureRemote(_ id: ChatThread.ID) async -> UUID? {
        guard let current = thread(id) else { return nil }
        if let remote = current.remoteID { return remote }
        guard let partner = current.partnerID else { return nil }
        let remote: UUID
        do {
            remote = try await ChatService.startDirectChat(with: partner)
        } catch {
            print("Learnook chats: starting the chat failed: \(error)")
            return nil
        }
        update(id) { $0.remoteID = remote }
        return remote
    }

    /// Brings in the server's chats: new chats appear, messages are replaced by the server's copy (keeping any still
    /// being sent), unread counts follow when this parent last read each chat, and ticks turn read when the other
    /// person has. Chats that live only on this phone are untouched. Returns chats that got new incoming messages.
    @discardableResult
    func mergeRemote(_ snapshot: ChatService.Snapshot, me: UUID) -> [ChatThread] {
        var updated = threads
        var arrived: [ChatThread] = []
        for remote in snapshot.threads {
            let members = snapshot.members.filter { $0.threadID == remote.id }
            let others = members.filter { $0.memberID != me }
            let partner = remote.isGroup ? nil : others.first?.memberID
            let myLastRead = members.first { $0.memberID == me }?.lastReadAt ?? .distantPast
            let othersRead = others.map(\.lastReadAt).min() ?? .distantPast
            let messages = snapshot.messages.filter { $0.threadID == remote.id }.map { row -> ChatMessage in
                let date = row.createdAt ?? .now
                let mine = row.senderID == me
                // A photo or voice message without a caption shows only the photo or player.
                let placeholder = (row.kind == "photo" && row.body == "📷 Photo")
                    || (row.kind == "voice" && row.body == "🎤 Voice message")
                var message = ChatMessage(id: row.id, text: placeholder ? "" : row.body, date: date, isMine: mine,
                                          sender: remote.isGroup && !mine ? snapshot.names[row.senderID] : nil,
                                          status: mine && date <= othersRead ? .read : .delivered, senderID: row.senderID)
                if row.kind != "text", let path = row.mediaPath {
                    message.mediaPath = path
                    message.audioDuration = row.mediaSeconds ?? 0
                }
                return message
            }
            let partnerName = partner.flatMap { snapshot.names[$0] }
            let index = updated.firstIndex { $0.remoteID == remote.id }
                ?? partner.flatMap { p in updated.firstIndex { !$0.isGroup && $0.partnerID == p } }
                // A chat started on this phone before chats moved to the server.
                ?? partnerName.flatMap { name in updated.firstIndex {
                    !$0.isGroup && $0.partnerID == nil && $0.remoteID == nil && $0.title == name } }
            var chat = index.map { updated[$0] } ?? ChatThread(title: "", isGroup: remote.isGroup)
            let known = Set(chat.messages.map(\.id))
            let starred = Set(chat.messages.filter(\.isStarred).map(\.id))
            let remoteIDs = Set(messages.map(\.id))
            let pending = chat.messages.filter { $0.isMine && $0.status == .sent && !remoteIDs.contains($0.id) }
            chat.remoteID = remote.id
            chat.partnerID = partner
            chat.title = remote.isGroup ? remote.title : (partnerName ?? chat.title)
            if remote.isGroup { chat.members = others.compactMap { snapshot.names[$0.memberID] } }
            // Photos and voice messages already on this phone are kept, so each file downloads once.
            let media = Dictionary(chat.messages.filter { $0.image != nil || $0.audioData != nil }.map { ($0.id, $0) },
                                   uniquingKeysWith: { first, _ in first })
            chat.messages = (messages + pending).sorted { $0.date < $1.date }.map { message in
                var copy = message
                copy.isStarred = starred.contains(message.id)
                if let local = media[message.id] {
                    copy.image = local.image
                    copy.audioData = local.audioData
                    if local.audioDuration > 0 { copy.audioDuration = local.audioDuration }
                    copy.mediaPath = nil
                }
                return copy
            }
            chat.unreadCount = messages.filter { !$0.isMine && $0.date > myLastRead }.count
            if messages.contains(where: { !$0.isMine && !known.contains($0.id) && $0.date > myLastRead }) {
                arrived.append(chat)
            }
            if let index { updated[index] = chat } else { updated.append(chat) }
        }
        threads = updated
        return arrived
    }

    /// Downloads photos and voice messages that are only on the server yet, newest first.
    func downloadMedia() async {
        let waiting = threads.flatMap { thread in
            thread.messages.filter { $0.mediaPath != nil }.map { (thread.id, $0) }
        }.sorted { $0.1.date > $1.1.date }
        for (threadID, message) in waiting.prefix(40) {
            guard let path = message.mediaPath,
                  let data = try? await ChatService.downloadMedia(path) else { continue }
            update(threadID) { thread in
                guard let index = thread.messages.firstIndex(where: { $0.id == message.id }) else { return }
                if path.hasSuffix(".m4a") { thread.messages[index].audioData = data }
                else { thread.messages[index].image = PickedImage(data: data) }
                thread.messages[index].mediaPath = nil
            }
        }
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

    // MARK: Sample conversations

    private static func at(_ daysAgo: Int, _ hour: Int, _ minute: Int) -> Date {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: calendar.startOfDay(for: .now)) ?? .now
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    private static func sample() -> [ChatThread] {
        func me(_ text: String, _ d: Date, _ status: MessageStatus = .read) -> ChatMessage {
            ChatMessage(text: text, date: d, isMine: true, status: status)
        }
        func them(_ text: String, _ d: Date, from sender: String? = nil) -> ChatMessage {
            ChatMessage(text: text, date: d, isMine: false, sender: sender)
        }

        return [
            ChatThread(title: "Sara Patel", about: "Mum to Arya, 13", messages: [
                me("Hi Sara! I’m Asha. I spotted your profile in the homeschooling community and thought I’d say hello. We’re new here – would love to connect!", at(0, 9, 8)),
                them("Hi Asha! Nice to meet you. Homeschooling can feel quiet sometimes, so it’s great to connect with someone local.", at(0, 9, 10)),
                me("Exactly! We just moved here and I’m still finding our rhythm. Do you have a favorite park or meetup spot nearby?", at(0, 9, 12)),
                them("We love the library on Fridays and the nature walk by the creek on Wednesdays. Both are super chill for kids.", at(0, 9, 14)),
                them("Arya is excited to show Maya her telescope!", at(0, 9, 33)),
                them("Shall we meet by the café at 10?", at(0, 9, 36))
            ], unreadCount: 2),

            ChatThread(title: "Oakwood homeschool circle", isGroup: true,
                       members: ["Emma", "Priya", "Daniel", "Neha", "Kiran"], messages: [
                them("Who’s up for the park on Saturday?", at(0, 9, 2), from: "Priya"),
                them("Count us in!", at(0, 9, 8), from: "Neha"),
                them("Me too. Should we plan a picnic?", at(0, 9, 14), from: "Daniel"),
                them("Yes please, the kids will love it.", at(0, 9, 19), from: "Kiran"),
                them("I’ll bring the picnic blanket!", at(0, 9, 24), from: "Emma")
            ], unreadCount: 5),

            ChatThread(title: "Curious Minds Club", isGroup: true,
                       members: ["Leo", "Mira", "Sam", "Anita"], messages: [
                them("Sharing the photos from Thursday’s session.", at(0, 8, 41), from: "Mira"),
                them("The kids loved the volcano!", at(0, 8, 49), from: "Anita"),
                them("The moon experiment was a hit", at(0, 8, 58), from: "Leo")
            ], unreadCount: 3),

            ChatThread(title: "James Wilson", about: "Dad to Noah, 9", messages: [
                me("Hi James, we have two spots left at the nature walk.", at(0, 8, 5)),
                them("Thanks! Noah can’t wait to join you.", at(0, 8, 12))
            ]),

            ChatThread(title: "Nature explorers", isGroup: true, members: ["Nina", "Rohan", "Kavya"], messages: [
                me("Meeting at the main gate at 9. Bring water!", at(1, 18, 20)),
                them("A little rain won’t stop us 🌿", at(1, 18, 45), from: "Nina")
            ], isMuted: true),

            ChatThread(title: "Amelia Chen", about: "Mum to Ivy, 6", messages: [
                them("Have you read The Wild Robot with Maya yet?", at(1, 17, 10)),
                me("That book is on our list now!", at(1, 17, 30))
            ]),

            ChatThread(title: "The Friday families", isGroup: true, members: ["Sara", "Daniel", "Preeti"], messages: [
                them("Library trip again this Friday?", at(3, 15, 5), from: "Preeti"),
                me("See you all next week!", at(3, 15, 40))
            ])
        ]
    }
}
