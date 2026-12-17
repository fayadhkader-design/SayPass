import FamilyControls
import SwiftData
import SwiftUI

public struct OnboardingView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var heroNamespace

    @State private var step = 0
    @State private var movingForward = true

    // User selections
    @State private var selectedLanguage: TargetLanguage = .spanish
    @State private var selectedTier: FluencyTier = .beginner
    @State private var scrollMinutes: Int = 30
    @State private var chosenPreviewApps: [String] = ["TikTok", "Instagram", "YouTube"]
    @State private var displayNameInput = ""
    @State private var lockHour = 5
    @State private var lockMinute = 0
    @State private var lockTimeDate: Date = Calendar.current.date(from: DateComponents(hour: 5, minute: 0)) ?? .now
    @State private var showCustomTimePicker = false
    @State private var showActivityPicker = false

    // Beat 0: Opal-style tactile cold open
    @State private var didAwakenOrb = false
    @State private var awakenTask: Task<Void, Never>?

    // Beat 1: Auto-advance language highlight
    @State private var languageAutoAdvanceTask: Task<Void, Never>?
    @State private var confirmedLanguagePulse = false

    // Beat 3: Animated projection odometer
    @State private var animatedHours = 0
    @State private var animatedWords = 0
    @State private var showFluencyFlip = false
    @State private var odometerTask: Task<Void, Never>?

    // Beat 4: Clearspace impulse slam + Speak live karaoke voice unlock
    @State private var impulseShieldSlammed = false
    @State private var warmUpRecording = false
    @State private var warmUpUnlocked = false
    @State private var warmUpStatusNote: String?
    @State private var warmUpStartTask: Task<Void, Never>?
    @State private var warmUpMonitorTask: Task<Void, Never>?
    @State private var lastMatchedWordCount = 0

    // Beat 6: Speak-style 2s plan synthesis -> Hold-to-Seal Pact
    @State private var synthesisStep = 0
    @State private var synthesisTask: Task<Void, Never>?

    private let totalSteps = 7
    private let appChoices = ["TikTok", "Instagram", "YouTube", "X", "Reddit", "Snapchat"]
    private let quickLockHours = [5, 6, 7]

    public init() {}

    private var primaryAppName: String {
        chosenPreviewApps.first ?? "TikTok"
    }

    private var projection: ScrollToFluencyProjection {
        ScrollToFluencyProjection(
            morningScrollMinutes: scrollMinutes,
            targetSpeakingSeconds: selectedTier.targetSpeakingSeconds
        )
    }

    private var liveAudioAmplitude: CGFloat {
        appState.speechCapture.meterLevels.last ?? 0.14
    }

    public var body: some View {
        ZStack {
            // Pure OLED obsidian studio canvas — zero top progress bar chrome
            SayPassTheme.studioCanvas
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Whisper-quiet floating back chevron only (no progress bar)
                HStack {
                    if step > 0 {
                        Button {
                            goBack()
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.body.weight(.medium))
                                .foregroundStyle(SayPassTheme.studioSecondary.opacity(0.75))
                                .frame(width: 44, height: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Back")
                        .transition(.opacity)
                    } else {
                        Color.clear.frame(width: 44, height: 44)
                    }

                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)

                ScrollView(showsIndicators: false) {
                    ZStack {
                        currentBeatView
                            .id(step)
                            .transition(.spatialDepth(forward: movingForward, reduceMotion: reduceMotion))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 24)
                    .padding(.top, step == 0 ? 18 : 6)
                    .padding(.bottom, 32)
                }
                .scrollDismissesKeyboard(.interactively)

                if shouldShowBottomCTA {
                    bottomActionArea
                        .padding(.horizontal, 24)
                        .padding(.top, 8)
                        .padding(.bottom, 22)
                        .background(SayPassTheme.studioCanvas)
                }
            }
        }
        .preferredColorScheme(.dark)
        .familyActivityPicker(
            isPresented: $showActivityPicker,
            selection: Binding(
                get: { appState.shieldService.selection },
                set: { appState.shieldService.updateSelection($0) }
            )
        )
        .onAppear {
            selectedLanguage = appState.preferences.targetLanguage
            selectedTier = appState.preferences.fluencyTier
            if !appState.shieldService.config.simulatedBlockedAppNames.isEmpty {
                chosenPreviewApps = appState.shieldService.config.simulatedBlockedAppNames
            }
            if appState.preferences.displayName != "You" {
                displayNameInput = appState.preferences.displayName
            }
            #if DEBUG
            applyDebugOnboardingStepIfPresent()
            #endif
        }
        .onChange(of: step) { _, newStep in
            handleStepTransition(to: newStep)
        }
        .onDisappear {
            cancelAllOnboardingTasks()
            stopWarmUpSession()
        }
    }

    private var shouldShowBottomCTA: Bool {
        switch step {
        case 0, 1, 6:
            return false
        case 4:
            return impulseShieldSlammed && warmUpUnlocked
        default:
            return true
        }
    }

    @ViewBuilder
    private var currentBeatView: some View {
        switch step {
        case 0: coldOpenBeat
        case 1: languageBeat
        case 2: scrollRulerAndTrapsBeat
        case 3: billboardContrastBeat
        case 4: clearspaceSpeakMagicBeat
        case 5: calibrationBeat
        default: synthesisAndPactBeat
        }
    }

    // MARK: - Beat 0: Zero-Chrome Tactile Cold Open (Opal Hook)

    private var coldOpenBeat: some View {
        VStack(spacing: 36) {
            Spacer(minLength: 42)

            Button {
                awakenColdOpen()
            } label: {
                SayPassLivingOrb(
                    state: didAwakenOrb ? .awakened : .dormant,
                    size: 176
                )
                .matchedGeometryEffect(id: "saypassOrb", in: heroNamespace)
            }
            .buttonStyle(SpringTactileButtonStyle())
            .accessibilityLabel("Tap to wake SayPass")

            VStack(spacing: 14) {
                Text(didAwakenOrb ? "Your voice is the key." : "Speak before\nyou scroll.")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.studioInk)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .kineticReveal(delay: 0.05)

                Text(didAwakenOrb
                     ? "Let's build your morning ritual."
                     : "Quiet your feeds every morning until you speak aloud in a new language.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.studioSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .kineticReveal(delay: 0.16)
            }
            .padding(.horizontal, 8)

            Spacer(minLength: 24)

            if !didAwakenOrb {
                Button {
                    awakenColdOpen()
                } label: {
                    Text("Tap to begin")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(SayPassTheme.studioAmber)
                        .frame(minWidth: 140, minHeight: 44)
                }
                .buttonStyle(.plain)
                .kineticReveal(delay: 0.28)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Beat 1: 1-Tap Auto-Advance Language Selector

    private var languageBeat: some View {
        VStack(alignment: .leading, spacing: 26) {
            SayPassLivingOrb(state: .awakened, size: 42)
                .matchedGeometryEffect(id: "saypassOrb", in: heroNamespace)

            VStack(alignment: .leading, spacing: 8) {
                Text("Which language are you claiming?")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.studioInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .kineticReveal(delay: 0.04)

                Text("Tap once—you can switch anytime.")
                    .font(.subheadline)
                    .foregroundStyle(SayPassTheme.studioSecondary)
                    .kineticReveal(delay: 0.12)
            }

            VStack(spacing: 10) {
                ForEach(Array(TargetLanguage.allCases.enumerated()), id: \.element.id) { idx, lang in
                    let isSelected = selectedLanguage == lang && confirmedLanguagePulse
                    Button {
                        selectLanguageAndAdvance(lang)
                    } label: {
                        HStack(spacing: 14) {
                            Text(lang.shortCode)
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(isSelected ? SayPassTheme.studioAmber : SayPassTheme.studioSecondary)
                                .frame(width: 28, alignment: .leading)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(lang.displayName)
                                    .font(.title3.weight(.medium))
                                    .foregroundStyle(SayPassTheme.studioInk)
                                Text(isSelected ? lang.morningGreeting : lang.nativeName)
                                    .font(.caption)
                                    .foregroundStyle(isSelected ? SayPassTheme.studioAmber : SayPassTheme.studioSecondary)
                            }

                            Spacer()

                            Image(systemName: isSelected ? "checkmark" : "chevron.right")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(isSelected ? SayPassTheme.studioAmber : SayPassTheme.textTertiary)
                        }
                        .padding(.horizontal, 18)
                        .frame(minHeight: 64)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(isSelected ? SayPassTheme.studioElevated : SayPassTheme.studioSurface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(isSelected ? SayPassTheme.studioAmber.opacity(0.65) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(SpringTactileButtonStyle())
                    .kineticReveal(delay: 0.08 + Double(idx) * 0.045, offsetY: 10)
                }
            }
        }
    }

    // MARK: - Beat 2: Haptic-Detent Scroll Ruler & Frosted App Trap Grid

    private var scrollRulerAndTrapsBeat: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 8) {
                Text("How much of your morning goes to feeds?")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.studioInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .kineticReveal(delay: 0.03)
            }

            HapticScrollRuler(minutes: $scrollMinutes)
                .kineticReveal(delay: 0.1)

            VStack(alignment: .leading, spacing: 12) {
                Text("Tap the apps to lock each morning")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.studioSecondary)

                FrostedAppTrapGrid(apps: appChoices, selectedApps: $chosenPreviewApps)
            }
            .kineticReveal(delay: 0.18)
        }
    }

    // MARK: - Beat 3: Opal × Pushscroll Billboard Shock & Fluency Flip

    private var billboardContrastBeat: some View {
        let appList = chosenPreviewApps.prefix(2).joined(separator: " & ")

        return VStack(alignment: .leading, spacing: 30) {
            VStack(alignment: .leading, spacing: 10) {
                Text("The honest math.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.studioSecondary)
                    .kineticReveal(delay: 0.02)

                Text("\(animatedHours) hours")
                    .font(.system(size: 62, weight: .semibold, design: .default).monospacedDigit())
                    .foregroundStyle(SayPassTheme.bypassTerracotta)
                    .contentTransition(.numericText(value: Double(animatedHours)))
                    .kineticReveal(delay: 0.08)

                Text("spent on \(appList.isEmpty ? "feeds" : appList) every year before your morning even starts — \(String(format: "%.1f", projection.yearlyScrollDays)) full days gone.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.studioSecondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .kineticReveal(delay: 0.16)
            }

            if showFluencyFlip {
                Rectangle()
                    .fill(SayPassTheme.studioInk.opacity(0.10))
                    .frame(height: 0.5)
                    .transition(.opacity)

                VStack(alignment: .leading, spacing: 16) {
                    Text("Trade the first \(selectedTier.targetSpeakingSeconds) seconds of that reflex:")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(SayPassTheme.studioInk)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(alignment: .firstTextBaseline, spacing: 26) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(projection.yearlyConversations)")
                                .font(.system(size: 42, weight: .semibold, design: .default).monospacedDigit())
                                .foregroundStyle(SayPassTheme.studioSage)
                            Text("spoken mornings")
                                .font(.caption)
                                .foregroundStyle(SayPassTheme.studioSecondary)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("~\(animatedWords.formatted())")
                                .font(.system(size: 42, weight: .semibold, design: .default).monospacedDigit())
                                .foregroundStyle(SayPassTheme.studioAmber)
                                .contentTransition(.numericText(value: Double(animatedWords)))
                            Text("\(selectedLanguage.displayName) words aloud")
                                .font(.caption)
                                .foregroundStyle(SayPassTheme.studioSecondary)
                        }
                    }

                    Text("Real speech. Every single day. No tapping through toy quizzes.")
                        .font(.footnote)
                        .foregroundStyle(SayPassTheme.studioSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.top, 14)
    }

    // MARK: - Beat 4: Clearspace Impulse Slam → Speak Live Karaoke Unlock

    private var clearspaceSpeakMagicBeat: some View {
        let warmUp = selectedLanguage.onboardingWarmUp

        return VStack(spacing: 24) {
            if !impulseShieldSlammed {
                // Sub-stage A: Clearspace fake-app-tap impulse simulation
                Spacer(minLength: 32)

                VStack(spacing: 26) {
                    Text("Tap \(primaryAppName) like you\nnormally do at 8 AM.")
                        .font(SayPassType.editorialHero)
                        .foregroundStyle(SayPassTheme.studioInk)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .kineticReveal(delay: 0.04)

                    ClearspaceImpulseTile(
                        appName: primaryAppName,
                        isShieldSlammed: false,
                        isUnlocked: false
                    ) {
                        triggerImpulseSlam()
                    }
                    .kineticReveal(delay: 0.14)

                    Text("Experience how SayPass catches the reflex.")
                        .font(.footnote)
                        .foregroundStyle(SayPassTheme.studioSecondary)
                        .kineticReveal(delay: 0.22)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else {
                // Sub-stage B: Frosted shield slammed → Speak live karaoke voice card
                VStack(spacing: 20) {
                    ClearspaceImpulseTile(
                        appName: primaryAppName,
                        isShieldSlammed: true,
                        isUnlocked: warmUpUnlocked
                    ) {}

                    VStack(spacing: 6) {
                        Text(warmUpUnlocked
                             ? "\(primaryAppName) unlocked."
                             : "\(primaryAppName) is waiting.")
                            .font(SayPassType.editorialPrompt)
                            .foregroundStyle(warmUpUnlocked ? SayPassTheme.studioSage : SayPassTheme.studioInk)
                            .multilineTextAlignment(.center)

                        Text(warmUpUnlocked
                             ? "That took seconds. One spoken prompt unlocks your whole day."
                             : "Say this short \(selectedLanguage.displayName) phrase aloud to lift the lock.")
                            .font(.subheadline)
                            .foregroundStyle(SayPassTheme.studioSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    // Speak-style Live Karaoke Speaking Card + 1-tap Native Audio Preview
                    VStack(spacing: 12) {
                        KaraokePhraseView(
                            phrase: warmUp.phrase,
                            language: selectedLanguage,
                            liveTranscript: appState.speechCapture.liveTranscript,
                            isListening: warmUpRecording,
                            forceAllLit: warmUpUnlocked
                        )

                        if let rom = warmUp.romanization {
                            Text(rom)
                                .font(.caption)
                                .foregroundStyle(SayPassTheme.studioAmber.opacity(0.9))
                                .multilineTextAlignment(.center)
                        }

                        Text(warmUp.meaning)
                            .font(.caption)
                            .foregroundStyle(SayPassTheme.studioSecondary)

                        if !warmUpUnlocked {
                            HStack(spacing: 8) {
                                Button {
                                    SayPassHaptics.tap()
                                    if warmUpRecording { stopWarmUpSession() }
                                    appState.pronunciationSpeaker.speak(
                                        warmUp.phrase,
                                        language: selectedLanguage,
                                        clipID: "warmup-\(selectedLanguage.shortCode.lowercased())"
                                    )
                                } label: {
                                    Label(
                                        appState.pronunciationSpeaker.isSpeaking ? "Playing..." : "Hear it",
                                        systemImage: "speaker.wave.2"
                                    )
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(SayPassTheme.studioInk)
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 34)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(SayPassTheme.studioElevated)
                                    )
                                }
                                .buttonStyle(SpringTactileButtonStyle())

                                Button {
                                    SayPassHaptics.tap()
                                    if warmUpRecording { stopWarmUpSession() }
                                    appState.pronunciationSpeaker.speak(
                                        warmUp.phrase,
                                        language: selectedLanguage,
                                        clipID: "warmup-\(selectedLanguage.shortCode.lowercased())",
                                        slow: true
                                    )
                                } label: {
                                    Text("0.8× Slow")
                                        .font(.caption.weight(.medium).monospacedDigit())
                                        .foregroundStyle(SayPassTheme.studioSecondary)
                                        .padding(.horizontal, 12)
                                        .frame(minHeight: 34)
                                        .background(
                                            Capsule(style: .continuous)
                                                .fill(SayPassTheme.studioElevated.opacity(0.75))
                                        )
                                }
                                .buttonStyle(SpringTactileButtonStyle())
                            }
                            .padding(.top, 2)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(SayPassTheme.studioSurface)
                    )

                    // 3-state Audio-Reactive Living Orb (tap to speak live!)
                    VStack(spacing: 12) {
                        Button {
                            if !warmUpUnlocked {
                                toggleWarmUpMic()
                            }
                        } label: {
                            SayPassLivingOrb(
                                state: warmUpUnlocked
                                    ? .unlocked
                                    : (warmUpRecording ? .listening : .awakened),
                                audioLevel: liveAudioAmplitude,
                                size: 108
                            )
                            .matchedGeometryEffect(id: "saypassOrb", in: heroNamespace)
                        }
                        .buttonStyle(SpringTactileButtonStyle())
                        .disabled(warmUpUnlocked || appState.speechCapture.isStarting)
                        .accessibilityLabel(warmUpRecording ? "Stop listening" : "Tap to speak phrase aloud")

                        if let note = warmUpStatusNote {
                            Text(note)
                                .font(.caption)
                                .foregroundStyle(SayPassTheme.studioSecondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        } else if !warmUpUnlocked {
                            Text(warmUpRecording ? "Listening — words glow as you speak" : "Tap orb to speak aloud")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(warmUpRecording ? SayPassTheme.studioAmber : SayPassTheme.studioSecondary)
                        }

                        if !warmUpUnlocked {
                            Button("In a quiet place? Preview unlock") {
                                triggerWarmUpUnlockSuccess(simulated: true)
                            }
                            .font(.caption.weight(.medium))
                            .foregroundStyle(SayPassTheme.textTertiary)
                            .frame(minHeight: 40)
                        }
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Beat 5: Quick 1-Tap Calibration

    private var calibrationBeat: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Set your daily cadence.")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.studioInk)
                    .kineticReveal(delay: 0.03)

                Text("You get 1 weekly Emergency Bypass behind a 10-second hold—and your circle sees if you use it.")
                    .font(.subheadline)
                    .foregroundStyle(SayPassTheme.studioSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .kineticReveal(delay: 0.1)
            }

            VStack(spacing: 8) {
                ForEach(FluencyTier.allCases) { tier in
                    let isSelected = selectedTier == tier
                    Button {
                        SayPassHaptics.tap()
                        selectedTier = tier
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tier.displayName)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(SayPassTheme.studioInk)
                                Text(tier.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(SayPassTheme.studioSecondary)
                            }
                            Spacer()
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(isSelected ? SayPassTheme.studioAmber : SayPassTheme.textTertiary)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 58)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(isSelected ? SayPassTheme.studioElevated : SayPassTheme.studioSurface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isSelected ? SayPassTheme.studioAmber.opacity(0.6) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(SpringTactileButtonStyle())
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Morning lock resets at")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.studioSecondary)

                HStack(spacing: 8) {
                    ForEach(quickLockHours, id: \.self) { hr in
                        let isSelected = !showCustomTimePicker && lockHour == hr && lockMinute == 0
                        Button {
                            SayPassHaptics.tap()
                            showCustomTimePicker = false
                            lockHour = hr
                            lockMinute = 0
                        } label: {
                            Text("\(hr) AM")
                                .font(.subheadline.weight(.medium).monospacedDigit())
                                .foregroundStyle(isSelected ? SayPassTheme.onAccent : SayPassTheme.studioSecondary)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(isSelected ? SayPassTheme.studioAmber : SayPassTheme.studioSurface)
                                )
                        }
                        .buttonStyle(SpringTactileButtonStyle())
                    }

                    Button {
                        SayPassHaptics.tap()
                        showCustomTimePicker.toggle()
                    } label: {
                        Text("Custom")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(showCustomTimePicker ? SayPassTheme.onAccent : SayPassTheme.studioSecondary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(showCustomTimePicker ? SayPassTheme.studioAmber : SayPassTheme.studioSurface)
                            )
                    }
                    .buttonStyle(SpringTactileButtonStyle())
                }

                if showCustomTimePicker {
                    DatePicker("Reset time", selection: $lockTimeDate, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.compact)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(SayPassTheme.studioSurface)
                        )
                        .onChange(of: lockTimeDate) { _, newValue in
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                            lockHour = comps.hour ?? 5
                            lockMinute = comps.minute ?? 0
                        }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Name for your Friend Circle")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.studioSecondary)

                TextField("First name (optional)", text: $displayNameInput)
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(SayPassTheme.studioSurface)
                    )
                    .foregroundStyle(SayPassTheme.studioInk)
            }

            if !appState.shieldService.isPreviewMode && !appState.shieldService.isAuthorized {
                Button("Allow Screen Time & Pick Apps") {
                    SayPassHaptics.tap()
                    Task {
                        let granted = await appState.shieldService.requestAuthorization()
                        if granted { showActivityPicker = true }
                    }
                }
                .buttonStyle(SayPassSecondaryButtonStyle())
            }
        }
    }

    // MARK: - Beat 6: Plan Synthesis → Hold-to-Seal Pact Finale

    private var synthesisAndPactBeat: some View {
        let readyForSeal = synthesisStep >= 3

        return VStack(spacing: 28) {
            VStack(spacing: 8) {
                Text(readyForSeal ? "Seal your morning pact." : "Building your SayPass...")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.studioInk)
                    .multilineTextAlignment(.center)

                Text(readyForSeal
                     ? "Hold the seal to lock in tomorrow's morning ritual."
                     : "Calibrating prompts, morning lock, and circle.")
                    .font(.subheadline)
                    .foregroundStyle(SayPassTheme.studioSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 8)

            VStack(spacing: 0) {
                synthesisRow(
                    title: "45 \(selectedLanguage.displayName) scenarios (\(selectedTier.displayName))",
                    completed: synthesisStep >= 1
                )
                pactDivider
                synthesisRow(
                    title: "\(chosenPreviewApps.count) morning apps locked at \(formattedLockHour)",
                    completed: synthesisStep >= 2
                )
                pactDivider
                synthesisRow(
                    title: "Friend Circle ready · Code SAY72K",
                    completed: synthesisStep >= 3
                )
            }
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(SayPassTheme.studioSurface)
            )

            if readyForSeal {
                HoldToSealPactButton(title: "Hold to lock in your morning") {
                    finalizeOnboarding()
                }
                .padding(.top, 10)
                .transition(.scale(scale: 0.92).combined(with: .opacity))
            } else {
                SayPassLivingOrb(state: .awakened, size: 112)
                    .matchedGeometryEffect(id: "saypassOrb", in: heroNamespace)
                    .padding(.top, 10)
            }
        }
    }

    private func synthesisRow(title: String, completed: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: completed ? "checkmark.circle.fill" : "circle")
                .font(.body)
                .foregroundStyle(completed ? SayPassTheme.studioSage : SayPassTheme.textTertiary)
                .contentTransition(.symbolEffect(.replace))

            Text(title)
                .font(.subheadline.weight(completed ? .medium : .regular))
                .foregroundStyle(completed ? SayPassTheme.studioInk : SayPassTheme.studioSecondary)
                .lineLimit(1)

            Spacer()
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.8), value: completed)
    }

    private var pactDivider: some View {
        Rectangle()
            .fill(SayPassTheme.studioInk.opacity(0.08))
            .frame(height: 0.5)
            .padding(.leading, 44)
    }

    // MARK: - Bottom CTA

    private var bottomActionArea: some View {
        Button(primaryCTALabel) {
            goNext()
        }
        .buttonStyle(
            SayPassPrimaryButtonStyle(
                fill: (step == 4 && warmUpUnlocked) ? SayPassTheme.studioSage : SayPassTheme.studioAmber,
                ink: Color(red: 0.07, green: 0.06, blue: 0.05)
            )
        )
    }

    private var primaryCTALabel: String {
        switch step {
        case 2: "See My Year"
        case 3: "Experience the Lock"
        case 4: "Continue"
        case 5: "Build My SayPass"
        default: "Continue"
        }
    }

    // MARK: - Choreography & Actions

    private func awakenColdOpen() {
        guard !didAwakenOrb else { return }
        SayPassHaptics.medium()
        withAnimation(reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.74)) {
            didAwakenOrb = true
        }
        awakenTask?.cancel()
        awakenTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(220))
            guard !Task.isCancelled else { return }
            SayPassHaptics.success()
            try? await Task.sleep(for: .milliseconds(480))
            guard !Task.isCancelled, step == 0 else { return }
            goNext()
        }
    }

    private func selectLanguageAndAdvance(_ language: TargetLanguage) {
        SayPassHaptics.medium()
        selectedLanguage = language
        confirmedLanguagePulse = true
        languageAutoAdvanceTask?.cancel()
        languageAutoAdvanceTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(360))
            guard !Task.isCancelled, step == 1 else { return }
            goNext()
        }
    }

    private func triggerImpulseSlam() {
        SayPassHaptics.medium()
        withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.76)) {
            impulseShieldSlammed = true
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(160))
            SayPassHaptics.warning()
        }
    }

    private func goNext() {
        SayPassHaptics.tap()
        movingForward = true
        withAnimation(reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.86)) {
            step = min(totalSteps - 1, step + 1)
        }
    }

    private func goBack() {
        SayPassHaptics.tap()
        movingForward = false
        withAnimation(reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.86)) {
            step = max(0, step - 1)
        }
    }

    private func handleStepTransition(to newStep: Int) {
        if newStep != 0 {
            awakenTask?.cancel()
        } else {
            didAwakenOrb = false
        }
        if newStep != 1 {
            languageAutoAdvanceTask?.cancel()
            confirmedLanguagePulse = false
        }
        if newStep == 3 {
            runProjectionOdometer()
        } else {
            odometerTask?.cancel()
        }
        if newStep != 4 {
            stopWarmUpSession()
        }
        if newStep == 6 {
            runSynthesisChoreography()
        } else {
            synthesisTask?.cancel()
        }
    }

    private func runProjectionOdometer() {
        odometerTask?.cancel()
        let targetHours = projection.yearlyScrollHours
        let targetWords = projection.estimatedSpokenWordsPerYear

        if reduceMotion {
            animatedHours = targetHours
            animatedWords = targetWords
            showFluencyFlip = true
            return
        }

        animatedHours = 0
        animatedWords = 0
        showFluencyFlip = false

        odometerTask = Task { @MainActor in
            let frames = 14
            for i in 1...frames {
                try? await Task.sleep(for: .milliseconds(42))
                guard !Task.isCancelled, step == 3 else { return }
                let eased = 1 - pow(1 - Double(i) / Double(frames), 3)
                withAnimation(.easeOut(duration: 0.08)) {
                    animatedHours = Int((Double(targetHours) * eased).rounded())
                }
                if i == 5 || i == 10 || i == frames {
                    SayPassHaptics.tap()
                }
            }
            try? await Task.sleep(for: .milliseconds(260))
            guard !Task.isCancelled, step == 3 else { return }
            SayPassHaptics.medium()
            withAnimation(.spring(response: 0.55, dampingFraction: 0.84)) {
                showFluencyFlip = true
                animatedWords = targetWords
            }
        }
    }

    private func runSynthesisChoreography() {
        synthesisTask?.cancel()
        if synthesisStep >= 3 || reduceMotion {
            synthesisStep = 3
            return
        }
        synthesisStep = 0
        synthesisTask = Task { @MainActor in
            for stage in 1...3 {
                try? await Task.sleep(for: .milliseconds(520))
                guard !Task.isCancelled, step == 6 else { return }
                SayPassHaptics.tap()
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    synthesisStep = stage
                }
            }
        }
    }

    // MARK: - Crash-Safe Live Warm-Up Speech Capture

    private func toggleWarmUpMic() {
        if warmUpRecording {
            stopWarmUpSession()
            let spoken = appState.speechCapture.liveTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
            if !spoken.isEmpty {
                triggerWarmUpUnlockSuccess(simulated: false)
            } else {
                warmUpStatusNote = "Tap the orb and say the phrase aloud, or tap Preview unlock."
            }
            return
        }

        guard warmUpStartTask == nil, !appState.speechCapture.isStarting else { return }
        SayPassHaptics.medium()
        appState.pronunciationSpeaker.stop()
        warmUpStatusNote = nil
        lastMatchedWordCount = 0
        appState.speechCapture.resetSession()

        warmUpStartTask = Task { @MainActor in
            defer { warmUpStartTask = nil }
            let started = await appState.speechCapture.startRecording(for: selectedLanguage, saveClip: false)
            guard !Task.isCancelled, step == 4, !warmUpUnlocked else {
                if started { appState.speechCapture.stopRecording(discardClip: true) }
                return
            }
            if started {
                warmUpRecording = true
                monitorWarmUpSpeech()
            } else {
                warmUpStatusNote = appState.speechCapture.errorMessage ?? "Microphone unavailable — tap Preview unlock below."
            }
        }
    }

    private func monitorWarmUpSpeech() {
        warmUpMonitorTask?.cancel()
        let warmUp = selectedLanguage.onboardingWarmUp
        warmUpMonitorTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled, step == 4, warmUpRecording, !warmUpUnlocked else { return }

                let transcript = appState.speechCapture.liveTranscript
                let normalized = transcript
                    .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                    .lowercased()

                let hitCount = warmUp.matchTokens.filter { token in
                    let norm = token
                        .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                        .lowercased()
                    return !norm.isEmpty && normalized.contains(norm)
                }.count

                if hitCount > lastMatchedWordCount {
                    lastMatchedWordCount = hitCount
                    SayPassHaptics.tap()
                }

                if hitCount >= 2 || (hitCount >= 1 && appState.speechCapture.elapsedSeconds >= 2) || (appState.speechCapture.elapsedSeconds >= 4 && !transcript.isEmpty) {
                    triggerWarmUpUnlockSuccess(simulated: false)
                    return
                }
            }
        }
    }

    private func stopWarmUpSession() {
        warmUpStartTask?.cancel()
        warmUpStartTask = nil
        warmUpMonitorTask?.cancel()
        warmUpMonitorTask = nil
        appState.pronunciationSpeaker.stop()
        if warmUpRecording || appState.speechCapture.isRecording {
            appState.speechCapture.stopRecording(discardClip: true)
        }
        warmUpRecording = false
    }

    private func triggerWarmUpUnlockSuccess(simulated: Bool) {
        stopWarmUpSession()
        if simulated {
            appState.speechCapture.setDemoTranscript(selectedLanguage.onboardingWarmUp.phrase, elapsed: 4)
        }
        SayPassHaptics.success()
        withAnimation(reduceMotion ? nil : .spring(response: 0.44, dampingFraction: 0.72)) {
            warmUpUnlocked = true
        }
    }

    private func cancelAllOnboardingTasks() {
        awakenTask?.cancel()
        languageAutoAdvanceTask?.cancel()
        odometerTask?.cancel()
        synthesisTask?.cancel()
    }

    private func finalizeOnboarding() {
        let cleaned = displayNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = cleaned.isEmpty ? "You" : cleaned

        appState.preferences.displayName = finalName
        appState.preferences.targetLanguage = selectedLanguage
        appState.preferences.fluencyTier = selectedTier

        var cfg = appState.shieldService.config
        cfg.lockHour = lockHour
        cfg.lockMinute = lockMinute
        cfg.simulatedBlockedAppNames = chosenPreviewApps
        appState.shieldService.config = cfg

        appState.circleService.syncCurrentUser(
            displayName: finalName,
            language: selectedLanguage,
            status: .locked,
            streak: 0
        )

        Task {
            await appState.completeOnboarding(modelContext: modelContext)
        }
    }

    private var formattedLockHour: String {
        let date = Calendar.current.date(from: DateComponents(hour: lockHour, minute: lockMinute)) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }

    #if DEBUG
    private func applyDebugOnboardingStepIfPresent() {
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-ui-onboarding-step"),
           idx + 1 < args.count,
           let forced = Int(args[idx + 1]),
           (0..<totalSteps).contains(forced) {
            step = forced
            if forced == 3 {
                animatedHours = projection.yearlyScrollHours
                animatedWords = projection.estimatedSpokenWordsPerYear
                showFluencyFlip = true
            } else if forced == 4 && args.contains("-ui-slammed") {
                impulseShieldSlammed = true
            } else if forced == 6 {
                synthesisStep = 3
            }
        }
    }
    #endif
}
