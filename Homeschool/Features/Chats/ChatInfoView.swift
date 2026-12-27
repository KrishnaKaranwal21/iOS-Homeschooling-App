import SwiftUI

/// The info page of a chat: photos, starred messages, lock, lists, members, and clearing, blocking or leaving it.
struct ChatInfoView: View {
    let threadID: ChatThread.ID
    let onSearch: () -> Void

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    @State private var showAddMembers = false
    @State private var showLists = false
    @State private var confirmClear = false
    @State private var confirmDelete = false
    @State private var askForReason = false
    @State private var reportSent = false

    private static let reportReasons = ["Harassment or bullying", "Inappropriate messages", "Spam or scam",
                                        "Safety concern about a child", "Something else"]

    private var thread: ChatThread? { state.chats.thread(threadID) }

    var body: some View {
        Group {
            if let thread { page(for: thread) } else { Color.clear }
        }
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .hidesTabBar()
        .onChange(of: thread == nil) { _, isGone in
            if isGone { dismiss() }
        }
        .sheet(isPresented: $showAddMembers) { AddMembersSheet(threadID: threadID) }
        .sheet(isPresented: $showLists) { ThreadLabelsSheet(threadID: threadID) }
    }

    private func page(for thread: ChatThread) -> some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 8) {
                    ChatAvatar(thread: thread, size: 112)
                        .padding(.top, 6)
                    Text(thread.title)
                        .detailTitle()
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                actions(for: thread)
                mediaCard(for: thread)
                messagesCard(for: thread)
                listsCard(for: thread)
                if thread.isGroup { ChatMembersCard(thread: thread) { showAddMembers = true } }
                leaveCard(for: thread)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 18)
            .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
        .confirmationDialog("Clear all messages?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear chat", role: .destructive) { state.chats.clear(threadID) }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog(thread.isGroup ? "Exit this group?" : "Delete this chat?", isPresented: $confirmDelete,
                            titleVisibility: .visible) {
            Button(thread.isGroup ? "Exit group" : "Delete chat", role: .destructive) { state.chats.delete(threadID) }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Why are you reporting \(thread.title)?", isPresented: $askForReason, titleVisibility: .visible) {
            ForEach(Self.reportReasons, id: \.self) { reason in
                Button(reason) { report(thread, for: reason) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The Learnook team will review this parent’s messages and profile. They won’t know who reported them.")
        }
        .alert("Thanks for telling us", isPresented: $reportSent) {
            Button("Block \(thread.title)", role: .destructive) {
                if !thread.isBlocked { state.chats.toggleBlock(threadID) }
            }
            Button("Done", role: .cancel) {}
        } message: {
            Text("We’ll review your report. You can also block them so they can’t message you.")
        }
    }

    // MARK: - Buttons at the top

    private func actions(for thread: ChatThread) -> some View {
        HStack(spacing: 10) {
            // One-to-one chats start from a community profile. It opens in this stack, so Back returns to this page.
            if !thread.isGroup, let parent = state.communityParents.first(where: { $0.name == thread.title }) {
                NavigationLink {
                    ConnectView(parent: parent, hidesConnectBar: true).hidesTabBar()
                } label: {
                    tile("Profile", symbol: "person.crop.circle")
                }
            }
            Button {
                dismiss()
                onSearch()
            } label: {
                tile("Search", symbol: "magnifyingglass")
            }
            Button { state.chats.toggleMute(threadID) } label: {
                tile(thread.isMuted ? "Unmute" : "Mute", symbol: thread.isMuted ? "bell.slash.fill" : "bell")
            }
            Button { state.chats.togglePin(threadID) } label: {
                tile(thread.isPinned ? "Unpin" : "Pin", symbol: thread.isPinned ? "pin.fill" : "pin")
            }
            if thread.isGroup {
                Button { showAddMembers = true } label: { tile("Add", symbol: "person.badge.plus") }
            }
        }
    }

    private func tile(_ title: String, symbol: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .scaledFont(20, weight: .medium)
                .foregroundStyle(Theme.tabSelected)
            Text(title)
                .scaledFont(13, weight: .medium, maxScale: 1.15)
                .foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 66)
        .background(Theme.surface, in: .rect(cornerRadius: 18))
    }

    // MARK: - Photos and messages

    private func mediaCard(for thread: ChatThread) -> some View {
        let messages = thread.mediaMessages
        return ChatInfoCard {
            NavigationLink { MediaGalleryView(threadID: threadID) } label: {
                ChatInfoRow(symbol: "photo.on.rectangle", title: "Media", value: "\(messages.count)")
            }
            if !messages.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(messages.suffix(8)) { message in
                            if let photo = message.image {
                                photo.image
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 84, height: 84)
                                    .clipShape(.rect(cornerRadius: 12))
                                    .accessibilityLabel("Photo")
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 14)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func messagesCard(for thread: ChatThread) -> some View {
        let hidesMedia = Binding(get: { thread.hidesMedia }, set: { state.chats.setHidesMedia($0, for: threadID) })
        let isLocked = Binding(get: { thread.isLocked }, set: { setLock($0, for: thread) })
        let starredCount = thread.starredMessages.count
        return ChatInfoCard {
            Menu {
                Picker("Media visibility", selection: hidesMedia) {
                    Text("Show media").tag(false)
                    Text("Hide media").tag(true)
                }
            } label: {
                ChatInfoRow(symbol: "photo", title: "Media visibility", value: thread.hidesMedia ? "Hidden" : "Shown")
            }
            ChatInfoDivider()
            NavigationLink { StarredMessagesView(threadID: threadID) } label: {
                ChatInfoRow(symbol: "star", title: "Starred messages", value: starredCount == 0 ? nil : "\(starredCount)")
            }
            ChatInfoDivider()
            NavigationLink { DisappearingMessagesView(threadID: threadID) } label: {
                ChatInfoRow(symbol: "timer", title: "Disappearing messages",
                            value: DisappearingMessagesView.title(for: thread.disappearAfter))
            }
            ChatInfoDivider()
            ChatInfoToggle(symbol: "lock", title: "Chat lock", detail: "Lock and hide this chat on this device.", isOn: isLocked)
        }
    }

    /// Turning the lock on asks for Face ID or the passcode first.
    private func setLock(_ isOn: Bool, for thread: ChatThread) {
        guard isOn != thread.isLocked else { return }
        if isOn {
            Task {
                if await ChatAuth.unlock(reason: "Lock this chat") { state.chats.toggleLock(threadID) }
            }
        } else {
            state.chats.toggleLock(threadID)
        }
    }

    // MARK: - Lists

    private func listsCard(for thread: ChatThread) -> some View {
        let isFavourite = Binding(get: { thread.isFavourite }, set: { _ in state.chats.toggleFavourite(threadID) })
        let lists = state.chats.customLabels.filter { thread.labelIDs.contains($0.id) }.map(\.name)
        return ChatInfoCard {
            ChatInfoToggle(symbol: "heart", title: "Add to Favourites", isOn: isFavourite)
            ChatInfoDivider()
            Button { showLists = true } label: {
                ChatInfoRow(symbol: "tag", title: "Lists", value: lists.isEmpty ? "None" : lists.joined(separator: ", "))
            }
        }
    }

    // MARK: - Clearing, blocking, reporting and leaving

    private func leaveCard(for thread: ChatThread) -> some View {
        ChatInfoCard {
            redButton("Clear chat", symbol: "trash") { confirmClear = true }
            ChatInfoDivider()
            if !thread.isGroup {
                Button { state.chats.toggleBlock(threadID) } label: {
                    ChatInfoRow(symbol: "nosign", title: thread.isBlocked ? "Unblock \(thread.title)" : "Block \(thread.title)",
                                showsChevron: false, isDestructive: !thread.isBlocked)
                }
                ChatInfoDivider()
                // Only a real parent, with a profile on the server, can be reported.
                if thread.partnerID != nil {
                    redButton("Report \(thread.title)", symbol: "exclamationmark.bubble") { askForReason = true }
                    ChatInfoDivider()
                }
            }
            redButton(thread.isGroup ? "Exit group" : "Delete chat",
                      symbol: thread.isGroup ? "rectangle.portrait.and.arrow.right" : "xmark.bin") { confirmDelete = true }
        }
    }

    private func redButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { ChatInfoRow(symbol: symbol, title: title, showsChevron: false, isDestructive: true) }
    }

    private func report(_ thread: ChatThread, for reason: String) {
        guard let partnerID = thread.partnerID else { return }
        Task {
            do {
                try await SafetyService.report(.profile, id: partnerID, reason: reason)
                reportSent = true
            } catch {
                AppLog.failed("Reporting a parent", error, in: .safety)
            }
        }
    }
}
