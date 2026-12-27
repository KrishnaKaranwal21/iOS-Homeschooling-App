import SwiftUI

// MARK: - ChatsSheet

/// The sheets that open from the chat list.
enum ChatsSheet: Hashable, Identifiable {
    case newChat, lockedChats, newList, reorderLists
    case sendToAll(in: ChatLabel)
    case lists(of: ChatThread.ID)
    var id: Self { self }
}

// MARK: - ChatsListView

/// The Chats tab: a search field, the lists as filters, and the chats. Swipe or hold a chat for more.
struct ChatsListView: View {
    @Environment(AppState.self) private var state

    @State private var searchText = ""
    @State private var sheet: ChatsSheet?
    /// The chat that is open, and the page of a list that is open.
    @State private var openChatID: ChatThread.ID?
    @State private var openListID: String?
    @State private var chatToDelete: ChatThread.ID?
    @State private var confirmDelete = false

    private var selectedList: ChatLabel { state.chats.selectedLabel }

    /// The chats in the selected list that match the search.
    private var visibleChats: [ChatThread] {
        let chats = state.chats.threads(for: selectedList)
        guard !searchText.isEmpty else { return chats }
        return chats.filter { chat in
            chat.title.localizedCaseInsensitiveContains(searchText)
                || chat.messages.contains { $0.text.localizedCaseInsensitiveContains(searchText) }
        }
    }

    var body: some View {
        let chats = visibleChats
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                header
                searchField
                ChatFilterBar(sheet: $sheet, openListID: $openListID)
            }
            .padding(.horizontal, TabPageLayout.horizontalInset)
            .padding(.top, TabPageLayout.topInset)
            .padding(.bottom, 8)

