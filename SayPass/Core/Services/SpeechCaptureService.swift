import AVFoundation
import Foundation
import Observation
import Speech

public enum SpeechPermissionState: Equatable, Sendable {
    case undetermined
    case authorized
    case microphoneDenied
    case speechDenied
    case unavailable
}

/// Captures live microphone audio, real-time speech transcription via Apple's
/// `SFSpeechRecognizer`, acoustic level bars for `VoiceCadenceWave`, and a local
/// `.caf` recording for optional Friend Circle playback.
@MainActor
@Observable
public final class SpeechCaptureService {
    public private(set) var permissionState: SpeechPermissionState = .undetermined
    public private(set) var isRecording = false
    public private(set) var elapsedSeconds: Int = 0
    public private(set) var liveTranscript: String = ""
    public private(set) var meterLevels: [CGFloat] = Array(repeating: 0.14, count: 28)
    public private(set) var latestClipURL: URL?
    public private(set) var errorMessage: String?

    private var audioEngine: AVAudioEngine?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var elapsedTimer: Timer?
    private var startedAt: Date?
    private var recordingFileURL: URL?

    public init() {
        refreshPermissionState()
    }

    public func refreshPermissionState() {
        let micStatus = AVAudioApplication.shared.recordPermission
        let speechStatus = SFSpeechRecognizer.authorizationStatus()

        switch (micStatus, speechStatus) {
        case (.granted, .authorized):
            permissionState = .authorized
        case (.denied, _):
            permissionState = .microphoneDenied
        case (_, .denied), (_, .restricted):
            permissionState = .speechDenied
        default:
            permissionState = .undetermined
        }
    }

    public func requestPermissions() async -> Bool {
        let micGranted = await AVAudioApplication.requestRecordPermission()
        guard micGranted else {
            permissionState = .microphoneDenied
            errorMessage = "Enable Microphone access in Settings to speak your daily prompt."
            return false
        }

        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }

        switch speechStatus {
        case .authorized:
            permissionState = .authorized
            errorMessage = nil
            return true
        case .denied, .restricted:
            permissionState = .speechDenied
            errorMessage = "Enable Speech Recognition in Settings so SayPass can verify your language."
            return false
        default:
            permissionState = .undetermined
            return false
        }
    }

    public func startRecording(for language: TargetLanguage) async -> Bool {
        errorMessage = nil
        if permissionState != .authorized {
            let granted = await requestPermissions()
            guard granted else { return false }
        }

        stopRecording(discardClip: true)

        let locale = Locale(identifier: language.speechLocaleIdentifier)
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable else {
            permissionState = .unavailable
            errorMessage = "\(language.displayName) speech recognition is temporarily unavailable on this device."
            return false
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let engine = AVAudioEngine()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            if recognizer.supportsOnDeviceRecognition {
                request.requiresOnDeviceRecognition = false
            }

            let inputNode = engine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                errorMessage = "No active microphone input detected. Use Demo Speak in Simulator."
                return false
            }

            let clipURL = Self.makeClipURL(language: language)
            let audioFile = try? AVAudioFile(forWriting: clipURL, settings: format.settings)
            self.recordingFileURL = audioFile != nil ? clipURL : nil

            let tapRecorder = AudioTapBridge(request: request, audioFile: audioFile) { [weak self] level in
                Task { @MainActor [weak self] in
                    self?.pushMeterLevel(level)
                }
            }

            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                tapRecorder.handle(buffer: buffer)
            }

            engine.prepare()
            try engine.start()

            self.audioEngine = engine
            self.recognitionRequest = request
            self.liveTranscript = ""
            self.elapsedSeconds = 0
            self.startedAt = .now
            self.isRecording = true
            self.meterLevels = Array(repeating: 0.14, count: 28)

            self.recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let isFinal = result?.isFinal ?? false
                let errDesc = error?.localizedDescription
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if let text, !text.isEmpty {
                        self.liveTranscript = text
                    }
                    if isFinal || (errDesc != nil && !self.isRecording) {
                        self.recognitionTask = nil
                    }
                }
            }

            elapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, let startedAt = self.startedAt, self.isRecording else { return }
                    self.elapsedSeconds = max(0, Int(Date.now.timeIntervalSince(startedAt)))
                }
            }

            return true
        } catch {
            errorMessage = "Could not start microphone capture: \(error.localizedDescription)"
            stopRecording(discardClip: true)
            return false
        }
    }

    @discardableResult
    public func stopRecording(discardClip: Bool = false) -> (transcript: String, durationSeconds: Int, clipURL: URL?) {
        let finalDuration: Int
        if let startedAt {
            finalDuration = max(elapsedSeconds, Int(Date.now.timeIntervalSince(startedAt)))
        } else {
            finalDuration = elapsedSeconds
        }

        elapsedTimer?.invalidate()
        elapsedTimer = nil
        startedAt = nil
        isRecording = false

        if let engine = audioEngine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        audioEngine = nil

        recognitionRequest?.endAudio()
        recognitionRequest = nil

        recognitionTask?.finish()
        recognitionTask = nil

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

        if discardClip, let url = recordingFileURL {
            try? FileManager.default.removeItem(at: url)
            recordingFileURL = nil
            latestClipURL = nil
        } else {
            latestClipURL = recordingFileURL
        }

        meterLevels = Array(repeating: 0.14, count: 28)
        return (liveTranscript, finalDuration, latestClipURL)
    }

    public func resetSession() {
        stopRecording(discardClip: true)
        liveTranscript = ""
        elapsedSeconds = 0
        errorMessage = nil
    }

    /// Drives live acoustic wave during Simulator Demo Speak playback.
    public func pushSimulatedMeter(level: CGFloat) {
        pushMeterLevel(level)
    }

    public func setDemoTranscript(_ text: String, elapsed: Int) {
        liveTranscript = text
        elapsedSeconds = elapsed
    }

    private func pushMeterLevel(_ level: CGFloat) {
        let clamped = min(max(level, 0.10), 1.0)
        if meterLevels.count >= 28 {
            meterLevels.removeFirst()
        }
        meterLevels.append(clamped)
    }

    private static func makeClipURL(language: TargetLanguage) -> URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let clipsDir = dir.appendingPathComponent("VoiceClips", isDirectory: true)
        try? FileManager.default.createDirectory(at: clipsDir, withIntermediateDirectories: true)
        let stamp = Int(Date.now.timeIntervalSince1970)
        return clipsDir.appendingPathComponent("saypass_\(language.shortCode.lowercased())_\(stamp).caf")
    }
}

