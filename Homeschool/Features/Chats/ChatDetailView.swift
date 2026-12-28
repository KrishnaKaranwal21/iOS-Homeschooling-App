import SwiftUI

/// One chat: its messages under a heading for each day, the message field, and a menu with search and settings.
struct ChatDetailView: View {
    let threadID: ChatThread.ID

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    @State private var showInfo = false
    @State private var callMode: CallMode?
    @State private var isSearching = false
    @State private var searchText = ""
    @State private var player = VoicePlayer()
    @FocusState private var isWriting: Bool

    /// The empty line under the last message, to scroll to.
    private static let endID = "end"

    private var thread: ChatThread? { state.chats.thread(threadID) }

    var body: some View {
        Group {
            if let thread { page(for: thread) } else { Color.clear }
        }
        .background(Theme.background)
        .hidesTabBar()
        // The chat was deleted on its info page.
        .onChange(of: thread == nil) { _, isGone in
            if isGone { dismiss() }
        }
        .onAppear {
            state.chats.markRead(threadID)
            state.chats.purgeExpired()
        }
    }

    private func page(for thread: ChatThread) -> some View {
        VStack(spacing: 0) {
            if isSearching { searchBar }
            messageList(of: thread)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { MessageComposer(thread: thread, isWriting: $isWriting) }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { titleButton(for: thread) }
            if !thread.isGroup {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { callMode = .video } label: { Image(systemName: "video") }
                        .accessibilityLabel("Video call")
                    Button { callMode = .voice } label: { Image(systemName: "phone") }
                        .accessibilityLabel("Voice call")
                }
            }
            ToolbarItem(placement: .topBarTrailing) { menu(for: thread) }
        }
        .navigationDestination(isPresented: $showInfo) {
            ChatInfoView(threadID: threadID) { isSearching = true }
        }
        .fullScreenCover(item: $callMode) { CallView(thread: thread, mode: $0) }
    }

    // MARK: - Navigation bar

    /// The name at the top. Tapping it opens the chat's info.
    private func titleButton(for thread: ChatThread) -> some View {
        Button { showInfo = true } label: {
            HStack(spacing: 10) {
                ChatAvatar(thread: thread, size: 36)
                Text(thread.title)
                    .scaledFont(17, weight: .bold, maxScale: 1.15)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(thread.title). Chat info")
    }

    private func menu(for thread: ChatThread) -> some View {
        Menu {
            Button(thread.isGroup ? "Group info" : "View info", systemImage: "info.circle") { showInfo = true }
            Button("Search", systemImage: "magnifyingglass") { isSearching = true }
            Button(thread.isMuted ? "Unmute notifications" : "Mute notifications",
                   systemImage: thread.isMuted ? "bell" : "bell.slash") { state.chats.toggleMute(threadID) }
            Button("Clear chat", systemImage: "trash", role: .destructive) { state.chats.clear(threadID) }
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel("More")
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary)
                TextField("Search in chat", text: $searchText)
                    .scaledFont(16, maxScale: 1.3)
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Capsule().fill(Theme.field))

            Button("Cancel") {
                isSearching = false
                searchText = ""
            }
            .foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    // MARK: - Messages

    private func messageList(of thread: ChatThread) -> some View {
        let days = days(of: thread)
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 6) {
                    if thread.messages.isEmpty {
                        emptyChat(thread)
                    } else if days.isEmpty {
                        Text("No messages match “\(searchText)”")
                            .scaledFont(15, maxScale: 1.3)
                            .foregroundStyle(Theme.secondary)
                            .padding(.top, 40)
                    }
                    ForEach(days, id: \.date) { day in
                        heading(for: day.date)
                        ForEach(day.messages) { MessageBubble(message: $0, thread: thread, player: player) }
                    }
                    Color.clear.frame(height: 1).id(Self.endID)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            // A chat opens at its newest message, and goes back there for a new message or when the keyboard opens.
            .defaultScrollAnchor(.bottom)
            .onAppear { proxy.scrollTo(Self.endID, anchor: .bottom) }
            .task {
                // Once more after the first layout, because long chats finish sizing a moment later.
                try? await Task.sleep(for: .milliseconds(120))
                proxy.scrollTo(Self.endID, anchor: .bottom)
            }
            .onChange(of: thread.messages.count) {
                withAnimation(.snappy) { proxy.scrollTo(Self.endID, anchor: .bottom) }
            }
            .onChange(of: isWriting) { _, isWriting in
                guard isWriting else { return }
                withAnimation(.snappy) { proxy.scrollTo(Self.endID, anchor: .bottom) }
            }
        }
    }

    /// The messages of each day, oldest first. While searching, only the ones with the search text.
    private func days(of thread: ChatThread) -> [(date: Date, messages: [ChatMessage])] {
        var messages = thread.messages
        if isSearching && !searchText.isEmpty {
            messages = messages.filter { $0.text.localizedCaseInsensitiveContains(searchText) }
        }
        return Dictionary(grouping: messages) { Calendar.current.startOfDay(for: $0.date) }
            .sorted { $0.key < $1.key }
            .map { ($0.key, $0.value) }
    }

    private func heading(for date: Date) -> some View {
        Text(ChatFormat.dayHeader(date))
            .scaledFont(13, maxScale: 1.2)
            .foregroundStyle(Theme.secondary)
            .padding(.horizontal, 14)
            .frame(height: 28)
            .background(Capsule().fill(Theme.field))
            .padding(.vertical, 8)
    }

    private func emptyChat(_ thread: ChatThread) -> some View {
        VStack(spacing: 8) {
            ChatAvatar(thread: thread, size: 72)
            Text(thread.isGroup ? "Say hello to the group" : "Say hello to \(thread.title)")
                .scaledFont(18, weight: .bold, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
            Text("Messages you send here stay between you and \(thread.isGroup ? "the group" : "them").")
                .scaledFont(14, maxScale: 1.3)
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 60)
        .padding(.horizontal, 30)
    }
}
