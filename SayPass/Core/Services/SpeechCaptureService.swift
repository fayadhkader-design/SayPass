import AVFoundation
import Foundation
import Observation
import os
import Speech

public enum SpeechPermissionState: Equatable, Sendable {
    case undetermined
    case authorized
    case microphoneDenied
    case speechDenied
    case unavailable
}

/// Captures live microphone audio, real-time speech transcription via Apple's
/// `SFSpeechRecognizer`, acoustic level bars for `VoiceCadenceWave`, and an optional
/// local `.caf` recording for Friend Circle playback.
///
/// Swift 6 concurrency guarantee: all Objective-C callbacks that execute off the main
/// thread (`SFSpeechRecognizer.requestAuthorization`, `AVAudioInputNode.installTap`,
/// `SFSpeechRecognizer.recognitionTask`) are constructed in `nonisolated` contexts so
/// Swift 6 never injects a `@MainActor` runtime executor assertion (`EXC_BREAKPOINT`).
@MainActor
@Observable
public final class SpeechCaptureService {
    public private(set) var permissionState: SpeechPermissionState = .undetermined
    public private(set) var isRecording = false
    public private(set) var isStarting = false
    public private(set) var elapsedSeconds: Int = 0
    public private(set) var activeSpeakingSeconds: Double = 0
    public private(set) var isActivelySpeaking = false
    public private(set) var hasDetectedSpeech = false
    public private(set) var liveTranscript: String = ""
    public private(set) var meterLevels: [CGFloat] = Array(repeating: 0.14, count: 28)
    public private(set) var latestClipURL: URL?
    public private(set) var errorMessage: String?

    private var audioEngine: AVAudioEngine?
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var tapBridge: AudioTapBridge?
    private var elapsedTimer: Timer?
    private var recordingFileURL: URL?
    private var isAudioSessionActive = false
    private var activeSessionID = UUID()
    private var lastVoiceActivityAt: Date?
    private var lastTranscriptGrowthAt: Date?
    private var lastTranscriptCharCount: Int = 0
    private var interruptionObserver: NSObjectProtocol?
    private var configChangeObserver: NSObjectProtocol?

