import SwiftUI

/// One message: who wrote it, its photo, voice message or text, and the time. Hold it to star, copy or delete it.
struct MessageBubble: View {
    let message: ChatMessage
    let thread: ChatThread
    let player: VoicePlayer
    @Environment(AppState.self) private var state

    private var isMine: Bool { message.isMine }

    var body: some View {
        HStack {
            if isMine { Spacer(minLength: 56) }
            VStack(alignment: .leading, spacing: 4) {
                if thread.isGroup, !isMine, let sender = message.sender {
                    Text(sender)
                        .scaledFont(13, weight: .semibold, maxScale: 1.2)
                        .foregroundStyle(Theme.tabSelected)
                }
                if let photo = message.image {
                    if thread.hidesMedia { hiddenPhoto } else { shown(photo) }
                }
                if message.audioData != nil { VoiceBubble(message: message, player: player) }
                if let path = message.mediaPath { loadingBox(isVoice: path.hasSuffix(".m4a")) }
                if !message.text.isEmpty {
                    Text(message.text)
                        .scaledFont(17, maxScale: 1.3)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                timeLine
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(isMine ? Theme.pink : Color(hex: 0xF0F1F4), in: shape)
            .contextMenu { menu }
            if !isMine { Spacer(minLength: 56) }
        }
        .frame(maxWidth: .infinity, alignment: isMine ? .trailing : .leading)
    }

    /// Round, with a sharper corner at the bottom on the side of the person who wrote it.
    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: 22, bottomLeadingRadius: isMine ? 22 : 6,
                               bottomTrailingRadius: isMine ? 6 : 22, topTrailingRadius: 22)
    }

    // MARK: - Photos and voice messages

    private func shown(_ photo: PickedImage) -> some View {
        photo.image
            .resizable()
            .scaledToFill()
            .frame(width: 220, height: 220)
            .clipShape(.rect(cornerRadius: 16))
            .accessibilityLabel("Photo")
    }

    /// Instead of a photo while "Media visibility" is off for this chat.
    private var hiddenPhoto: some View {
        VStack(spacing: 6) {
            Image(systemName: "eye.slash")
            Text("Photo hidden").scaledFont(13, maxScale: 1.2)
        }
        .foregroundStyle(Theme.secondary)
        .frame(width: 220, height: 120)
        .background(Theme.ink.opacity(0.05), in: .rect(cornerRadius: 16))
    }

    /// Shown until a photo or voice message has been downloaded from the server.
    private func loadingBox(isVoice: Bool) -> some View {
        let name = isVoice ? "Voice message" : "Photo"
        return HStack(spacing: 8) {
            ProgressView()
            Text(name).scaledFont(14, maxScale: 1.2)
        }
        .foregroundStyle(Theme.secondary)
        .frame(width: isVoice ? 200 : 220, height: isVoice ? 44 : 160)
        .background(Theme.ink.opacity(0.05), in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name), loading")
    }

    // MARK: - Time and menu

    private var timeLine: some View {
        HStack(spacing: 4) {
            Spacer(minLength: 0)
            if message.isStarred {
                Image(systemName: "star.fill")
                    .scaledFont(10)
                    .foregroundStyle(Theme.secondary)
                    .accessibilityLabel("Starred")
            }
            Text(ChatFormat.clock(message.date))
                .scaledFont(12, maxScale: 1.2)
                .foregroundStyle(Theme.secondary)
            if isMine { ReadTicks(status: message.status) }
        }
    }

    @ViewBuilder
    private var menu: some View {
        Button(message.isStarred ? "Unstar" : "Star", systemImage: message.isStarred ? "star.slash" : "star") {
            state.chats.toggleStar(message.id, in: thread.id)
        }
        if !message.text.isEmpty {
            Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = message.text }
        }
        Button("Delete for me", systemImage: "trash", role: .destructive) {
            state.chats.deleteMessage(message.id, in: thread.id)
        }
    }
}
