import Foundation
import Supabase

/// Chats with real parents, and listening for changes on the server while the app is open.
extension AppState {
    /// Merges the server's chats into the ones on this phone, and tells the parent about new messages.
    func syncChats() async {
        guard let me = AuthService.currentUserID else { return }
        chats.adopt(connections: communityParents.filter { connectedParents.contains($0.id) })
        // A chat with a connection that isn't on the server yet is created there, so the other parent sees it too.
        for thread in chats.threads where thread.partnerID != nil && thread.remoteID == nil {
            _ = await chats.ensureRemote(thread.id)
        }
        let snapshot: ChatService.Snapshot
        do {
            snapshot = try await ChatService.load()
        } catch {
            AppLog.failed("Loading chats", error, in: .chats)
            return
        }
        let isFirstLoad = liveUpdates == nil
        let updatedThreads = chats.mergeRemote(snapshot, me: me)
        if let blocked = try? await SafetyService.blocked() { chats.applyBlocks(blocked) }
        await chats.downloadMedia()
        // The first load brings older messages, which are not news.
        guard !isFirstLoad else { return }
        for thread in updatedThreads where !thread.isMuted { chats.onIncomingMessage?(thread) }
    }

    /// Something changed on the server: refreshes Gather, or everything when a connection changed. Waits a moment first,
    /// because one booking causes several changes and they need only one refresh.
    private func refreshSoon(community: Bool) async {
        waitingRefreshIncludesCommunity = waitingRefreshIncludesCommunity || community
        guard !isRefreshWaiting else { return }
        isRefreshWaiting = true
        try? await Task.sleep(for: .milliseconds(800))
        let includesCommunity = waitingRefreshIncludesCommunity
        isRefreshWaiting = false
        waitingRefreshIncludesCommunity = false
        if includesCommunity { await syncCommunity() } else { await syncGather() }
    }

    /// Starts listening for new messages and for changes in Gather and Community. The server only sends rows this parent
    /// may read (Row Level Security).
    func startLiveUpdates() {
        guard liveUpdates == nil, let client = Backend.client, AuthService.currentUserID != nil else { return }
        liveUpdates = Task { [weak self] in
            let chatChannel = client.channel("chat-messages")
            let messages = chatChannel.postgresChange(InsertAction.self, schema: "public", table: "chat_messages")
            let socialChannel = client.channel("social")
            let events = socialChannel.postgresChange(AnyAction.self, schema: "public", table: "events")
            let questions = socialChannel.postgresChange(AnyAction.self, schema: "public", table: "event_questions")
            let connections = socialChannel.postgresChange(AnyAction.self, schema: "public", table: "connections")
            let photos = socialChannel.postgresChange(InsertAction.self, schema: "public", table: "event_photos")
            do {
                try await chatChannel.subscribeWithError()
                try await socialChannel.subscribeWithError()
            } catch {
                AppLog.failed("Starting live updates", error, in: .chats)
                self?.stopLiveUpdates()
                return
            }
            await withTaskGroup(of: Void.self) { group in
                group.addTask { for await _ in messages { await self?.syncChats() } }
                group.addTask { for await _ in events { await self?.refreshSoon(community: false) } }
                group.addTask { for await _ in questions { await self?.refreshSoon(community: false) } }
                group.addTask { for await _ in connections { await self?.refreshSoon(community: true) } }
                group.addTask { for await _ in photos { await self?.refreshSoon(community: false) } }
            }
            await client.removeChannel(chatChannel)
            await client.removeChannel(socialChannel)
        }
    }

    func stopLiveUpdates() {
        liveUpdates?.cancel()
        liveUpdates = nil
        if let client = Backend.client { Task { await client.removeAllChannels() } }
    }
}
