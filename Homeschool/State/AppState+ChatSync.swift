import Foundation
import OSLog
import Supabase

private let chatLog = Logger(subsystem: "KK.Homeschool", category: "chats")

/// Chats with real parents on the server: loaded on open and kept live with Supabase Realtime.
extension AppState {
    /// Fetches the server's chats and merges them in; tells the parent about new messages (after the first load).
    func syncChats() async {
        guard let me = AuthService.currentUserID else { return }
        chats.adopt(connections: communityParents.filter { connectedParents.contains($0.id) })
        // Chats with connections that have no server chat yet get one, so the other parent sees them.
        for thread in chats.threads where thread.partnerID != nil && thread.remoteID == nil {
            _ = await chats.ensureRemote(thread.id)
        }
        let snapshot: ChatService.Snapshot
        do {
            snapshot = try await ChatService.load()
        } catch {
            chatLog.error("Loading chats failed: \(String(describing: error), privacy: .public)")
            return
        }
        let firstLoad = liveChats == nil
        let arrived = chats.mergeRemote(snapshot, me: me)
        if let blocked = try? await SafetyService.blocked() { chats.applyBlocks(blocked) }
        await chats.downloadMedia()
        guard !firstLoad else { return }
        for thread in arrived where !thread.isMuted { chats.onIncomingMessage?(thread) }
    }

    /// A live change arrived: refresh Gather, or everything for a connection change. Several changes close together
    /// (a booking updates the gathering and its count) cause one refresh.
    func liveRefresh(community: Bool) async {
        liveRefreshWantsCommunity = liveRefreshWantsCommunity || community
        guard !liveRefreshPending else { return }
        liveRefreshPending = true
        try? await Task.sleep(for: .milliseconds(800))
        let all = liveRefreshWantsCommunity
        liveRefreshPending = false
        liveRefreshWantsCommunity = false
        if all { await syncCommunity() } else { await syncGather() }
    }

    /// Starts listening for new messages and Gather/Community changes (once). Row Level Security means only rows this
    /// parent may read come through.
    func startLiveChats() {
        guard liveChats == nil, let client = Backend.client, AuthService.currentUserID != nil else { return }
        liveChats = Task { [weak self] in
            let channel = client.channel("chat-messages")
            let inserts = channel.postgresChange(InsertAction.self, schema: "public", table: "chat_messages")
            // Gather and Community: gatherings (a booking changes the place count), questions, connection requests.
            let social = client.channel("social")
            let events = social.postgresChange(AnyAction.self, schema: "public", table: "events")
            let questions = social.postgresChange(AnyAction.self, schema: "public", table: "event_questions")
            let connections = social.postgresChange(AnyAction.self, schema: "public", table: "connections")
            let photos = social.postgresChange(InsertAction.self, schema: "public", table: "event_photos")
            do {
                try await channel.subscribeWithError()
                try await social.subscribeWithError()
            } catch {
                chatLog.error("Live updates failed to start: \(String(describing: error), privacy: .public)")
                await self?.stopLiveChats()
                return
            }
            await withTaskGroup(of: Void.self) { group in
                group.addTask { for await _ in inserts { await self?.syncChats() } }
                group.addTask { for await _ in events { await self?.liveRefresh(community: false) } }
                group.addTask { for await _ in questions { await self?.liveRefresh(community: false) } }
                group.addTask { for await _ in connections { await self?.liveRefresh(community: true) } }
                group.addTask { for await _ in photos { await self?.liveRefresh(community: false) } }
            }
            await client.removeChannel(channel)
            await client.removeChannel(social)
        }
    }

    /// Stops listening, on sign-out.
    func stopLiveChats() {
        liveChats?.cancel()
        liveChats = nil
        if let client = Backend.client { Task { await client.removeAllChannels() } }
    }
}
