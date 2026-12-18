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
        guard !firstLoad else { return }
        for thread in arrived where !thread.isMuted { chats.onIncomingMessage?(thread) }
    }

    /// Starts listening for new messages (once). Row Level Security means only this parent's chats come through.
    func startLiveChats() {
        guard liveChats == nil, let client = Backend.client, AuthService.currentUserID != nil else { return }
        liveChats = Task { [weak self] in
            let channel = client.channel("chat-messages")
            let inserts = channel.postgresChange(InsertAction.self, schema: "public", table: "chat_messages")
            await channel.subscribe()
            for await _ in inserts {
                await self?.syncChats()
            }
        }
    }

    /// Stops listening, on sign-out.
    func stopLiveChats() {
        liveChats?.cancel()
        liveChats = nil
    }
}
