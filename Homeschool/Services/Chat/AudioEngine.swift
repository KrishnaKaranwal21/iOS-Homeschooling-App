import AVFoundation

/// Records and plays voice messages. Starting or stopping audio waits for the hardware, which would freeze the screen on
/// the main thread. An actor runs every call in the background, one at a time. `VoiceRecorder` and `VoicePlayer` hold
/// what the screen shows.
actor AudioEngine {
    static let shared = AudioEngine()

    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private var playerDelegate: PlayerDelegate?

    // MARK: - Recording

    /// Starts recording to `url`. Returns false when recording could not begin.
    func startRecording(to url: URL) throws -> Bool {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try session.setActive(true)
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
        ]
        let recorder = try AVAudioRecorder(url: url, settings: settings)
        guard recorder.record() else { return false }
        self.recorder = recorder
        return true
    }

    func recordingTime() -> TimeInterval { recorder?.currentTime ?? 0 }

    /// Stops recording, releases the audio session and returns how long the recording ran.
    func stopRecording() -> TimeInterval {
        let duration = recorder?.currentTime ?? 0
        recorder?.stop()
        recorder = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        return duration
    }

    // MARK: - Playback

    /// Starts playing `data`. `onFinish` is called when it reaches the end. Returns false when it could not play.
    func startPlayback(_ data: Data, onFinish: @escaping @Sendable () -> Void) -> Bool {
        stopPlayback()
        guard let player = try? AVAudioPlayer(data: data) else { return false }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback)
        try? session.setActive(true)
        let delegate = PlayerDelegate(onFinish: onFinish)
        player.delegate = delegate
        guard player.play() else { return false }
        self.player = player
        playerDelegate = delegate
        return true
    }

    /// How far playback has got, from 0 to 1.
    func playbackProgress() -> Double {
        guard let player, player.duration > 0 else { return 0 }
        return player.currentTime / player.duration
    }

    func stopPlayback() {
        player?.stop()
        player = nil
        playerDelegate = nil
    }
}

/// Tells the engine when a voice message has finished playing. It is `nonisolated` because the project puts every type on
/// the main actor by default, and the engine makes this one on its own actor.
private nonisolated final class PlayerDelegate: NSObject, AVAudioPlayerDelegate, @unchecked Sendable {
    let onFinish: @Sendable () -> Void
    init(onFinish: @escaping @Sendable () -> Void) { self.onFinish = onFinish }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) { onFinish() }
}