/// Nonisolated audio tap helper to satisfy Swift 6 strict concurrency while
/// running on the real-time CoreAudio render thread.
private final class AudioTapBridge: @unchecked Sendable {
    private let request: SFSpeechAudioBufferRecognitionRequest
    private let audioFile: AVAudioFile?
    private let onLevel: @Sendable (CGFloat) -> Void

    init(
        request: SFSpeechAudioBufferRecognitionRequest,
        audioFile: AVAudioFile?,
        onLevel: @escaping @Sendable (CGFloat) -> Void
    ) {
        self.request = request
        self.audioFile = audioFile
        self.onLevel = onLevel
    }

    func handle(buffer: AVAudioPCMBuffer) {
        request.append(buffer)
        if let audioFile {
            try? audioFile.write(from: buffer)
        }

        guard let channelData = buffer.floatChannelData?[0] else { return }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return }

        var sum: Float = 0
        for i in 0..<frameLength {
            let sample = channelData[i]
            sum += sample * sample
        }
        let rms = sqrt(sum / Float(frameLength))
        let db = 20 * log10(max(rms, 0.000_01))
        let normalized = max(0.10, min(1.0, CGFloat((db + 52) / 42)))
        onLevel(normalized)
    }
}

/// Simple local audio clip playback manager for replaying your own pass or a friend's shared clip.
@MainActor
@Observable
public final class VoiceClipPlayer: NSObject, AVAudioPlayerDelegate {
    public private(set) var playingIdentifier: String?
    public private(set) var progress: Double = 0

    private var player: AVAudioPlayer?
    private var progressTimer: Timer?
    private var simulatedTask: Task<Void, Never>?

    public func togglePlay(id: String, url: URL?, simulatedDuration: Int = 18) {
        if playingIdentifier == id {
            stop()
            return
        }
        stop()

        if let url, FileManager.default.fileExists(atPath: url.path) {
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, mode: .spokenAudio)
                try session.setActive(true)
                let audioPlayer = try AVAudioPlayer(contentsOf: url)
                audioPlayer.delegate = self
                audioPlayer.play()
                self.player = audioPlayer
                self.playingIdentifier = id
                self.progress = 0

                progressTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self, let p = self.player, p.duration > 0 else { return }
                        self.progress = min(1.0, p.currentTime / p.duration)
                    }
                }
                return
            } catch {
                stop()
            }
        }

        // Pre-seeded local friend circle clips play a gentle timed acoustic preview.
        playingIdentifier = id
        progress = 0
        let totalSteps = max(20, min(simulatedDuration * 4, 40))
        simulatedTask = Task { @MainActor [weak self] in
            for step in 1...totalSteps {
                if Task.isCancelled { return }
                try? await Task.sleep(for: .milliseconds(125))
                self?.progress = Double(step) / Double(totalSteps)
            }
            self?.stop()
        }
    }

    public func stop() {
        progressTimer?.invalidate()
        progressTimer = nil
        simulatedTask?.cancel()
        simulatedTask = nil
        player?.stop()
        player = nil
        playingIdentifier = nil
        progress = 0
    }

    nonisolated public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.stop()
        }
    }
}