    public init() {
        refreshPermissionState()
        registerAudioNotifications()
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

        let speechStatus = await Self.requestSpeechAuthorizationNonisolated()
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

    public func startRecording(for language: TargetLanguage, saveClip: Bool = true) async -> Bool {
        guard !isStarting else { return false }
        isStarting = true
        defer { isStarting = false }

        errorMessage = nil
        refreshPermissionState()
        if permissionState != .authorized {
            let granted = await requestPermissions()
            guard granted else { return false }
        }

        if Task.isCancelled { return false }

        stopRecording(discardClip: true)

        let locale = Locale(identifier: language.speechLocaleIdentifier)
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable else {
            permissionState = .unavailable
            errorMessage = "\(language.displayName) speech recognition is temporarily unavailable on this device."
            return false
        }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP]
            )
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            isAudioSessionActive = true
        } catch {
            errorMessage = "Could not activate microphone audio session."
            return false
        }

        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let inputFormat = inputNode.inputFormat(forBus: 0)
        let outputFormat = inputNode.outputFormat(forBus: 0)

        guard inputFormat.sampleRate > 0,
              inputFormat.channelCount > 0,
              outputFormat.sampleRate > 0,
              outputFormat.channelCount > 0
        else {
            deactivateAudioSessionIfNeeded()
            errorMessage = "No active microphone input detected."
            return false
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = false
        }

        let sessionID = UUID()
        self.activeSessionID = sessionID
        let clipURL = saveClip ? Self.makeClipURL(language: language) : nil

        let bridge = AudioTapBridge(request: request, clipURL: clipURL) { [weak self] level in
            Task { @MainActor [weak self] in
                guard let self, self.activeSessionID == sessionID, self.isRecording else { return }
                self.pushMeterLevel(level)
            }
        }

        let task = Self.makeRecognitionTaskNonisolated(recognizer: recognizer, request: request) { [weak self] text, isFinal, errDesc in
            Task { @MainActor [weak self] in
                guard let self, self.activeSessionID == sessionID else { return }
                if let text, !text.isEmpty {
                    let trimmedCount = text.trimmingCharacters(in: .whitespacesAndNewlines).count
                    if trimmedCount > self.lastTranscriptCharCount {
                        self.lastTranscriptCharCount = trimmedCount
                        self.lastTranscriptGrowthAt = .now
                        self.hasDetectedSpeech = true
                    }
                    self.liveTranscript = text
                }
                if isFinal || (errDesc != nil && !self.isRecording) {
                    self.recognitionTask = nil
                }
            }
        }

        bridge.install(on: inputNode)

        do {
            engine.prepare()
            try engine.start()
        } catch {
            bridge.stopAndClose()
            inputNode.removeTap(onBus: 0)
            request.endAudio()
            task.cancel()
            deactivateAudioSessionIfNeeded()
            errorMessage = "Could not start microphone capture: \(error.localizedDescription)"
            return false
        }

        self.speechRecognizer = recognizer
        self.audioEngine = engine
        self.recognitionRequest = request
        self.recognitionTask = task
        self.tapBridge = bridge
        self.recordingFileURL = clipURL
        self.liveTranscript = ""
        self.elapsedSeconds = 0
        self.activeSpeakingSeconds = 0
        self.isActivelySpeaking = false
        self.hasDetectedSpeech = false
        self.lastVoiceActivityAt = nil
        self.lastTranscriptGrowthAt = nil
        self.lastTranscriptCharCount = 0
        self.isRecording = true
        self.meterLevels = Array(repeating: 0.14, count: 28)

        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isRecording else { return }
                self.tickActiveSpeechClock(delta: 0.1)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        elapsedTimer = timer

        return true
    }

    @discardableResult
    public func stopRecording(discardClip: Bool = false) -> (transcript: String, durationSeconds: Int, clipURL: URL?) {
        let finalDuration = Int(activeSpeakingSeconds.rounded(.down))

        activeSessionID = UUID()
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        isRecording = false
        isActivelySpeaking = false

        // 1. Stop tap writes and close audio file under lock before detaching audio graph
        let wroteAudioFile = tapBridge?.stopAndClose() ?? false
        tapBridge = nil

        if let engine = audioEngine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
        audioEngine = nil

        recognitionRequest?.endAudio()
        recognitionRequest = nil

        if discardClip {
            recognitionTask?.cancel()
        } else {
            recognitionTask?.finish()
        }
        recognitionTask = nil
        speechRecognizer = nil

        deactivateAudioSessionIfNeeded()

        if discardClip || !wroteAudioFile {
            if let url = recordingFileURL {
                try? FileManager.default.removeItem(at: url)
            }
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
        activeSpeakingSeconds = 0
        isActivelySpeaking = false
        hasDetectedSpeech = false
        lastVoiceActivityAt = nil
        lastTranscriptGrowthAt = nil
        lastTranscriptCharCount = 0
        errorMessage = nil
    }

    public func pushSimulatedMeter(level: CGFloat) {
        pushMeterLevel(level)
    }

    public func setDemoTranscript(_ text: String, elapsed: Int) {
        liveTranscript = text
        let hasText = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        hasDetectedSpeech = hasText
        isActivelySpeaking = hasText
        activeSpeakingSeconds = Double(max(0, elapsed))
        elapsedSeconds = max(0, elapsed)
    }

    // MARK: - Nonisolated Objective-C Bridges (Zero Swift 6 MainActor Traps)

    nonisolated private static func requestSpeechAuthorizationNonisolated() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    nonisolated private static func makeRecognitionTaskNonisolated(
        recognizer: SFSpeechRecognizer,
        request: SFSpeechAudioBufferRecognitionRequest,
        onUpdate: @escaping @Sendable (String?, Bool, String?) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            onUpdate(
                result?.bestTranscription.formattedString,
                result?.isFinal ?? false,
                error?.localizedDescription
            )
        }
    }

    // MARK: - Internal Helpers

    private func registerAudioNotifications() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isRecording else { return }
                self.stopRecording(discardClip: true)
            }
        }

        configChangeObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isRecording else { return }
                self.stopRecording(discardClip: true)
            }
        }
    }

    private func deactivateAudioSessionIfNeeded() {
        guard isAudioSessionActive else { return }
        isAudioSessionActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func tickActiveSpeechClock(delta: Double) {
        let now = Date.now
        let freshTranscript = lastTranscriptGrowthAt.map { now.timeIntervalSince($0) <= 1.45 } ?? false
        let sustainedVoiceWithTranscript =
            hasDetectedSpeech &&
            (lastVoiceActivityAt.map { now.timeIntervalSince($0) <= 0.85 } ?? false) &&
            (lastTranscriptGrowthAt.map { now.timeIntervalSince($0) <= 3.0 } ?? false)

        let speakingNow = hasDetectedSpeech && (freshTranscript || sustainedVoiceWithTranscript)
        isActivelySpeaking = speakingNow

        if speakingNow {
            activeSpeakingSeconds += delta
            let wholeSeconds = Int(activeSpeakingSeconds.rounded(.down))
            if wholeSeconds != elapsedSeconds {
                elapsedSeconds = wholeSeconds
            }
        }
    }

    private func pushMeterLevel(_ level: CGFloat) {
        guard level.isFinite else { return }
        let clamped = min(max(level, 0.10), 1.0)
        if clamped >= 0.25 {
            lastVoiceActivityAt = .now
        }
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

/// Nonisolated, lock-protected CoreAudio tap bridge.
/// Installs with `format: nil` (native hardware format), opens `AVAudioFile` lazily with
/// exact buffer format parity, throttles meter updates to ~16 Hz, and filters non-finite samples.
private final class AudioTapBridge: @unchecked Sendable {
    private struct State {
        var isStopped = false
        var audioFile: AVAudioFile?
        var didAttemptFileOpen = false
        var wroteFrames = false
        var lastMeterTimestamp: TimeInterval = 0
    }

    private let lock = OSAllocatedUnfairLock(initialState: State())
    private let request: SFSpeechAudioBufferRecognitionRequest
    private let clipURL: URL?
    private let onLevel: @Sendable (CGFloat) -> Void

    init(
        request: SFSpeechAudioBufferRecognitionRequest,
        clipURL: URL?,
        onLevel: @escaping @Sendable (CGFloat) -> Void
    ) {
        self.request = request
        self.clipURL = clipURL
        self.onLevel = onLevel
    }

    func install(on inputNode: AVAudioInputNode, bufferSize: AVAudioFrameCount = 1024) {
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: bufferSize, format: nil) { [weak self] buffer, _ in
            self?.handle(buffer: buffer)
        }
    }

    @discardableResult
    func stopAndClose() -> Bool {
        lock.withLockUnchecked { state in
            state.isStopped = true
            state.audioFile?.close()
            state.audioFile = nil
            return state.wroteFrames
        }
    }

    private func handle(buffer: AVAudioPCMBuffer) {
        let now = CFAbsoluteTimeGetCurrent()
        let shouldEmitMeter: Bool = lock.withLockUnchecked { state in
            guard !state.isStopped else { return false }

            request.append(buffer)

            if let clipURL, !state.didAttemptFileOpen {
                state.didAttemptFileOpen = true
                let fmt = buffer.format
                var settings = fmt.settings
                settings[AVLinearPCMIsNonInterleaved] = false
                if fmt.sampleRate > 0, fmt.channelCount > 0 {
                    state.audioFile = try? AVAudioFile(
                        forWriting: clipURL,
                        settings: settings,
                        commonFormat: fmt.commonFormat,
                        interleaved: fmt.isInterleaved
                    )
                }
            }

            if let file = state.audioFile,
               buffer.frameLength > 0,
               buffer.format.sampleRate == file.processingFormat.sampleRate,
               buffer.format.channelCount == file.processingFormat.channelCount,
               buffer.format.commonFormat == file.processingFormat.commonFormat,
               buffer.format.isInterleaved == file.processingFormat.isInterleaved {
                if (try? file.write(from: buffer)) != nil {
                    state.wroteFrames = true
                }
            }

            if now - state.lastMeterTimestamp >= 0.06 {
                state.lastMeterTimestamp = now
                return true
            }
            return false
        }

        guard shouldEmitMeter, let channelData = buffer.floatChannelData?[0] else { return }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return }

        var sum: Float = 0
        for i in 0..<frameLength {
            let sample = channelData[i]
            if sample.isFinite {
                sum += sample * sample
            }
        }
        let rms = sqrt(sum / Float(frameLength))
        guard rms.isFinite else { return }
        let db = 20 * log10(max(rms, 0.000_01))
        let normalized = CGFloat((db + 52) / 42)
        guard normalized.isFinite else { return }
        onLevel(max(0.10, min(1.0, normalized)))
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

                let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self, let p = self.player, p.duration > 0 else { return }
                        self.progress = min(1.0, p.currentTime / p.duration)
                    }
                }
                RunLoop.main.add(timer, forMode: .common)
                progressTimer = timer
                return
            } catch {
                stop()
            }
        }

        playingIdentifier = id
        progress = 0
        let totalSteps = max(20, min(simulatedDuration * 4, 40))
        simulatedTask = Task { @MainActor [weak self] in
            for step in 1...totalSteps {
                try? await Task.sleep(for: .milliseconds(125))
                if Task.isCancelled { return }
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
