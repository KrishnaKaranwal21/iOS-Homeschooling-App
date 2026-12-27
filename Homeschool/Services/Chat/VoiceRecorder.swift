import AVFoundation

/// Records one voice message at a time. The app needs a "Privacy - Microphone Usage Description" in its Info settings.
@MainActor @Observable
final class VoiceRecorder {
    private(set) var isRecording = false
    private(set) var elapsed: TimeInterval = 0

    private var fileURL: URL?
    private var timerTask: Task<Void, Never>?

    /// Asks for permission if needed, then starts. Returns false when the microphone isn't allowed.
    func start() async -> Bool {
        guard await AVAudioApplication.requestRecordPermission() else { return false }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("voice-\(UUID().uuidString).m4a")
        guard (try? await AudioEngine.shared.startRecording(to: url)) == true else { return false }

        fileURL = url
        elapsed = 0
        isRecording = true
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
                guard let self, self.isRecording else { return }
                self.elapsed = await AudioEngine.shared.recordingTime()
            }
        }
        return true
    }

    /// Stops and returns the recording, or nil when it was too short to be useful.
    func stop() async -> (data: Data, duration: TimeInterval)? {
        let url = fileURL
        let duration = await finish()
        defer { if let url { try? FileManager.default.removeItem(at: url) } }
        guard duration >= 0.5, let url, let data = try? Data(contentsOf: url) else { return nil }
        return (data, duration)
    }

    func cancel() {
        let url = fileURL
        Task {
            await finish()
            if let url { try? FileManager.default.removeItem(at: url) }
        }
    }

    @discardableResult
    private func finish() async -> TimeInterval {
        timerTask?.cancel()
        isRecording = false
        elapsed = 0
        fileURL = nil
        return await AudioEngine.shared.stopRecording()
    }
}
