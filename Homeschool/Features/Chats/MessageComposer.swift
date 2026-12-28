import PhotosUI
import SwiftUI

/// The bar under a chat: write a message, attach a photo or record a voice message.
struct MessageComposer: View {
    let thread: ChatThread
    /// True while the parent is typing. The chat then scrolls to its last message.
    let isWriting: FocusState<Bool>.Binding

    @Environment(AppState.self) private var state
    @Environment(\.openURL) private var openURL
    @State private var draft = ""
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var recorder = VoiceRecorder()
    @State private var isMicrophoneOff = false

    var body: some View {
        Group {
            if thread.isBlocked {
                unblockButton
            } else {
                Group {
                    if recorder.isRecording { recordingBar } else { messageBar }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Theme.background)
            }
        }
        .alert("Microphone is off", isPresented: $isMicrophoneOff) {
            Button("Open Settings") { openURL(AppInfo.settingsURL) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow microphone access in Settings to send voice messages.")
        }
    }

    private var unblockButton: some View {
        Button { state.chats.toggleBlock(thread.id) } label: {
            Text("You blocked \(thread.title). Tap to unblock.")
                .scaledFont(15, weight: .medium, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Theme.field)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Writing

    private var messageBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            PhotosPicker(selection: $pickedPhoto, matching: .images) {
                roundIcon("plus", size: 18, background: Theme.field)
            }
            .accessibilityLabel("Attach a photo")
            .onChange(of: pickedPhoto) { _, photo in send(photo) }

            TextField("Message", text: $draft, axis: .vertical)
                .lineLimit(1...5)
                .scaledFont(17, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
                .focused(isWriting)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(minHeight: 42)
                .background(Theme.field, in: .rect(cornerRadius: 21))

            if draft.isBlank { recordButton } else { sendButton("Send", action: sendDraft) }
        }
    }

    private var recordButton: some View {
        Button {
            isWriting.wrappedValue = false
            Task { isMicrophoneOff = await !recorder.start() }
        } label: {
            roundIcon("mic.fill", background: Theme.lavender)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Record a voice message")
    }

    private func sendDraft() {
        state.chats.send(text: draft, in: thread.id)
        draft = ""
    }

    private func send(_ photo: PhotosPickerItem?) {
        guard let photo else { return }
        Task {
            defer { pickedPhoto = nil }
            guard let data = try? await photo.loadTransferable(type: Data.self), let image = PickedImage(data: data) else { return }
            state.chats.send(text: "", image: image, in: thread.id)
        }
    }

    // MARK: - Recording

    /// Shown while a voice message is recorded: delete it on the left, send it on the right.
    private var recordingBar: some View {
        HStack(spacing: 10) {
            Button { recorder.cancel() } label: { roundIcon("trash", color: .red, background: Theme.field) }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete recording")

            HStack(spacing: 10) {
                Circle().fill(Color.red).frame(width: 10, height: 10)
                Text(ChatFormat.duration(recorder.elapsed))
                    .scaledFont(17, weight: .medium, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
                    .monospacedDigit()
                Spacer()
                Text("Recording")
                    .scaledFont(14, maxScale: 1.3)
                    .foregroundStyle(Theme.secondary)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 42)
            .background(Theme.field, in: .rect(cornerRadius: 21))

            sendButton("Send voice message", action: sendRecording)
        }
    }

    private func sendRecording() {
        Task {
            guard let recording = await recorder.stop() else { return }
            state.chats.sendVoiceNote(recording.data, duration: recording.duration, in: thread.id)
        }
    }

    // MARK: - Round buttons

    private func sendButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { roundIcon("arrow.up", weight: .bold, color: .white, background: Theme.buttonFill) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
    }

    private func roundIcon(_ symbol: String, size: CGFloat = 17, weight: Font.Weight = .semibold, color: Color = Theme.ink,
                           background: Color) -> some View {
        Image(systemName: symbol)
            .scaledFont(size, weight: weight)
            .foregroundStyle(color)
            .frame(width: 42, height: 42)
            .background(Circle().fill(background))
    }
}