            if !selectedList.isBuiltIn && !chats.isEmpty { sendToAllRow(count: chats.count) }
            if selectedList.id == ChatLabel.allID && searchText.isEmpty { lockedChatsRow }
            if chats.isEmpty { emptyPage } else { list(of: chats) }
        }
        .background(Theme.background)
        .toolbar(.hidden, for: .navigationBar)
        // Chats with real parents come from the server. Pulling down checks again.
        .task { await state.syncChats() }
        .refreshable { await state.syncChats() }
        .navigationDestination(item: $openChatID) { ChatDetailView(threadID: $0) }
        .navigationDestination(item: $openListID) { ManageListView(labelID: $0) }
        .overlay(alignment: .bottom) { toast }
        .animation(.snappy, value: state.chats.toast)
        .onAppear {
            openRequestedChat()
            state.chats.purgeExpired()
        }
        .onChange(of: state.chats.pendingOpenID) { openRequestedChat() }
        .sheet(item: $sheet) { content(of: $0) }
        .confirmationDialog("Delete this chat?", isPresented: $confirmDelete, titleVisibility: .visible,
                            presenting: chatToDelete) { id in
            Button("Delete chat", role: .destructive) { state.chats.delete(id) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The messages will be removed from this device.")
        }
    }

    @ViewBuilder
    private func content(of sheet: ChatsSheet) -> some View {
        switch sheet {
        case .newChat: NewChatSheet(onOpen: openFromSheet)
        case .lockedChats: LockedChatsView(onOpen: openFromSheet)
        case .newList: LabelEditorSheet(editing: nil)
        case .reorderLists: ReorderListsSheet()
        case .sendToAll(let list): BroadcastSheet(label: list)
        case .lists(let chatID): ThreadLabelsSheet(threadID: chatID)
        }
    }

    // MARK: - Opening a chat

    /// Closes the sheet first, then opens the chat that was chosen in it.
    private func openFromSheet(_ id: ChatThread.ID) {
        sheet = nil
        open(id, after: .milliseconds(350))
    }

    /// Opens a chat that another screen asked for, such as "Message host".
    private func openRequestedChat() {
        guard let id = state.chats.pendingOpenID else { return }
        state.chats.pendingOpenID = nil
        open(id, after: .milliseconds(300))
    }

    private func open(_ id: ChatThread.ID, after delay: Duration) {
        Task {
            try? await Task.sleep(for: delay)
            openChatID = id
        }
    }

    // MARK: - Top of the page

    private var header: some View {
        TabPageHeader(title: "Chats") {
            Button { sheet = .newChat } label: {
                Text("New chat")
                    .scaledFont(15, weight: .semibold, maxScale: 1.2)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 18)
                    .frame(height: 40)
                    .background(Capsule().fill(Theme.lavenderLight))
            }
            .buttonStyle(.plain)
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.secondary)
            TextField("Search chats", text: $searchText)
                .scaledFont(16, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
                .submitLabel(.search)
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.dotInactive)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 46)
        .background(Capsule().fill(Theme.field))
    }

    /// Above the chats of a list the parent made: how many there are, and one message for all of them.
    private func sendToAllRow(count: Int) -> some View {
        HStack(spacing: 10) {
            Text("\(count) \(count == 1 ? "chat" : "chats") in \(selectedList.name)")
                .scaledFont(14, weight: .medium, maxScale: 1.2)
                .foregroundStyle(Theme.secondary)
            Spacer()
            Button { sheet = .sendToAll(in: selectedList) } label: {
                Label("Send to all", systemImage: "paperplane.fill")
                    .scaledFont(13, weight: .semibold, maxScale: 1.15)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(Capsule().fill(Theme.lavenderLight))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 6)
    }

    /// Chats with "Chat lock" are kept out of the list. They open after unlocking the phone.
    @ViewBuilder
    private var lockedChatsRow: some View {
        let count = state.chats.lockedThreads.count
        if count > 0 {
            Button(action: openLockedChats) {
                HStack(spacing: 14) {
                    RoundRowIcon(symbol: "lock.fill")
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Locked chats")
                            .scaledFont(17, weight: .semibold, maxScale: 1.25)
                            .foregroundStyle(Theme.ink)
                        Text(count == 1 ? "1 chat" : "\(count) chats")
                            .scaledFont(14, maxScale: 1.25)
                            .foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").accessibilityHidden(true)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.dotInactive)
                }
                .padding(.horizontal, 18)
                .frame(minHeight: 64)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    private func openLockedChats() {
        Task {
            if await ChatAuth.unlock(reason: "Open your locked chats") { sheet = .lockedChats }
        }
    }

    // MARK: - The chats

    private func list(of chats: [ChatThread]) -> some View {
        List(chats) { chat in
            Button { openChatID = chat.id } label: { ChatRow(thread: chat) }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Opens the conversation")
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 18, bottom: 0, trailing: 18))
                .listRowSeparatorTint(Theme.ink.opacity(0.07))
                .alignmentGuide(.listRowSeparatorLeading) { _ in 74 }
                .swipeActions(edge: .leading) { leadingActions(for: chat) }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) { trailingActions(for: chat) }
                .contextMenu { menu(for: chat) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .safeAreaInset(edge: .bottom, spacing: 0) { manageButton }
    }

    @ViewBuilder
    private func leadingActions(for chat: ChatThread) -> some View {
        Group {
            if chat.hasUnread {
                Button("Read", systemImage: "envelope.open") { state.chats.markRead(chat.id) }
            } else {
                Button("Unread", systemImage: "envelope.badge") { state.chats.markUnread(chat.id) }
            }
        }
        .tint(Theme.tabSelected)
        Button(chat.isPinned ? "Unpin" : "Pin", systemImage: chat.isPinned ? "pin.slash" : "pin") {
            state.chats.togglePin(chat.id)
        }
        .tint(Theme.tabIconInactive)
    }

    @ViewBuilder
    private func trailingActions(for chat: ChatThread) -> some View {
        Button("Delete", systemImage: "trash", role: .destructive) { askToDelete(chat) }
        Button(chat.isMuted ? "Unmute" : "Mute", systemImage: chat.isMuted ? "bell" : "bell.slash") {
            state.chats.toggleMute(chat.id)
        }
        .tint(Theme.systemGray)
    }

    @ViewBuilder
    private func menu(for chat: ChatThread) -> some View {
        Button("Lists…", systemImage: "tag") { sheet = .lists(of: chat.id) }
        Button(chat.isFavourite ? "Remove from favourites" : "Add to favourites",
               systemImage: chat.isFavourite ? "star.slash" : "star") { state.chats.toggleFavourite(chat.id) }
        Button(chat.isPinned ? "Unpin chat" : "Pin chat", systemImage: "pin") { state.chats.togglePin(chat.id) }
        Button(chat.isMuted ? "Unmute" : "Mute", systemImage: "bell.slash") { state.chats.toggleMute(chat.id) }
        Button("Mark as unread", systemImage: "envelope.badge") { state.chats.markUnread(chat.id) }
        Button("Delete chat", systemImage: "trash", role: .destructive) { askToDelete(chat) }
    }

    private func askToDelete(_ chat: ChatThread) {
        chatToDelete = chat.id
        confirmDelete = true
    }

    /// "Manage Walks": opens the page of the selected list, to add or remove chats.
    @ViewBuilder
    private var manageButton: some View {
        if selectedList.canBeManaged {
            Button { openListID = selectedList.id } label: {
                Text("Manage \(selectedList.name)")
                    .scaledFont(16, weight: .semibold, maxScale: 1.3)
                    .foregroundStyle(Theme.tabSelected)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var toast: some View {
        if let toast = state.chats.toast {
            ChatToastView(toast: toast) {
                state.chats.toast = nil
                sheet = .reorderLists
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: - Nothing to show

    @ViewBuilder
    private var emptyPage: some View {
        if state.chats.threads.isEmpty {
            ChatsWelcomeCard { sheet = .newChat }
        } else if !searchText.isEmpty {
            emptyMessage("No results for “\(searchText)”", symbol: "magnifyingglass",
                         text: "Try a name or a word from a message.")
        } else {
            emptyMessage("Nothing here yet", symbol: "tray",
                         text: selectedList.isBuiltIn ? "Chats that match this filter will show up here."
                             : "Tap Manage \(selectedList.name) below to add people or groups.")
        }
    }

    private func emptyMessage(_ title: String, symbol: String, text: String) -> some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: symbol)
                .scaledFont(40)
                .foregroundStyle(Theme.tabIconInactive)
            Text(title)
                .sectionTitle()
            Text(text)
                .pageSubtitle()
                .multilineTextAlignment(.center)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) { manageButton }
    }
}

#Preview("Chats") {
    ChatsListView()
        .environment(AppState())
}
