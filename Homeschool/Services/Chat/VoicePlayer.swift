import SwiftUI

/// Plays one voice message at a time.
@MainActor @Observable
final class VoicePlayer {
    private(set) var playingID: ChatMessage.ID?
    private(set) var progress: Double = 0

    private var timerTask: Task<Void, Never>?

    func toggle(_ message: ChatMessage) {
        if playingID == message.id { stop(); return }
        stop()
        guard let data = message.audioData else { return }
        let id = message.id
        playingID = id
        timerTask = Task { [weak self] in
            // The engine starts playback off the main thread; the bubble shows as playing straight away.
            let started = await AudioEngine.shared.startPlayback(data) {
                Task { @MainActor in
                    if self?.playingID == id { self?.stop() }
                }
            }
            guard started, !Task.isCancelled else {
                if !started { self?.stop() }
                return
            }
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, self.playingID == id else { return }
                self.progress = await AudioEngine.shared.playbackProgress()
            }
        }
    }

    func stop() {
        timerTask?.cancel()
        timerTask = nil
        playingID = nil
        progress = 0
        Task { await AudioEngine.shared.stopPlayback() }
    }
}
