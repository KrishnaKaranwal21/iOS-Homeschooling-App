import SwiftUI

enum CallMode: Identifiable {
    case voice, video
    var id: Self { self }
}

/// The call screen. Calls aren't connected to a service yet, so it rings and then says so.
struct CallView: View {
    let thread: ChatThread
    let mode: CallMode

    @Environment(\.dismiss) private var dismiss
    @State private var status = "Calling…"
    @State private var isMuted = false
    @State private var isSpeakerOn = false

    var body: some View {
        ZStack {
            Theme.lavenderPale.ignoresSafeArea()
            VStack(spacing: 12) {
                Spacer()
                ChatAvatar(thread: thread, size: 132)
                Text(thread.title)
                    .detailTitle()
                Text(mode == .video ? "Video call" : "Voice call")
                    .rowDetail()
                Text(status)
                    .scaledFont(17, weight: .medium, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 6)
                Spacer()
                buttons
                    .padding(.bottom, 40)
            }
            .padding(.horizontal, 24)
        }
        .task {
            try? await Task.sleep(for: .seconds(4))
            status = "Calls aren’t available yet"
        }
    }

    private var buttons: some View {
        HStack(spacing: 24) {
            button("Mute", symbol: isMuted ? "mic.slash.fill" : "mic.fill",
                   background: isMuted ? Theme.lavender : Theme.surface) { isMuted.toggle() }
            button("Speaker", symbol: "speaker.wave.2.fill",
                   background: isSpeakerOn ? Theme.lavender : Theme.surface) { isSpeakerOn.toggle() }
            button("End", symbol: "phone.down.fill", size: 22, color: .white, background: .red) { dismiss() }
                .accessibilityLabel("End call")
        }
    }

    private func button(_ title: String, symbol: String, size: CGFloat = 20, color: Color = Theme.ink, background: Color,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .scaledFont(size, weight: .semibold)
                    .foregroundStyle(color)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(background))
                Text(title).caption()
            }
        }
        .buttonStyle(.plain)
    }
}
