import SwiftData
import SwiftUI

/// Silent-safe, zero-cheese sentence assembly challenge ("Build the Phrase").
/// Users tap scrambled target-language tiles into the exact order across 3 phrases
/// to earn their daily unlock—ideal for quiet rooms and Japanese/Korean scripts.
public struct PhraseBuilderUnlockView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let language: TargetLanguage
    public let tier: FluencyTier
    public let isVoluntaryPractice: Bool

    @State private var cards: [PhraseBuilderCard]
    @State private var currentIndex = 0
    @State private var placedTiles: [PhraseTileToken] = []
    @State private var availableTiles: [PhraseTileToken] = []
    @State private var feedbackState: FeedbackState = .idle
    @State private var mistakesCount = 0
    @State private var missedSeeds: [VaultPhraseSeed] = []
    @State private var clearedSeeds: [VaultPhraseSeed] = []
    @State private var showHint = false
    @State private var didComplete = false
    @State private var advanceTask: Task<Void, Never>?

    private enum FeedbackState: Equatable {
        case idle
        case correct
        case wrong
    }

    public init(language: TargetLanguage, tier: FluencyTier, isVoluntaryPractice: Bool = false) {
        self.language = language
        self.tier = tier
        self.isVoluntaryPractice = isVoluntaryPractice
        let deck = ChallengeDeckBuilder.makePhraseBuilderDeck(for: language, tier: tier, count: 3)
        _cards = State(initialValue: deck)
        _availableTiles = State(initialValue: deck.first?.scrambledTiles ?? [])
    }

    private var currentCard: PhraseBuilderCard? {
        cards.indices.contains(currentIndex) ? cards[currentIndex] : nil
    }

    private var primaryAppName: String {
        appState.shieldService.config.simulatedBlockedAppNames.first ?? "Apps"
    }

    private var accuracyPercent: Int {
        let total = max(1, clearedSeeds.count + mistakesCount)
        return max(50, Int((Double(clearedSeeds.count) / Double(total) * 100.0).rounded()))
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
                } else if let card = currentCard {
                    builderStage(card)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onDisappear {
            advanceTask?.cancel()
            appState.pronunciationSpeaker.stop()
        }
    }

    // MARK: - Top Bar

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
            .accessibilityLabel("Close Phrase Builder")

            Spacer()

            HStack(spacing: 8) {
                ForEach(0..<max(1, cards.count), id: \.self) { idx in
                    Capsule(style: .continuous)
                        .fill(idx < currentIndex || didComplete ? SayPassTheme.studioSage : (idx == currentIndex ? SayPassTheme.studioAmber : SayPassTheme.studioElevated))
                        .frame(width: idx == currentIndex ? 22 : 10, height: 6)
                        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.78), value: currentIndex)
                }
            }

            Spacer()

            Text("\(min(currentIndex + (didComplete ? 1 : 0), cards.count))/\(cards.count)")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(SayPassTheme.studioSecondary)
                .frame(minWidth: 44, alignment: .trailing)
        }
    }

    // MARK: - Active Builder Stage

    private func builderStage(_ card: PhraseBuilderCard) -> some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    // Prompt Meaning Card
                    VStack(spacing: 12) {
                        Text("BUILD IN \(language.displayName.uppercased())")
                            .font(.caption2.weight(.semibold))
                            .tracking(1.0)
                            .foregroundStyle(SayPassTheme.studioSecondary)

                        Text("\"\(card.seed.meaning)\"")
                            .font(SayPassType.editorialPrompt)
                            .foregroundStyle(SayPassTheme.studioInk)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 10) {
                            Button {
                                SayPassHaptics.tap()
                                appState.pronunciationSpeaker.speak(card.seed.phrase, language: language)
                            } label: {
                                Label("Hear audio", systemImage: "speaker.wave.2")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(SayPassTheme.studioInk)
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 32)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(SayPassTheme.studioElevated)
                                    )
                            }
                            .buttonStyle(SpringTactileButtonStyle())

                            if let rom = card.seed.romanization, !rom.isEmpty {
                                Button {
                                    SayPassHaptics.tap()
                                    withAnimation(.easeOut(duration: 0.2)) { showHint.toggle() }
                                } label: {
                                    Text(showHint ? "Hide hint" : "Hint")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(showHint ? SayPassTheme.studioAmber : SayPassTheme.studioSecondary)
                                        .padding(.horizontal, 12)
                                        .frame(minHeight: 32)
                                        .background(
                                            Capsule(style: .continuous)
                                                .fill(SayPassTheme.studioElevated.opacity(0.7))
                                        )
                                }
                                .buttonStyle(SpringTactileButtonStyle())
                            }
                        }

                        if showHint, let rom = card.seed.romanization, !rom.isEmpty {
                            Text(rom)
                                .font(.caption)
                                .foregroundStyle(SayPassTheme.studioAmber.opacity(0.9))
                                .multilineTextAlignment(.center)
                                .transition(.opacity)
                        }
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(SayPassTheme.studioSurface)
                    )

                    // Answer Assembly Tray
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Your sentence")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(SayPassTheme.studioSecondary)
                            Spacer()
                            if !placedTiles.isEmpty && feedbackState != .correct {
                                Button("Clear") {
                                    SayPassHaptics.tap()
                                    resetCurrentTray(for: card)
                                }
                                .font(.caption.weight(.medium))
                                .foregroundStyle(SayPassTheme.textTertiary)
                            }
                        }

                        ZStack {
                            if placedTiles.isEmpty {
                                Text("Tap tiles below in order")
                                    .font(.subheadline)
                                    .foregroundStyle(SayPassTheme.textTertiary)
                                    .frame(maxWidth: .infinity, minHeight: 74)
                            } else {
                                KaraokeFlowLayout(horizontalSpacing: 8, verticalSpacing: 10) {
                                    ForEach(placedTiles) { tile in
                                        Button {
                                            removeTile(tile)
                                        } label: {
                                            Text(tile.text)
                                                .font(.body.weight(.medium))
                                                .foregroundStyle(feedbackState == .correct ? Color(red: 0.07, green: 0.06, blue: 0.05) : SayPassTheme.studioInk)
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 10)
                                                .background(
                                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                        .fill(feedbackState == .correct ? SayPassTheme.studioSage : SayPassTheme.studioElevated)
                                                )
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                        .stroke(
                                                            feedbackState == .wrong
                                                                ? SayPassTheme.bypassTerracotta
                                                                : (feedbackState == .correct ? SayPassTheme.studioSage : SayPassTheme.studioAmber.opacity(0.45)),
                                                            lineWidth: 1.25
                                                        )
                                                )
                                        }
                                        .buttonStyle(SpringTactileButtonStyle())
                                        .disabled(feedbackState == .correct)
                                    }
                                }
                                .padding(.vertical, 14)
                                .padding(.horizontal, 12)
                                .frame(maxWidth: .infinity, minHeight: 74)
                            }
                        }
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(SayPassTheme.studioSurface.opacity(0.7))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(
                                    feedbackState == .wrong
                                        ? SayPassTheme.bypassTerracotta.opacity(0.75)
                                        : (feedbackState == .correct ? SayPassTheme.studioSage.opacity(0.7) : SayPassTheme.studioInk.opacity(0.08)),
                                    lineWidth: 1
                                )
                        )
                    }

                    // Scrambled Word Bank
                    KaraokeFlowLayout(horizontalSpacing: 9, verticalSpacing: 10) {
                        ForEach(availableTiles) { tile in
                            Button {
                                placeTile(tile)
                            } label: {
                                Text(tile.text)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(SayPassTheme.studioInk)
                                    .padding(.horizontal, 15)
                                    .padding(.vertical, 11)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(SayPassTheme.studioSurface)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(SayPassTheme.studioInk.opacity(0.12), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(SpringTactileButtonStyle())
                            .disabled(feedbackState == .correct)
                        }
                    }
                    .padding(.top, 4)

                    if feedbackState == .wrong {
                        Text("Not quite in order — tap any tile above to adjust and try again.")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(SayPassTheme.bypassTerracotta)
                            .multilineTextAlignment(.center)
                    } else if feedbackState == .correct {
                        Text("Clean match · \(card.seed.phrase)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(SayPassTheme.studioSage)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }

            // Bottom Check CTA
            Button {
                checkAnswer(for: card)
            } label: {
                Text(feedbackState == .correct ? "Nice!" : "Check Sentence")
            }
            .disabled(!availableTiles.isEmpty || feedbackState == .correct)
            .buttonStyle(
                SayPassPrimaryButtonStyle(
                    fill: availableTiles.isEmpty
                        ? (feedbackState == .correct ? SayPassTheme.studioSage : SayPassTheme.studioAmber)
                        : SayPassTheme.studioElevated,
                    ink: availableTiles.isEmpty ? Color(red: 0.07, green: 0.06, blue: 0.05) : SayPassTheme.studioSecondary
                )
            )
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 22)
        }
    }

    // MARK: - Completion Stage

    private var completionStage: some View {
        VStack(spacing: 24) {
            Spacer()

            if !isVoluntaryPractice {
                KineticAppUnlockPill(appName: primaryAppName, isUnlocked: true)
            }

            VStack(spacing: 8) {
                Text(isVoluntaryPractice ? "Sentences Mastered" : "SayPass Earned")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.studioInk)

                Text("\(clearedSeeds.count) \(language.displayName) phrases built · \(accuracyPercent)% accuracy")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(SayPassTheme.studioSecondary)
            }

            Spacer()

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
            .padding(.bottom, 22)
        }
    }

    // MARK: - Actions

    private func placeTile(_ tile: PhraseTileToken) {
        SayPassHaptics.tap()
        feedbackState = .idle
        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.78)) {
            availableTiles.removeAll { $0.id == tile.id }
            placedTiles.append(tile)
        }
    }

    private func removeTile(_ tile: PhraseTileToken) {
        SayPassHaptics.tap()
        feedbackState = .idle
        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.78)) {
            placedTiles.removeAll { $0.id == tile.id }
            availableTiles.append(tile)
        }
    }

    private func resetCurrentTray(for card: PhraseBuilderCard) {
        feedbackState = .idle
        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.8)) {
            placedTiles = []
            availableTiles = card.scrambledTiles
        }
    }

    private func checkAnswer(for card: PhraseBuilderCard) {
        if card.isCorrectOrder(placedTiles) {
            SayPassHaptics.success()
            feedbackState = .correct
            if !clearedSeeds.contains(where: { $0.id == card.seed.id }) {
                clearedSeeds.append(card.seed)
            }
            appState.pronunciationSpeaker.speak(card.seed.phrase, language: language)

            advanceTask?.cancel()
            advanceTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(950))
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.84)) {
                    if currentIndex + 1 < cards.count {
                        currentIndex += 1
                        placedTiles = []
                        availableTiles = cards[currentIndex].scrambledTiles
                        feedbackState = .idle
                        showHint = false
                    } else {
                        appState.phraseVault.recordChallengeResults(cleared: clearedSeeds, missed: missedSeeds)
                        didComplete = true
                    }
                }
            }
        } else {
            SayPassHaptics.warning()
            mistakesCount += 1
            if !missedSeeds.contains(where: { $0.id == card.seed.id }) {
                missedSeeds.append(card.seed)
            }
            withAnimation(.easeOut(duration: 0.2)) {
                feedbackState = .wrong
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
                mode: .phraseBuilder,
                language: language,
                tier: tier,
                score: accuracyPercent,
                clearedPhrases: clearedSeeds,
                missedPhrases: missedSeeds,
                summaryTitle: "Phrase Builder · \(clearedSeeds.count) sentences",
                modelContext: modelContext
            )
            dismiss()
        }
    }
}
