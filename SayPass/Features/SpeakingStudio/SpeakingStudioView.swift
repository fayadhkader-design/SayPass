import SwiftData
import SwiftUI

/// Immersive pitch-black OLED Speaking Studio where users complete their daily
/// 20–45s spoken scenario prompt to unlock shielded apps.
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
    @State private var isSimulatingDemo = false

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

    private var timeProgress: Double {
        min(1.0, Double(elapsed) / Double(max(1, targetSeconds)))
    }

    private var reachedTargetTime: Bool {
        elapsed >= targetSeconds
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
                    VStack(alignment: .leading, spacing: 26) {
                        promptHeader

                        if showHints && !prompt.vocabularyHints.isEmpty && phase != .result {
                            hintsDrawer
                        }

                        if phase == .result, let evaluation {
                            evaluationStage(evaluation)
                        } else {
                            acousticStage
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 12)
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
            showHints = (prompt.tier == .beginner)
        }
        .onDisappear {
            demoTask?.cancel()
            if phase == .recording {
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

    // MARK: - Prompt & Hints

    private var promptHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(prompt.title)
                .font(SayPassType.editorialHero)
                .foregroundStyle(SayPassTheme.studioInk)

            Text(prompt.scenario)
                .font(.body)
                .foregroundStyle(SayPassTheme.studioSecondary)
                .lineSpacing(4)
        }
    }

    private var hintsDrawer: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(prompt.vocabularyHints.enumerated()), id: \.element.id) { idx, hint in
                VStack(alignment: .leading, spacing: 3) {
                    Text(hint.phrase)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(SayPassTheme.studioInk)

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
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                if idx < prompt.vocabularyHints.count - 1 {
                    Rectangle()
                        .fill(SayPassTheme.studioInk.opacity(0.08))
                        .frame(height: 0.5)
                        .padding(.leading, 16)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(SayPassTheme.studioSurface)
        )
        .transition(.opacity)
    }

    // MARK: - Acoustic Capture Stage

    private var acousticStage: some View {
        VStack(spacing: 22) {
            // Stopwatch & progress bar
            VStack(spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(formatClock(elapsed))
                        .font(SayPassType.stopwatch)
                        .foregroundStyle(reachedTargetTime ? SayPassTheme.studioSage : SayPassTheme.studioInk)

                    Text("/ \(formatClock(targetSeconds))")
                        .font(.title3.monospacedDigit())
                        .foregroundStyle(SayPassTheme.studioSecondary)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous)
                            .fill(SayPassTheme.studioElevated)
                            .frame(height: 3)

                        Capsule(style: .continuous)
                            .fill(reachedTargetTime ? SayPassTheme.studioSage : SayPassTheme.studioAmber)
                            .frame(width: geo.size.width * timeProgress, height: 3)
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: timeProgress)
                    }
                }
                .frame(height: 3)
            }

            VoiceCadenceWave(
                levels: appState.speechCapture.meterLevels,
                isActive: phase == .recording,
                tint: reachedTargetTime ? SayPassTheme.studioSage : SayPassTheme.studioAmber,
                maxHeight: 62
            )
            .padding(.vertical, 8)

            // Live transcript box
            VStack(alignment: .leading, spacing: 8) {
                if phase == .evaluating {
                    HStack(spacing: 10) {
                        ProgressView()
                            .tint(SayPassTheme.studioAmber)
                        Text("Checking your response...")
                            .font(.subheadline)
                            .foregroundStyle(SayPassTheme.studioSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
                } else if !appState.speechCapture.liveTranscript.isEmpty {
                    Text(appState.speechCapture.liveTranscript)
                        .font(.body)
                        .foregroundStyle(SayPassTheme.studioInk)
                        .lineSpacing(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text(phase == .recording
                         ? "Listening in \(prompt.language.displayName)..."
                         : "Tap Start Speaking and respond naturally in \(prompt.language.displayName).")
                        .font(.subheadline)
                        .foregroundStyle(SayPassTheme.studioSecondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 8)
                }

                if let error = appState.speechCapture.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(SayPassTheme.bypassTerracotta)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(SayPassTheme.studioSurface)
            )
        }
        .padding(.top, 4)
    }

    // MARK: - Evaluation Stage

    private func evaluationStage(_ result: EvaluationResult) -> some View {
        VStack(alignment: .leading, spacing: 20) {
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
                .padding(.vertical, 12)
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
                    Label("Finish & Check", systemImage: "stop.fill")
                }
                .buttonStyle(
                    SayPassPrimaryButtonStyle(
                        fill: reachedTargetTime ? SayPassTheme.studioSage : SayPassTheme.studioAmber,
                        ink: Color(red: 0.07, green: 0.06, blue: 0.05)
                    )
                )

                Button("Reset") {
                    SayPassHaptics.tap()
                    demoTask?.cancel()
                    isSimulatingDemo = false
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
        SayPassHaptics.medium()
        isSimulatingDemo = false
        Task {
            let started = await appState.speechCapture.startRecording(for: prompt.language)
            if started {
                phase = .recording
            }
        }
    }

    private func runSimulatorDemoSpeak() {
        SayPassHaptics.medium()
        isSimulatingDemo = true
        phase = .recording
        appState.speechCapture.resetSession()

        let sample = prompt.sampleResponse
        let chunks = sample.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        let demoDuration = targetSeconds

        demoTask?.cancel()
        demoTask = Task { @MainActor in
            let steps = 16
            for idx in 1...steps {
                if Task.isCancelled { return }
                try? await Task.sleep(for: .milliseconds(160))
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
            finishAndEvaluate()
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
