import SwiftData
import SwiftUI

/// Immersive pitch-black OLED Speaking Studio with live PrecisionStudioDial stopwatch,
/// reactive acoustic wave, live keyword-lighting hint chips, and unlock ceremony.
public struct SpeakingStudioView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let prompt: SpeakingPrompt

    @State private var phase: StudioPhase = .ready
    @State private var showHints: Bool = false
    @State private var evaluation: EvaluationResult?
    @State private var recordedClipURL: URL?
    @State private var shareClipToCircle: Bool = false
    @State private var demoTask: Task<Void, Never>?
    @State private var startRecordingTask: Task<Void, Never>?
    @State private var isSimulatingDemo = false
    @State private var didHapticTargetHit = false
    @State private var litHintIDs: Set<String> = []

    private enum StudioPhase: Equatable {
        case ready
        case recording
        case evaluating
        case result
    }

    public init(prompt: SpeakingPrompt) {
        self.prompt = prompt
    }

    private var targetSeconds: Int {
        prompt.tier.targetSpeakingSeconds
    }

    private var elapsed: Int {
        appState.speechCapture.elapsedSeconds
    }

    private var activeSeconds: Double {
        appState.speechCapture.activeSpeakingSeconds
    }

    private var remainingSeconds: Int {
        max(0, targetSeconds - elapsed)
    }

    private var timeProgress: Double {
        min(1.0, activeSeconds / Double(max(1, targetSeconds)))
    }

    private var reachedTargetTime: Bool {
        activeSeconds >= Double(targetSeconds)
    }

    private var dialSubtitle: String {
        if phase == .evaluating {
            return "Checking..."
        }
        if phase == .ready {
            return "0 of \(targetSeconds)s spoken"
        }
        if reachedTargetTime {
            return "Target met"
        }
        if !appState.speechCapture.hasDetectedSpeech {
            return "Speak to move dial"
        }
        if !appState.speechCapture.isActivelySpeaking {
            return "Paused · speak"
        }
        return "\(max(1, remainingSeconds))s left"
    }

    private var primaryAppName: String {
        appState.shieldService.config.simulatedBlockedAppNames.first ?? "Apps"
    }

    public var body: some View {
        ZStack {
            SayPassTheme.studioCanvas
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 8)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        promptHeader

                        if phase == .result, let evaluation {
                            evaluationStage(evaluation)
                        } else {
                            acousticStage
                            if showHints && !prompt.vocabularyHints.isEmpty {
                                liveHintChips
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }

                bottomControls
                    .padding(.horizontal, 22)
                    .padding(.top, 12)
                    .padding(.bottom, 22)
                    .background(SayPassTheme.studioCanvas)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            appState.speechCapture.resetSession()
            showHints = true
            didHapticTargetHit = false
            litHintIDs = []
        }
        .onChange(of: elapsed) { _, newValue in
            if phase == .recording && newValue >= targetSeconds && !didHapticTargetHit {
                didHapticTargetHit = true
                SayPassHaptics.medium()
            }
        }
        .onChange(of: appState.speechCapture.liveTranscript) { _, newTranscript in
            updateLitHints(for: newTranscript)
        }
        .onDisappear {
            demoTask?.cancel()
            startRecordingTask?.cancel()
            appState.pronunciationSpeaker.stop()
            if phase == .recording || appState.speechCapture.isRecording || appState.speechCapture.isStarting {
                appState.speechCapture.stopRecording(discardClip: true)
            }
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            Button {
                SayPassHaptics.tap()
                demoTask?.cancel()
                appState.speechCapture.resetSession()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.medium))
                    .foregroundStyle(SayPassTheme.studioSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close Speaking Studio")

            Spacer()

            Text("\(prompt.language.displayName) · \(prompt.tier.displayName)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(SayPassTheme.studioSecondary)

            Spacer()

            if !prompt.vocabularyHints.isEmpty && phase != .result {
                Button {
                    SayPassHaptics.tap()
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                        showHints.toggle()
                    }
                } label: {
                    Text(showHints ? "Hide hints" : "Hints")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(showHints ? SayPassTheme.studioAmber : SayPassTheme.studioSecondary)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
        }
    }

    // MARK: - Prompt Header

    private var promptHeader: some View {
        VStack(spacing: 8) {
            Text(prompt.title)
                .font(SayPassType.editorialPrompt)
                .foregroundStyle(SayPassTheme.studioInk)
                .multilineTextAlignment(.center)

            Text(prompt.scenario)
                .font(.subheadline)
                .foregroundStyle(SayPassTheme.studioSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Acoustic Dial & Live Transcript

    private var acousticStage: some View {
        VStack(spacing: 20) {
            PrecisionStudioDial(
                status: reachedTargetTime ? .unlocked : .locked,
                centerPrimary: formatClock(elapsed),
                centerSecondary: dialSubtitle,
                progress: phase == .ready ? 0.0 : timeProgress,
                isLiveSpeaking: phase == .recording && appState.speechCapture.isActivelySpeaking,
                size: 196
            )

            VoiceCadenceWave(
                levels: appState.speechCapture.meterLevels,
                isActive: phase == .recording && appState.speechCapture.isActivelySpeaking,
                tint: reachedTargetTime ? SayPassTheme.studioSage : SayPassTheme.studioAmber,
                maxHeight: 44
            )

            if phase == .evaluating {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(SayPassTheme.studioAmber)
                    Text("Checking your speech...")
                        .font(.subheadline)
                        .foregroundStyle(SayPassTheme.studioSecondary)
                }
                .padding(.vertical, 8)
            } else if !appState.speechCapture.liveTranscript.isEmpty {
                VStack(spacing: 6) {
                    if phase == .recording && !appState.speechCapture.isActivelySpeaking && !reachedTargetTime {
                        Text("Dial paused — keep speaking to reach \(targetSeconds)s")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(SayPassTheme.studioAmber)
                    }
                    Text("\"\(appState.speechCapture.liveTranscript)\"")
                        .font(.body)
                        .foregroundStyle(SayPassTheme.studioInk)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .padding(.horizontal, 8)
                }
            } else if let error = appState.speechCapture.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(SayPassTheme.bypassTerracotta)
                    .multilineTextAlignment(.center)
            } else {
                Text(phase == .recording
                     ? "Dial stays at 0:00 until you start speaking in \(prompt.language.displayName)."
                     : "Speak for \(targetSeconds)s in \(prompt.language.displayName) to unlock \(primaryAppName).")
                    .font(.footnote)
                    .foregroundStyle(SayPassTheme.studioSecondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    // MARK: - Live Keyword-Lighting Hint Chips

    private var liveHintChips: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(prompt.vocabularyHints) { hint in
                let isLit = litHintIDs.contains(hint.id)
                HStack(spacing: 12) {
                    Image(systemName: isLit ? "checkmark.circle.fill" : "circle")
                        .font(.subheadline)
                        .foregroundStyle(isLit ? SayPassTheme.studioSage : SayPassTheme.studioSecondary.opacity(0.6))
                        .contentTransition(.symbolEffect(.replace))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(hint.phrase)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(isLit ? SayPassTheme.studioSage : SayPassTheme.studioInk)

                        if let rom = hint.romanization, !rom.isEmpty {
                            Text("\(rom) · \(hint.meaning)")
                                .font(.caption)
                                .foregroundStyle(SayPassTheme.studioSecondary)
                        } else {
                            Text(hint.meaning)
                                .font(.caption)
                                .foregroundStyle(SayPassTheme.studioSecondary)
                        }
                    }

                    Spacer()

                    if phase == .ready {
                        Button {
                            SayPassHaptics.tap()
                            appState.pronunciationSpeaker.speak(hint.phrase, language: prompt.language)
                        } label: {
                            Image(systemName: "speaker.wave.2")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(SayPassTheme.studioSecondary)
                                .frame(width: 34, height: 34)
                                .background(
                                    Circle()
                                        .fill(SayPassTheme.studioElevated)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Hear pronunciation of \(hint.phrase)")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isLit ? SayPassTheme.studioSage.opacity(0.12) : SayPassTheme.studioSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(isLit ? SayPassTheme.studioSage.opacity(0.4) : Color.clear, lineWidth: 1)
                )
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isLit)
            }
        }
    }

    // MARK: - Evaluation Unlock Ceremony

    private func evaluationStage(_ result: EvaluationResult) -> some View {
        VStack(spacing: 20) {
            if result.passed {
                KineticAppUnlockPill(appName: primaryAppName, isUnlocked: true)
            }

            HStack(spacing: 10) {
                Image(systemName: result.passed ? "checkmark.circle.fill" : "arrow.counterclockwise.circle")
                    .font(.title2)
                    .foregroundStyle(result.passed ? SayPassTheme.studioSage : SayPassTheme.studioAmber)

                VStack(alignment: .leading, spacing: 2) {
                    Text(result.passed ? "SayPass Earned" : "Almost There")
                        .font(SayPassType.editorialSection)
                        .foregroundStyle(SayPassTheme.studioInk)
                    Text("\(result.durationSeconds)s · Score \(result.score) · \(result.source.label)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(SayPassTheme.studioSecondary)
                }

                Spacer()
            }

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("What worked")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(SayPassTheme.studioSecondary)
                    Text(result.strengthNote)
                        .font(.body)
                        .foregroundStyle(SayPassTheme.studioInk)
                }

                Rectangle()
                    .fill(SayPassTheme.studioInk.opacity(0.08))
                    .frame(height: 0.5)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Tip for next time")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(SayPassTheme.studioSecondary)
                    Text(result.improvementTip)
                        .font(.body)
                        .foregroundStyle(SayPassTheme.studioInk)
                }

                if !result.transcript.isEmpty {
                    Rectangle()
                        .fill(SayPassTheme.studioInk.opacity(0.08))
                        .frame(height: 0.5)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Transcript")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(SayPassTheme.studioSecondary)
                        Text("\"\(result.transcript)\"")
                            .font(.subheadline)
                            .foregroundStyle(SayPassTheme.studioSecondary)
                            .lineSpacing(3)
                    }
                }
            }
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(SayPassTheme.studioSurface)
            )

            if result.passed {
                Toggle(isOn: $shareClipToCircle) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Share voice clip to Circle")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(SayPassTheme.studioInk)
                        Text("Optional · friends can listen to today's clip inline.")
                            .font(.caption)
                            .foregroundStyle(SayPassTheme.studioSecondary)
                    }
                }
                .tint(SayPassTheme.studioAmber)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(SayPassTheme.studioSurface)
                )
            }
        }
    }

    // MARK: - Bottom Controls

    private var bottomControls: some View {
        VStack(spacing: 10) {
            switch phase {
            case .ready:
                Button {
                    startLiveRecording()
                } label: {
                    Label("Start Speaking", systemImage: "mic.fill")
                }
                .buttonStyle(SayPassPrimaryButtonStyle(fill: SayPassTheme.studioAmber, ink: Color(red: 0.07, green: 0.06, blue: 0.05)))

                Button {
                    SayPassHaptics.tap()
                    appState.pronunciationSpeaker.stop()
                    dismiss()
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(240))
                        appState.launchUnlockChallenge(mode: .quizSprint)
                    }
                } label: {
                    Text("In a quiet place? Switch to Quick Quiz")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(SayPassTheme.studioSecondary)
                        .frame(minHeight: 38)
                }
                .buttonStyle(.plain)

                #if targetEnvironment(simulator)
                Button {
                    runSimulatorDemoSpeak()
                } label: {
                    Label("Demo Speak (Simulator)", systemImage: "waveform.badge.mic")
                }
                .buttonStyle(SayPassSecondaryButtonStyle())
                #endif

            case .recording:
                Button {
                    finishAndEvaluate()
                } label: {
                    Label(
                        reachedTargetTime
                            ? "Finish & Unlock \(primaryAppName)"
                            : "Speak \(max(1, remainingSeconds))s more to unlock",
                        systemImage: reachedTargetTime ? "lock.open.fill" : "mic.fill"
                    )
                }
                .disabled(!reachedTargetTime)
                .buttonStyle(
                    SayPassPrimaryButtonStyle(
                        fill: reachedTargetTime ? SayPassTheme.studioSage : SayPassTheme.studioElevated,
                        ink: reachedTargetTime ? Color(red: 0.07, green: 0.06, blue: 0.05) : SayPassTheme.studioSecondary
                    )
                )

                Button("Reset") {
                    SayPassHaptics.tap()
                    demoTask?.cancel()
                    isSimulatingDemo = false
                    didHapticTargetHit = false
                    litHintIDs = []
                    appState.speechCapture.resetSession()
                    phase = .ready
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(SayPassTheme.studioSecondary)
                .frame(minHeight: 44)

            case .evaluating:
                EmptyView()

            case .result:
                if let evaluation, evaluation.passed {
                    Button {
                        unlockAndDismiss(result: evaluation)
                    } label: {
                        Label("Unlock Apps", systemImage: "lock.open.fill")
                    }
                    .buttonStyle(
                        SayPassPrimaryButtonStyle(
                            fill: SayPassTheme.studioSage,
                            ink: Color(red: 0.07, green: 0.06, blue: 0.05)
                        )
                    )
                } else {
                    Button {
                        SayPassHaptics.tap()
                        evaluation = nil
                        didHapticTargetHit = false
                        litHintIDs = []
                        appState.speechCapture.resetSession()
                        phase = .ready
                    } label: {
                        Label("Try Again", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(
                        SayPassPrimaryButtonStyle(
                            fill: SayPassTheme.studioAmber,
                            ink: Color(red: 0.07, green: 0.06, blue: 0.05)
                        )
                    )
                }
            }
        }
    }

    // MARK: - Actions

    private func startLiveRecording() {
        guard startRecordingTask == nil, !appState.speechCapture.isStarting else { return }
        SayPassHaptics.medium()
        appState.pronunciationSpeaker.stop()
        isSimulatingDemo = false
        didHapticTargetHit = false
        litHintIDs = []
        startRecordingTask = Task { @MainActor in
            defer { startRecordingTask = nil }
            let started = await appState.speechCapture.startRecording(for: prompt.language, saveClip: true)
            guard !Task.isCancelled else {
                if started { appState.speechCapture.stopRecording(discardClip: true) }
                return
            }
            if started {
                phase = .recording
            }
        }
    }

    private func runSimulatorDemoSpeak() {
        SayPassHaptics.medium()
        isSimulatingDemo = true
        didHapticTargetHit = false
        litHintIDs = []
        phase = .recording
        appState.speechCapture.resetSession()

        let sample = prompt.sampleResponse
        let chunks = sample.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        let demoDuration = targetSeconds

        demoTask?.cancel()
        demoTask = Task { @MainActor in
            let steps = 16
            for idx in 1...steps {
                try? await Task.sleep(for: .milliseconds(160))
                guard !Task.isCancelled, phase == .recording else { return }
                let ratio = Double(idx) / Double(steps)
                let simulatedSec = Int((Double(demoDuration) * ratio).rounded())
                let displayText: String
                if prompt.language.usesCharacterBasedCounting {
                    let count = max(1, Int((Double(sample.count) * ratio).rounded()))
                    displayText = String(sample.prefix(count))
                } else {
                    let count = max(1, Int((Double(chunks.count) * ratio).rounded()))
                    displayText = chunks.prefix(count).joined(separator: " ")
                }
                appState.speechCapture.setDemoTranscript(displayText, elapsed: simulatedSec)
                appState.speechCapture.pushSimulatedMeter(level: CGFloat.random(in: 0.35...0.95))
            }
            guard !Task.isCancelled, phase == .recording else { return }
            finishAndEvaluate()
        }
    }

    private func updateLitHints(for transcript: String) {
        guard !transcript.isEmpty else { return }
        let normTranscript = transcript
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()

        for hint in prompt.vocabularyHints {
            if litHintIDs.contains(hint.id) { continue }
            let normPhrase = hint.phrase
                .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                .lowercased()
            let tokens = normPhrase
                .components(separatedBy: CharacterSet.letters.inverted)
                .filter { $0.count >= (prompt.language.usesCharacterBasedCounting ? 2 : 4) }

            let hit: Bool
            if prompt.language.usesCharacterBasedCounting {
                let probe = String(normPhrase.prefix(min(3, normPhrase.count)))
                hit = !probe.isEmpty && normTranscript.contains(probe)
            } else {
                hit = tokens.contains { normTranscript.contains($0) }
            }

            if hit {
                litHintIDs.insert(hint.id)
                SayPassHaptics.tap()
            }
        }
    }

    private func finishAndEvaluate() {
        SayPassHaptics.tap()
        demoTask?.cancel()
        phase = .evaluating

        let transcript: String
        let duration: Int
        let clipURL: URL?

        if isSimulatingDemo {
            transcript = appState.speechCapture.liveTranscript.isEmpty
                ? prompt.sampleResponse
                : appState.speechCapture.liveTranscript
            duration = max(targetSeconds, appState.speechCapture.elapsedSeconds)
            clipURL = nil
        } else {
            let captured = appState.speechCapture.stopRecording(discardClip: false)
            transcript = captured.transcript
            duration = captured.durationSeconds
            clipURL = captured.clipURL
        }

        recordedClipURL = clipURL

        Task {
            let result = await appState.evaluator.evaluate(
                transcript: transcript,
                durationSeconds: duration,
                prompt: prompt,
                isSimulatorDemo: isSimulatingDemo
            )
            evaluation = result
            phase = .result
            if result.passed {
                SayPassHaptics.success()
            } else {
                SayPassHaptics.warning()
            }
        }
    }

    private func unlockAndDismiss(result: EvaluationResult) {
        SayPassHaptics.success()
        Task {
            await appState.completeSpeakingUnlock(
                result: result,
                prompt: prompt,
                clipURL: recordedClipURL,
                shareToCircle: shareClipToCircle,
                modelContext: modelContext
            )
            dismiss()
        }
    }

    private func formatClock(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%02d:%02d", m, s)
    }
}
