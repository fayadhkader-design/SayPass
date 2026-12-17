import SwiftData
import SwiftUI

/// Silent-safe, anti-cheese 4-choice Rapid Recall Sprint unlock mode.
/// Clears 5 unique phrases to lift the morning Shield; wrong taps shake, reveal
/// the right answer for 1.2s with inputs locked, and re-queue that card 2 slots later.
public struct QuickQuizUnlockView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let language: TargetLanguage
    public let tier: FluencyTier
    public let isVoluntaryPractice: Bool
    public let customSeeds: [VaultPhraseSeed]

    @State private var engine: QuizSprintEngine
    @State private var selectedOptionIndex: Int?
    @State private var lastWasCorrect: Bool?
    @State private var isCoolingDown = false
    @State private var shakeTrigger = false
    @State private var feedbackBanner: String?
    @State private var advanceTask: Task<Void, Never>?
    @State private var didComplete = false
    @State private var savedFavoriteIDs: Set<String> = []

    public init(
        language: TargetLanguage,
        tier: FluencyTier,
        isVoluntaryPractice: Bool = false,
        customSeeds: [VaultPhraseSeed] = []
    ) {
        self.language = language
        self.tier = tier
        self.isVoluntaryPractice = isVoluntaryPractice
        self.customSeeds = customSeeds
        let deck = ChallengeDeckBuilder.makeQuizDeck(
            for: language,
            tier: tier,
            count: 5,
            prioritizing: customSeeds
        )
        _engine = State(initialValue: QuizSprintEngine(cards: deck, targetCount: min(5, max(1, deck.count))))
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

                if didComplete {
                    completionStage
                } else if let card = engine.currentCard {
                    quizStage(card)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onDisappear {
            advanceTask?.cancel()
            appState.pronunciationSpeaker.stop()
        }
    }

    // MARK: - Top Bar (Minimal Quiet Studio Chrome)

    private var topBar: some View {
        HStack {
            Button {
                SayPassHaptics.tap()
                advanceTask?.cancel()
                appState.pronunciationSpeaker.stop()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.medium))
                    .foregroundStyle(SayPassTheme.studioSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close Quick Quiz")

            Spacer()

            // Minimal mastery dots (5/5 unique phrases)
            HStack(spacing: 7) {
                ForEach(0..<engine.targetCount, id: \.self) { idx in
                    Circle()
                        .fill(idx < engine.clearedCount ? SayPassTheme.studioSage : SayPassTheme.studioElevated)
                        .frame(width: idx == engine.clearedCount ? 10 : 8, height: idx == engine.clearedCount ? 10 : 8)
                        .overlay(
                            Circle()
                                .stroke(idx == engine.clearedCount ? SayPassTheme.studioAmber : Color.clear, lineWidth: 1.5)
                        )
                        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.72), value: engine.clearedCount)
                }
            }

            Spacer()

            // Escalating combo pill (hidden on 0/1 to avoid noise)
            Group {
                if engine.combo >= 2 {
                    Text(engine.combo >= engine.targetCount ? "\(engine.combo)x PERFECT" : "\(engine.combo)x")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(Color(red: 0.07, green: 0.06, blue: 0.05))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(engine.combo >= 4 ? SayPassTheme.studioSage : SayPassTheme.studioAmber)
                        )
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                } else {
                    Text("\(engine.clearedCount)/\(engine.targetCount)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(SayPassTheme.studioSecondary)
                        .frame(minWidth: 44, alignment: .trailing)
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.7), value: engine.combo)
        }
    }

    // MARK: - Active Quiz Card Stage

    private func quizStage(_ card: QuizCard) -> some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    // Prompt Card
                    VStack(spacing: 14) {
                        Text(card.topicTag.uppercased())
                            .font(.caption2.weight(.semibold))
                            .tracking(1.0)
                            .foregroundStyle(SayPassTheme.studioSecondary)

                        Text(card.phrase)
                            .font(SayPassType.editorialPrompt)
                            .foregroundStyle(SayPassTheme.studioInk)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)

                        if let rom = card.romanization, !rom.isEmpty {
                            Text(rom)
                                .font(.caption)
                                .foregroundStyle(SayPassTheme.studioAmber.opacity(0.9))
                                .multilineTextAlignment(.center)
                        }

                        HStack(spacing: 8) {
                            Button {
                                SayPassHaptics.tap()
                                appState.pronunciationSpeaker.speak(card.phrase, language: card.language)
                            } label: {
                                Label("Hear phrase", systemImage: "speaker.wave.2")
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
                                appState.pronunciationSpeaker.speak(card.phrase, language: card.language, slow: true)
                            } label: {
                                Text("0.8×")
                                    .font(.caption.weight(.medium).monospacedDigit())
                                    .foregroundStyle(SayPassTheme.studioSecondary)
                                    .padding(.horizontal, 11)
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
                    .padding(.horizontal, 20)
                    .padding(.vertical, 26)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(SayPassTheme.studioSurface)
                    )
                    .id(card.id + "-\(engine.totalAttempts)")

                    // 4 Tactile Choices
                    VStack(spacing: 10) {
                        ForEach(Array(card.options.enumerated()), id: \.offset) { idx, option in
                            optionButton(idx: idx, text: option, card: card)
                        }
                    }
                    .offset(x: shakeTrigger ? -8 : 0)

                    if let note = feedbackBanner {
                        Text(note)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(lastWasCorrect == true ? SayPassTheme.studioSage : SayPassTheme.studioAmber)
                            .multilineTextAlignment(.center)
                            .transition(.opacity)
                    } else {
                        Text("Pick the matching meaning · misses re-queue automatically")
                            .font(.caption)
                            .foregroundStyle(SayPassTheme.textTertiary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 32)
            }
        }
    }

    private func optionButton(idx: Int, text: String, card: QuizCard) -> some View {
        let isPicked = selectedOptionIndex == idx
        let isCorrectChoice = idx == card.correctIndex
        let showCorrectReveal = isCoolingDown && isCorrectChoice
        let showWrongPick = isCoolingDown && isPicked && !isCorrectChoice

        let fillColor: Color = {
            if showCorrectReveal { return SayPassTheme.studioSage.opacity(0.18) }
            if showWrongPick { return SayPassTheme.bypassTerracotta.opacity(0.18) }
            return SayPassTheme.studioSurface
        }()

        let borderColor: Color = {
            if showCorrectReveal { return SayPassTheme.studioSage }
            if showWrongPick { return SayPassTheme.bypassTerracotta }
            return SayPassTheme.studioInk.opacity(0.08)
        }()

        return Button {
            handleSelection(idx, for: card)
        } label: {
            HStack(spacing: 12) {
                Text(text)
                    .font(.body.weight(.medium))
                    .foregroundStyle(SayPassTheme.studioInk)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                if showCorrectReveal {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(SayPassTheme.studioSage)
                } else if showWrongPick {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(SayPassTheme.bypassTerracotta)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(fillColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(borderColor, lineWidth: showCorrectReveal || showWrongPick ? 1.5 : 1)
            )
        }
        .buttonStyle(SpringTactileButtonStyle())
        .disabled(isCoolingDown)
    }

    // MARK: - Completion Unlock Ceremony

    private var completionStage: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    if !isVoluntaryPractice {
                        KineticAppUnlockPill(appName: primaryAppName, isUnlocked: true)
                    }

                    VStack(spacing: 8) {
                        Text(isVoluntaryPractice ? "Review Complete" : "SayPass Earned")
                            .font(SayPassType.editorialHero)
                            .foregroundStyle(SayPassTheme.studioInk)

                        Text("\(engine.clearedCount)/\(engine.targetCount) mastered · \(engine.accuracyPercent)% accuracy · \(engine.bestCombo)x best combo")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(SayPassTheme.studioSecondary)
                            .multilineTextAlignment(.center)
                    }

                    // Auto-saved phrases with 1-tap Star to Favorite
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Added to your Phrase Vault")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(SayPassTheme.studioSecondary)

                        VStack(spacing: 0) {
                            ForEach(Array(engine.clearedSeeds.enumerated()), id: \.element.id) { idx, seed in
                                let isStarred = savedFavoriteIDs.contains(seed.id)
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(seed.phrase)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(SayPassTheme.studioInk)
                                        Text(seed.meaning)
                                            .font(.caption)
                                            .foregroundStyle(SayPassTheme.studioSecondary)
                                    }

                                    Spacer()

                                    Button {
                                        SayPassHaptics.tap()
                                        if isStarred {
                                            savedFavoriteIDs.remove(seed.id)
                                        } else {
                                            savedFavoriteIDs.insert(seed.id)
                                        }
                                        appState.phraseVault.setFavorite(id: seed.id, isFavorite: savedFavoriteIDs.contains(seed.id))
                                    } label: {
                                        Image(systemName: isStarred ? "star.fill" : "star")
                                            .font(.subheadline)
                                            .foregroundStyle(isStarred ? SayPassTheme.studioAmber : SayPassTheme.textTertiary)
                                            .frame(width: 36, height: 36)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)

                                if idx < engine.clearedSeeds.count - 1 {
                                    Rectangle()
                                        .fill(SayPassTheme.studioInk.opacity(0.08))
                                        .frame(height: 0.5)
                                        .padding(.leading, 14)
                                }
                            }
                        }
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(SayPassTheme.studioSurface)
                        )
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 20)
                .padding(.bottom, 32)
            }

            Button {
                finalizeAndDismiss()
            } label: {
                Label(
                    isVoluntaryPractice ? "Done" : "Unlock \(primaryAppName)",
                    systemImage: isVoluntaryPractice ? "checkmark" : "lock.open.fill"
                )
            }
            .buttonStyle(
                SayPassPrimaryButtonStyle(
                    fill: SayPassTheme.studioSage,
                    ink: Color(red: 0.07, green: 0.06, blue: 0.05)
                )
            )
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 22)
        }
    }

    // MARK: - Anti-Cheese Interaction Logic

    private func handleSelection(_ index: Int, for card: QuizCard) {
        guard !isCoolingDown else { return }
        selectedOptionIndex = index
        isCoolingDown = true

        let isCorrect = (index == card.correctIndex)
        lastWasCorrect = isCorrect

        if isCorrect {
            // Escalating combo haptics
            switch engine.combo + 1 {
            case 1: SayPassHaptics.tap()
            case 2, 3: SayPassHaptics.medium()
            default: SayPassHaptics.success()
            }
            feedbackBanner = engine.combo + 1 >= 3 ? "Clean streak · \(engine.combo + 1)x combo" : "Spot on"
        } else {
            SayPassHaptics.warning()
            feedbackBanner = "Study the right meaning — this card comes back in 2 turns"
            if !reduceMotion {
                withAnimation(.spring(response: 0.12, dampingFraction: 0.25)) {
                    shakeTrigger = true
                }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(220))
                    shakeTrigger = false
                }
            }
        }

        // 1.2s mandatory correction beat on wrong tap; brisk 0.45s transition on right tap
        let delayMs = isCorrect ? 450 : 1_200
        advanceTask?.cancel()
        advanceTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(delayMs))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84)) {
                _ = engine.submit(optionIndex: index)
                selectedOptionIndex = nil
                lastWasCorrect = nil
                feedbackBanner = nil
                isCoolingDown = false
                if engine.isComplete {
                    appState.phraseVault.recordChallengeResults(
                        cleared: engine.clearedSeeds,
                        missed: engine.missedSeeds
                    )
                    SayPassHaptics.success()
                    didComplete = true
                }
            }
        }
    }

    private func finalizeAndDismiss() {
        SayPassHaptics.success()
        if isVoluntaryPractice {
            dismiss()
            return
        }
        Task {
            await appState.completeChallengeUnlock(
                mode: .quizSprint,
                language: language,
                tier: tier,
                score: engine.accuracyPercent,
                clearedPhrases: engine.clearedSeeds,
                missedPhrases: engine.missedSeeds,
                summaryTitle: "Quick Quiz · \(engine.clearedCount)/\(engine.targetCount)",
                modelContext: modelContext
            )
            dismiss()
        }
    }
}
