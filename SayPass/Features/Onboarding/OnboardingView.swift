import FamilyControls
import SwiftData
import SwiftUI

public struct OnboardingView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = 0
    @State private var movingForward = true

    // User choices collected across beats
    @State private var selectedLanguage: TargetLanguage = .spanish
    @State private var selectedTier: FluencyTier = .beginner
    @State private var scrollHabit: MorningScrollOption = .thirty
    @State private var chosenPreviewApps: [String] = ["TikTok", "Instagram", "YouTube"]
    @State private var displayNameInput = ""
    @State private var lockHour = 5
    @State private var lockMinute = 0
    @State private var lockTimeDate: Date = Calendar.current.date(from: DateComponents(hour: 5, minute: 0)) ?? .now
    @State private var showCustomTimePicker = false
    @State private var showActivityPicker = false

    // Beat 0 kinetic preview state
    @State private var splashUnlocked = false
    @State private var splashAppIndex = 0
    @State private var splashTask: Task<Void, Never>?

    // Beat 3 animated projection odometer
    @State private var animatedHours = 0
    @State private var animatedWords = 0
    @State private var projectionRevealed = false

    // Beat 4 live First Speaking Moment state
    @State private var warmUpRecording = false
    @State private var warmUpUnlocked = false
    @State private var warmUpStatusNote: String?
    @State private var warmUpMonitorTask: Task<Void, Never>?

    private let totalSteps = 7
    private let appChoices = ["TikTok", "Instagram", "YouTube", "X", "Reddit", "Snapchat", "Threads"]
    private let quickLockHours = [5, 6, 7]

    public init() {}

    private var primaryAppName: String {
        chosenPreviewApps.first ?? "TikTok"
    }

    private var projection: ScrollToFluencyProjection {
        ScrollToFluencyProjection(
            morningScrollMinutes: scrollHabit.rawValue,
            targetSpeakingSeconds: selectedTier.targetSpeakingSeconds
        )
    }

    private var stepTransition: AnyTransition {
        if reduceMotion { return .opacity }
        let insertion: Edge = movingForward ? .trailing : .leading
        let removal: Edge = movingForward ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: insertion).combined(with: .opacity),
            removal: .move(edge: removal).combined(with: .opacity)
        )
    }

    public var body: some View {
        ZStack {
            SayPassCanvas()

            VStack(spacing: 0) {
                if step > 0 {
                    topBar
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                        .padding(.bottom, 6)
                }

                ScrollView(showsIndicators: false) {
                    ZStack {
                        currentBeatView
                            .id(step)
                            .transition(stepTransition)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, step == 0 ? 32 : 12)
                    .padding(.bottom, 36)
                }
                .scrollDismissesKeyboard(.interactively)

                if step != totalSteps - 1 {
                    bottomActionArea
                        .padding(.horizontal, 24)
                        .padding(.top, 10)
                        .padding(.bottom, 22)
                        .background(SayPassTheme.canvas)
                }
            }
        }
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
            let args = ProcessInfo.processInfo.arguments
            if let idx = args.firstIndex(of: "-ui-onboarding-step"),
               idx + 1 < args.count,
               let forced = Int(args[idx + 1]),
               (0..<totalSteps).contains(forced) {
                step = forced
                if forced == 3 {
                    animatedHours = projection.yearlyScrollHours
                    animatedWords = projection.estimatedSpokenWordsPerYear
                    projectionRevealed = true
                }
            }
            #endif
            startSplashLoopIfNeeded()
        }
        .onChange(of: step) { _, newStep in
            if newStep == 0 {
                startSplashLoopIfNeeded()
            } else {
                splashTask?.cancel()
            }
            if newStep == 3 {
                runProjectionOdometer()
            }
            if newStep != 4 {
                stopWarmUpRecording()
            }
        }
        .onDisappear {
            splashTask?.cancel()
            stopWarmUpRecording()
        }
    }

    // MARK: - Top Navigation & Progress

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                goBack()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(SayPassTheme.textSecondary)
                    .frame(width: 44, height: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")

            HStack(spacing: 5) {
                ForEach(1..<totalSteps, id: \.self) { idx in
                    Capsule(style: .continuous)
                        .fill(idx <= step ? SayPassTheme.accent : SayPassTheme.surfaceElevated)
                        .frame(height: 3)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: step)
                }
            }

            Color.clear.frame(width: 24, height: 44)
        }
    }

    @ViewBuilder
    private var currentBeatView: some View {
        switch step {
        case 0: hookSplashBeat
        case 1: languageBeat
        case 2: scrollConfessionBeat
        case 3: projectionShockBeat
        case 4: firstSpeakingMomentBeat
        case 5: ritualTuneBeat
        default: pactSealBeat
        }
    }

    // MARK: - Beat 0: Kinetic Opening Hook

    private var hookSplashBeat: some View {
        let previewApps = ["TikTok", "Instagram", "YouTube"]
        let currentApp = previewApps[splashAppIndex % previewApps.count]

        return VStack(spacing: 34) {
            Spacer(minLength: 18)

            VStack(spacing: 22) {
                KineticAppUnlockPill(appName: currentApp, isUnlocked: splashUnlocked)

                PrecisionStudioDial(
                    status: splashUnlocked ? .unlocked : .locked,
                    centerPrimary: splashUnlocked ? "Unlocked" : "20s",
                    centerSecondary: splashUnlocked ? "Ready for today" : "Speak to lift lock",
                    progress: splashUnlocked ? 1.0 : 0.28,
                    isLiveSpeaking: false,
                    size: 214
                )

                VoiceCadenceWave(
                    levels: splashUnlocked
                        ? [0.22, 0.35, 0.58, 0.80, 0.92, 0.72, 0.88, 0.65, 0.44, 0.74, 0.90, 0.60, 0.42, 0.28, 0.22, 0.46, 0.76, 0.62, 0.38, 0.24]
                        : Array(repeating: 0.16, count: 20),
                    isActive: splashUnlocked,
                    tint: splashUnlocked ? SayPassTheme.sage : SayPassTheme.accent,
                    maxHeight: 36
                )
            }

            VStack(spacing: 12) {
                Text("Speak before you scroll.")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.textPrimary)
                    .multilineTextAlignment(.center)

                Text("Your distracting apps wait each morning until you speak aloud in your target language.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }
            .padding(.horizontal, 6)
        }
    }

    // MARK: - Beat 1: Language Picker

    private var languageBeat: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Which language are you claiming this year?")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.textPrimary)

                Text("You can switch languages anytime.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.textSecondary)
            }

            VStack(spacing: 0) {
                ForEach(Array(TargetLanguage.allCases.enumerated()), id: \.element.id) { idx, lang in
                    let isSelected = selectedLanguage == lang
                    Button {
                        SayPassHaptics.medium()
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                            selectedLanguage = lang
                        }
                    } label: {
                        HStack(spacing: 14) {
                            Text(lang.shortCode)
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(isSelected ? SayPassTheme.accent : SayPassTheme.textTertiary)
                                .frame(width: 28, alignment: .leading)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(lang.displayName)
                                    .font(.title3.weight(isSelected ? .semibold : .regular))
                                    .foregroundStyle(SayPassTheme.textPrimary)
                                Text(lang.nativeName)
                                    .font(.caption)
                                    .foregroundStyle(SayPassTheme.textSecondary)
                            }

                            Spacer()

                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(SayPassTheme.accent)
                            }
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 62)
                        .background(isSelected ? SayPassTheme.surface : Color.clear)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if idx < TargetLanguage.allCases.count - 1 {
                        Rectangle()
                            .fill(SayPassTheme.separator)
                            .frame(height: 0.5)
                            .padding(.leading, 58)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(SayPassTheme.separator, lineWidth: 0.5)
            )

            // Live native greeting whisper
            HStack(spacing: 10) {
                Image(systemName: "waveform")
                    .font(.subheadline)
                    .foregroundStyle(SayPassTheme.accent)
                Text("\"\(selectedLanguage.morningGreeting)\"")
                    .font(SayPassType.editorialSection)
                    .foregroundStyle(SayPassTheme.textPrimary)
                    .id(selectedLanguage.id)
                    .transition(.opacity)
            }
            .padding(.top, 4)
        }
    }

    // MARK: - Beat 2: Opal-Style Morning Scroll Confession

    private var scrollConfessionBeat: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Be honest—how long do you scroll before getting up?")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.textPrimary)

                Text("We use this to show what those exact minutes can become.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.textSecondary)
            }

            VStack(spacing: 10) {
                ForEach(MorningScrollOption.allCases) { option in
                    let selected = scrollHabit == option
                    Button {
                        SayPassHaptics.tap()
                        scrollHabit = option
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.label)
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(selected ? SayPassTheme.textPrimary : SayPassTheme.textPrimary)
                                Text(option.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(SayPassTheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(selected ? SayPassTheme.accent : SayPassTheme.textTertiary)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 60)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(selected ? SayPassTheme.surfaceElevated : SayPassTheme.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(selected ? SayPassTheme.accent.opacity(0.6) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Which apps pull you in first?")
                    .font(.headline)
                    .foregroundStyle(SayPassTheme.textPrimary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(appChoices, id: \.self) { app in
                        let isSelected = chosenPreviewApps.contains(app)
                        Button {
                            SayPassHaptics.tap()
                            toggleChosenApp(app)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: isSelected ? "lock.fill" : "plus")
                                    .font(.caption2.weight(.semibold))
                                Text(app)
                                    .font(.subheadline.weight(.medium))
                            }
                            .foregroundStyle(isSelected ? SayPassTheme.onAccent : SayPassTheme.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: 42)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? SayPassTheme.accent : SayPassTheme.surface)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Beat 3: The Shock Projection & Fluency Contrast

    private var projectionShockBeat: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Same mornings.\nDifferent year.")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.textPrimary)
            }

            // Loss aversion block — exact personal math
            VStack(alignment: .leading, spacing: 8) {
                Text("\(animatedHours) hours")
                    .font(.system(size: 52, weight: .semibold, design: .default).monospacedDigit())
                    .foregroundStyle(SayPassTheme.bypassTerracotta)
                    .contentTransition(.numericText())

                Text("spent on \(chosenPreviewApps.prefix(2).joined(separator: " & ").isEmpty ? "feeds" : chosenPreviewApps.prefix(2).joined(separator: " & ")) every year before your day starts — \(String(format: "%.1f", projection.yearlyScrollDays)) full days gone.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Rectangle()
                .fill(SayPassTheme.separator)
                .frame(height: 0.5)

            // Fluency transformation block — exact SayPass math
            VStack(alignment: .leading, spacing: 14) {
                Text("With a \(selectedTier.targetSpeakingSeconds)-second SayPass lock:")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.textSecondary)

                HStack(alignment: .firstTextBaseline, spacing: 24) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(projection.yearlyConversations)")
                            .font(.system(size: 40, weight: .semibold, design: .default).monospacedDigit())
                            .foregroundStyle(SayPassTheme.sage)
                        Text("real spoken days")
                            .font(.caption)
                            .foregroundStyle(SayPassTheme.textSecondary)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("~\(animatedWords.formatted())")
                            .font(.system(size: 40, weight: .semibold, design: .default).monospacedDigit())
                            .foregroundStyle(SayPassTheme.accent)
                            .contentTransition(.numericText())
                        Text("\(selectedLanguage.displayName) words aloud")
                            .font(.caption)
                            .foregroundStyle(SayPassTheme.textSecondary)
                    }
                }

                // Honest visual bar comparison
                VStack(alignment: .leading, spacing: 8) {
                    Text("Not one tap-flashcard quiz. Your actual voice, every morning.")
                        .font(.footnote)
                        .foregroundStyle(SayPassTheme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 4)
            }
        }
    }

    // MARK: - Beat 4: Speak-Style Live First Speaking Moment

    private var firstSpeakingMomentBeat: some View {
        let warmUp = selectedLanguage.onboardingWarmUp

        return VStack(spacing: 26) {
            VStack(spacing: 14) {
                KineticAppUnlockPill(appName: primaryAppName, isUnlocked: warmUpUnlocked)

                Text(warmUpUnlocked
                     ? "You just unlocked \(primaryAppName)."
                     : "Unlock \(primaryAppName) with your voice.")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.textPrimary)
                    .multilineTextAlignment(.center)

                Text(warmUpUnlocked
                     ? "That is the entire morning ritual—one real spoken moment, then your apps stay open all day."
                     : "Say this short \(selectedLanguage.displayName) opener out loud.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            // Anchored phrase card (zero anxiety: phrase + phonetic guide + English meaning)
            VStack(spacing: 10) {
                Text("\"\(warmUp.phrase)\"")
                    .font(SayPassType.editorialPrompt)
                    .foregroundStyle(warmUpUnlocked ? SayPassTheme.sage : SayPassTheme.textPrimary)
                    .multilineTextAlignment(.center)

                if let rom = warmUp.romanization {
                    Text(rom)
                        .font(.subheadline)
                        .foregroundStyle(SayPassTheme.accent)
                        .multilineTextAlignment(.center)
                }

                Text(warmUp.meaning)
                    .font(.footnote)
                    .foregroundStyle(SayPassTheme.textSecondary)
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(SayPassTheme.surface)
            )

            // Live mic button + real VoiceCadenceWave
            VStack(spacing: 16) {
                VoiceCadenceWave(
                    levels: appState.speechCapture.meterLevels,
                    isActive: warmUpRecording,
                    tint: warmUpUnlocked ? SayPassTheme.sage : SayPassTheme.accent,
                    maxHeight: 46
                )

                if !appState.speechCapture.liveTranscript.isEmpty {
                    Text(appState.speechCapture.liveTranscript)
                        .font(.subheadline)
                        .foregroundStyle(SayPassTheme.textPrimary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                } else if let note = warmUpStatusNote {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(SayPassTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }

                if !warmUpUnlocked {
                    Button {
                        toggleWarmUpMic()
                    } label: {
                        ZStack {
                            Circle()
                                .fill(warmUpRecording ? SayPassTheme.bypassTerracotta : SayPassTheme.accent)
                                .frame(width: 72, height: 72)

                            Image(systemName: warmUpRecording ? "stop.fill" : "mic.fill")
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(SayPassTheme.onAccent)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(warmUpRecording ? "Stop speaking" : "Tap to speak warm-up phrase")

                    Text(warmUpRecording ? "Listening — tap when done" : "Tap mic to try it live")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(SayPassTheme.textSecondary)

                    Button("In a quiet place? Preview unlock") {
                        triggerWarmUpUnlockSuccess(simulated: true)
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(SayPassTheme.textTertiary)
                    .frame(minHeight: 44)
                }
            }
        }
    }

    // MARK: - Beat 5: Quick Level, Reset Time & Name

    private var ritualTuneBeat: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Tune your morning lock.")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.textPrimary)

                Text("You get 1 weekly Emergency Bypass behind a 10-second hold—and your circle sees if you use it.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.textSecondary)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Fluency level")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.textSecondary)

                Picker("Fluency level", selection: $selectedTier) {
                    ForEach(FluencyTier.allCases) { tier in
                        Text(tier.displayName).tag(tier)
                    }
                }
                .pickerStyle(.segmented)

                Text(selectedTier.subtitle)
                    .font(.footnote)
                    .foregroundStyle(SayPassTheme.textSecondary)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Morning lock resets at")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.textSecondary)

                HStack(spacing: 8) {
                    ForEach(quickLockHours, id: \.self) { hr in
                        let isSelected = !showCustomTimePicker && lockHour == hr && lockMinute == 0
                        Button {
                            SayPassHaptics.tap()
                            showCustomTimePicker = false
                            lockHour = hr
                            lockMinute = 0
                        } label: {
                            Text("\(hr):00 AM")
                                .font(.subheadline.weight(.medium).monospacedDigit())
                                .foregroundStyle(isSelected ? SayPassTheme.onAccent : SayPassTheme.textSecondary)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(isSelected ? SayPassTheme.accent : SayPassTheme.surface)
                                )
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        SayPassHaptics.tap()
                        showCustomTimePicker.toggle()
                    } label: {
                        Text("Custom")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(showCustomTimePicker ? SayPassTheme.onAccent : SayPassTheme.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(showCustomTimePicker ? SayPassTheme.accent : SayPassTheme.surface)
                            )
                    }
                    .buttonStyle(.plain)
                }

                if showCustomTimePicker {
                    DatePicker("Custom reset time", selection: $lockTimeDate, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.compact)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(SayPassTheme.surface)
                        )
                        .onChange(of: lockTimeDate) { _, newValue in
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                            lockHour = comps.hour ?? 5
                            lockMinute = comps.minute ?? 0
                        }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Name for your Friend Circle")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.textSecondary)

                TextField("First name (optional)", text: $displayNameInput)
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(SayPassTheme.surface)
                    )
                    .foregroundStyle(SayPassTheme.textPrimary)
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

    // MARK: - Beat 6: Tactile Commitment Pact Finale

    private var pactSealBeat: some View {
        VStack(spacing: 28) {
            VStack(spacing: 8) {
                Text("Seal your morning pact.")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.textPrimary)
                    .multilineTextAlignment(.center)

                Text("One quiet commitment before your feeds.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            // Crisp architectural pact ledger
            VStack(spacing: 0) {
                pactRow(label: "Language", value: "\(selectedLanguage.displayName) · \(selectedTier.displayName)")
                pactDivider
                pactRow(label: "Daily ritual", value: "\(selectedTier.targetSpeakingSeconds)s spoken scenario")
                pactDivider
                pactRow(label: "Locked at", value: formattedLockHour)
                pactDivider
                pactRow(label: "Waiting apps", value: chosenPreviewApps.isEmpty ? "3 apps" : chosenPreviewApps.prefix(3).joined(separator: ", "))
                pactDivider
                pactRow(label: "Circle", value: "Morning Polyglots · SAY72K")
            }
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(SayPassTheme.surface)
            )

            HoldToSealPactButton(title: "Hold to lock in your morning") {
                finalizeOnboarding()
            }
            .padding(.top, 8)
        }
    }

    private func pactRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(SayPassTheme.textSecondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.medium).monospacedDigit())
                .foregroundStyle(SayPassTheme.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 48)
    }

    private var pactDivider: some View {
        Rectangle()
            .fill(SayPassTheme.separator)
            .frame(height: 0.5)
            .padding(.leading, 16)
    }

    // MARK: - Footer CTA

    private var bottomActionArea: some View {
        VStack(spacing: 10) {
            if step == 4 && !warmUpUnlocked {
                Button("Skip warm-up for now") {
                    goNext()
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(SayPassTheme.textTertiary)
                .frame(maxWidth: .infinity, minHeight: 44)
            } else {
                Button(primaryCTALabel) {
                    goNext()
                }
                .buttonStyle(
                    SayPassPrimaryButtonStyle(
                        fill: (step == 4 && warmUpUnlocked) ? SayPassTheme.sage : SayPassTheme.accent
                    )
                )
            }
        }
    }

    private var primaryCTALabel: String {
        switch step {
        case 0: "Get Started"
        case 3: "Try It Live"
        case 4: warmUpUnlocked ? "Continue" : "Skip Warm-Up"
        default: "Continue"
        }
    }

    // MARK: - Actions & Animations

    private func goNext() {
        SayPassHaptics.tap()
        movingForward = true
        withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.88)) {
            step = min(totalSteps - 1, step + 1)
        }
    }

    private func goBack() {
        SayPassHaptics.tap()
        movingForward = false
        withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.88)) {
            step = max(0, step - 1)
        }
    }

    private func toggleChosenApp(_ name: String) {
        if chosenPreviewApps.contains(name) {
            if chosenPreviewApps.count > 1 {
                chosenPreviewApps.removeAll { $0 == name }
            }
        } else {
            chosenPreviewApps.append(name)
        }
    }

    private func startSplashLoopIfNeeded() {
        splashTask?.cancel()
        guard step == 0 else { return }
        splashTask = Task { @MainActor in
            while !Task.isCancelled && step == 0 {
                splashUnlocked = false
                try? await Task.sleep(for: .milliseconds(1600))
                if Task.isCancelled || step != 0 { break }
                withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.78)) {
                    splashUnlocked = true
                }
                try? await Task.sleep(for: .milliseconds(1800))
                if Task.isCancelled || step != 0 { break }
                splashAppIndex += 1
            }
        }
    }

    private func runProjectionOdometer() {
        let targetHours = projection.yearlyScrollHours
        let targetWords = projection.estimatedSpokenWordsPerYear
        if reduceMotion {
            animatedHours = targetHours
            animatedWords = targetWords
            projectionRevealed = true
            return
        }
        animatedHours = 0
        animatedWords = 0
        Task { @MainActor in
            let frames = 14
            for i in 1...frames {
                try? await Task.sleep(for: .milliseconds(45))
                if step != 3 { return }
                let t = Double(i) / Double(frames)
                let eased = 1 - pow(1 - t, 3)
                withAnimation(.easeOut(duration: 0.08)) {
                    animatedHours = Int((Double(targetHours) * eased).rounded())
                    animatedWords = Int((Double(targetWords) * eased).rounded())
                }
                if i == 5 || i == 10 || i == frames {
                    SayPassHaptics.tap()
                }
            }
            projectionRevealed = true
        }
    }

    private func toggleWarmUpMic() {
        if warmUpRecording {
            stopWarmUpRecording()
            let spoken = appState.speechCapture.liveTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
            if !spoken.isEmpty {
                triggerWarmUpUnlockSuccess(simulated: false)
            } else {
                warmUpStatusNote = "Tap the mic and say the phrase aloud, or tap Preview unlock."
            }
            return
        }

        SayPassHaptics.medium()
        warmUpStatusNote = nil
        appState.speechCapture.resetSession()

        Task {
            let started = await appState.speechCapture.startRecording(for: selectedLanguage)
            if started {
                warmUpRecording = true
                monitorWarmUpSpeech()
            } else {
                warmUpStatusNote = appState.speechCapture.errorMessage ?? "Microphone unavailable — use Preview unlock below."
            }
        }
    }

    private func monitorWarmUpSpeech() {
        warmUpMonitorTask?.cancel()
        let warmUp = selectedLanguage.onboardingWarmUp
        warmUpMonitorTask = Task { @MainActor in
            while !Task.isCancelled && warmUpRecording && !warmUpUnlocked {
                try? await Task.sleep(for: .milliseconds(220))
                let transcript = appState.speechCapture.liveTranscript.lowercased()
                let normalized = transcript.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                let matched = warmUp.matchTokens.contains { token in
                    let normToken = token.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                    return normalized.contains(normToken)
                }
                if matched || appState.speechCapture.elapsedSeconds >= 4 && !transcript.isEmpty {
                    triggerWarmUpUnlockSuccess(simulated: false)
                    break
                }
            }
        }
    }

    private func stopWarmUpRecording() {
        warmUpMonitorTask?.cancel()
        warmUpMonitorTask = nil
        if warmUpRecording {
            appState.speechCapture.stopRecording(discardClip: true)
            warmUpRecording = false
        }
    }

    private func triggerWarmUpUnlockSuccess(simulated: Bool) {
        stopWarmUpRecording()
        if simulated {
            appState.speechCapture.setDemoTranscript(selectedLanguage.onboardingWarmUp.phrase, elapsed: 4)
        }
        SayPassHaptics.success()
        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.72)) {
            warmUpUnlocked = true
        }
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
}
