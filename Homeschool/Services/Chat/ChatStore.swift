import SwiftUI

/// The chats on this phone and the lists above them. Chats with real parents are on the server too.
///
/// The stored properties and saving are here. What can be done with chats is in the `ChatStore+*.swift` files.
@MainActor
@Observable
final class ChatStore {
    // MARK: - Chats

    var threads: [ChatThread] {
        didSet {
            guard !isLoading else { return }
            saveThreads()
            onThreadsChange?()
        }
    }

    /// A chat to open as soon as the Chats tab appears, for example after messaging an event host.
    var pendingOpenID: ChatThread.ID?

    /// Called after every change to the chats, so the Chats widget can follow.
    @ObservationIgnored var onThreadsChange: (() -> Void)?
    /// Called for a chat that got a new message from someone else.
    @ObservationIgnored var onIncomingMessage: ((ChatThread) -> Void)?

    // MARK: - Lists

    /// The lists above the chats, in order. `All` is always first.
    var labels: [ChatLabel] {
        didSet { storedLabels = (try? JSONEncoder().encode(labels)) ?? Data() }
    }

    /// The selected list. Kept here, not in the view, so it survives switching tabs and relaunching.
    var selectedLabelID: String {
        didSet { storedSelectedLabel = selectedLabelID }
    }

    /// The short message at the bottom of the chat list, such as "List was created".
    var toast: ChatToast?

    // MARK: - Saved on this device

    /// True while saved chats are loaded, so they aren't written straight back.
    @ObservationIgnored private var isLoading = true
    /// The account whose chats are shown now. They are saved under this name.
    @ObservationIgnored private var accountKey = AccountStore.noAccountKey

    @ObservationIgnored @AppStorage("chat.labels") private var storedLabels = Data()
    @ObservationIgnored @AppStorage("chat.selectedLabel") private var storedSelectedLabel = ChatLabel.allID
    @ObservationIgnored @AppStorage("chat.tagsByTitle") private var storedTags = Data()
    @ObservationIgnored @AppStorage("chat.favourites") private var storedFavourites = Data()
    /// Whether an account without saved chats starts with the sample ones.
    @ObservationIgnored @AppStorage("chat.seedSamples") private var storedSeedSamples = false

    // MARK: - Loading and saving

    init(account: String? = nil) {
        // Every property needs a value before the saved ones can be read.
        threads = []
        labels = ChatLabel.defaultBar
        selectedLabelID = ChatLabel.allID
        loadLabels()
        loadThreads(account: account)
    }

    /// Loads another account's chats. An account without any starts with the sample chats or with an empty list.
    func reload(withSamples: Bool, account: String? = nil) {
        storedSeedSamples = withSamples
        loadThreads(account: account)
        purgeExpired()
    }

    private func loadThreads(account: String?) {
        accountKey = account ?? AccountStore.contentKey(for: AccountStore.current)
        isLoading = true
        threads = LocalArchive.load([ChatThread].self, category: "chats", account: accountKey)
            ?? (storedSeedSamples ? sampleThreads() : [])
        isLoading = false
        saveThreads()
    }

    private func saveThreads() {
        LocalArchive.save(threads, category: "chats", account: accountKey)
    }

    func deleteSavedChats() {
        isLoading = true
        threads = []
        isLoading = false
        LocalArchive.remove("chats", account: accountKey)
    }

    private func loadLabels() {
        var saved = (try? JSONDecoder().decode([ChatLabel].self, from: storedLabels)) ?? []
        if saved.isEmpty { saved = ChatLabel.defaultBar }
        if !saved.contains(where: { $0.id == ChatLabel.allID }) { saved.insert(.all, at: 0) }
        labels = saved
        let isStillThere = saved.contains { $0.id == storedSelectedLabel }
        selectedLabelID = isStillThere ? storedSelectedLabel : ChatLabel.allID
    }

    /// Remembers which lists each chat is in, by the chat's name, for the next time the sample chats are made.
    func saveTags() {
        var tags: [String: [String]] = [:]
        for thread in threads where !thread.labelIDs.isEmpty { tags[thread.title] = Array(thread.labelIDs) }
        let favourites = threads.filter(\.isFavourite).map(\.title)
        storedTags = (try? JSONEncoder().encode(tags)) ?? Data()
        storedFavourites = (try? JSONEncoder().encode(favourites)) ?? Data()
    }

    /// The sample chats, in the lists the family put them in earlier.
    private func sampleThreads() -> [ChatThread] {
        let tags = (try? JSONDecoder().decode([String: [String]].self, from: storedTags)) ?? [:]
        let favourites = (try? JSONDecoder().decode([String].self, from: storedFavourites)) ?? []
        return SampleChats.conversations().map { thread in
            var tagged = thread
            tagged.labelIDs = Set(tags[thread.title] ?? [])
            tagged.isFavourite = favourites.contains(thread.title)
            return tagged
        }
    }

    // MARK: - Reading and changing chats

    func thread(_ id: ChatThread.ID) -> ChatThread? {
        threads.first { $0.id == id }
    }

    /// Pinned chats first, then the newest.
    var sortedThreads: [ChatThread] {
        threads.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned }
            return $0.lastDate > $1.lastDate
        }
    }

    var lockedThreads: [ChatThread] { sortedThreads.filter(\.isLocked) }

    /// How many chats have something unread (not how many messages). Muted and locked chats aren't counted.
    var unreadChatCount: Int {
        threads.filter { $0.hasUnread && !$0.isMuted && !$0.isLocked }.count
    }

    func update(_ id: ChatThread.ID, _ change: (inout ChatThread) -> Void) {
        guard let index = threads.firstIndex(where: { $0.id == id }) else { return }
        change(&threads[index])
    }

    func updateMessage(_ messageID: ChatMessage.ID, in id: ChatThread.ID, _ change: (inout ChatMessage) -> Void) {
        update(id) { thread in
            guard let index = thread.messages.firstIndex(where: { $0.id == messageID }) else { return }
            change(&thread.messages[index])
        }
    }
}
