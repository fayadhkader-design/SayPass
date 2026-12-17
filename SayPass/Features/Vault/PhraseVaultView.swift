import SwiftUI

/// Personal Phrase Vault with 3-segment SRS mastery rings, Mistake filters,
/// 1-tap natural audio playback, and a voluntary 60-second Flip-Flashcard deck.
public struct PhraseVaultView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedFilter: VaultFilter = .all
    @State private var showFlashcardSession = false
    @State private var showMistakeQuiz = false

    public init() {}

    private var language: TargetLanguage {
        appState.preferences.targetLanguage
    }

    private var tier: FluencyTier {
        appState.preferences.fluencyTier
    }

    private var filteredEntries: [VaultPhraseEntry] {
        appState.phraseVault.entries(for: language, filter: selectedFilter)
    }

    private var allEntries: [VaultPhraseEntry] {
        appState.phraseVault.entries(for: language, filter: .all)
    }

    private var mistakesCount: Int {
        appState.phraseVault.mistakesCount(for: language)
    }

    private var masteredCount: Int {
        appState.phraseVault.masteredCount(for: language)
    }

    public var body: some View {
        ZStack {
            SayPassCanvas()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    vaultStatsHeader
                    practiceLaunchRow
                    filterChipsRow

                    if filteredEntries.isEmpty {
                        emptyFilterState
                    } else {
                        phraseLedger
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 44)
            }
        }
        .navigationTitle("Phrase Vault")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    appState.pronunciationSpeaker.stop()
                    dismiss()
                }
            }
        }
        .onAppear {
            appState.phraseVault.ensureStarterPhrases(for: language, tier: tier)
        }
        .onDisappear {
            appState.pronunciationSpeaker.stop()
        }
        .fullScreenCover(isPresented: $showFlashcardSession) {
            VaultFlashcardReviewView(
                language: language,
                entries: Array(allEntries.prefix(8))
            )
        }
        .fullScreenCover(isPresented: $showMistakeQuiz) {
            QuickQuizUnlockView(
                language: language,
                tier: tier,
                isVoluntaryPractice: true,
                customSeeds: appState.phraseVault.reviewSeeds(for: language, limit: 5)
            )
        }
    }

    // MARK: - Header Stats

    private var vaultStatsHeader: some View {
        HStack(spacing: 0) {
            statCell(value: "\(allEntries.count)", label: "\(language.displayName) saved")
            statCell(value: "\(masteredCount)", label: "Mastered")
            statCell(
                value: "\(mistakesCount)",
                label: "Needs review",
                tint: mistakesCount > 0 ? SayPassTheme.accent : SayPassTheme.textPrimary
            )
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(SayPassTheme.surface)
        )
    }

    private func statCell(value: String, label: String, tint: Color = SayPassTheme.textPrimary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(SayPassType.statNumeral)
                .foregroundStyle(tint)
            Text(label)
                .font(.caption)
                .foregroundStyle(SayPassTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Quick Practice Actions

    private var practiceLaunchRow: some View {
        HStack(spacing: 10) {
            Button {
                SayPassHaptics.medium()
                showFlashcardSession = true
            } label: {
                Label("Flip Flashcards", systemImage: "rectangle.on.rectangle.angled")
            }
            .buttonStyle(SayPassPrimaryButtonStyle())
            .disabled(allEntries.isEmpty)

            if mistakesCount > 0 {
                Button {
                    SayPassHaptics.tap()
                    showMistakeQuiz = true
                } label: {
                    Label("Fix (\(mistakesCount))", systemImage: "arrow.triangle.2.circlepath")
                }
                .buttonStyle(SayPassSecondaryButtonStyle())
            }
        }
    }

    // MARK: - Filter Pills

    private var filterChipsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(VaultFilter.allCases) { filter in
                    let isSelected = selectedFilter == filter
                    Button {
                        SayPassHaptics.tap()
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                            selectedFilter = filter
                        }
                    } label: {
                        Text(filterLabel(filter))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isSelected ? SayPassTheme.onAccent : SayPassTheme.textSecondary)
                            .padding(.horizontal, 13)
                            .frame(minHeight: 34)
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

    private func filterLabel(_ filter: VaultFilter) -> String {
        if filter == .needsReview && mistakesCount > 0 {
            return "Fix Mistakes (\(mistakesCount))"
        }
        return filter.label
    }

    // MARK: - Phrase Ledger

    private var phraseLedger: some View {
        VStack(spacing: 0) {
            ForEach(Array(filteredEntries.enumerated()), id: \.element.id) { idx, entry in
                HStack(spacing: 12) {
                    MasteryArcBadge(level: entry.masteryLevel, needsReview: entry.needsReview)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.phrase)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(SayPassTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)

                        if let rom = entry.romanization, !rom.isEmpty {
                            Text(rom)
                                .font(.caption2)
                                .foregroundStyle(SayPassTheme.accent)
                        }

                        Text(entry.meaning)
                            .font(.caption)
                            .foregroundStyle(SayPassTheme.textSecondary)
                    }

                    Spacer(minLength: 6)

                    HStack(spacing: 4) {
                        Button {
                            SayPassHaptics.tap()
                            appState.pronunciationSpeaker.speak(entry.phrase, language: entry.language)
                        } label: {
                            Image(systemName: "speaker.wave.2")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(SayPassTheme.textSecondary)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(SayPassTheme.surfaceElevated))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Play pronunciation")

                        Button {
                            SayPassHaptics.tap()
                            appState.phraseVault.toggleFavorite(id: entry.id)
                        } label: {
                            Image(systemName: entry.isFavorite ? "star.fill" : "star")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(entry.isFavorite ? SayPassTheme.accent : SayPassTheme.textTertiary)
                                .frame(width: 34, height: 34)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(entry.isFavorite ? "Remove from saved" : "Save phrase")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)

                if idx < filteredEntries.count - 1 {
                    Rectangle()
                        .fill(SayPassTheme.separator)
                        .frame(height: 0.5)
                        .padding(.leading, 54)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(SayPassTheme.surface)
        )
    }

    private var emptyFilterState: some View {
        VStack(spacing: 8) {
            Text("Nothing here yet")
                .font(.headline)
                .foregroundStyle(SayPassTheme.textPrimary)
            Text("Every phrase you speak, quiz, or build is saved here automatically.")
                .font(.caption)
                .foregroundStyle(SayPassTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(SayPassTheme.surface)
        )
    }
}

/// Minimal 3-segment circular SRS mastery ring (`Seen 1/3` -> `Recalled 2/3` -> `Mastered 3/3`).
private struct MasteryArcBadge: View {
    let level: Int
    let needsReview: Bool

    var body: some View {
        ZStack {
            Circle()
                .stroke(SayPassTheme.surfaceElevated, lineWidth: 2.5)
                .frame(width: 28, height: 28)

            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(3, level))) / 3.0)
                .stroke(
                    needsReview ? SayPassTheme.bypassTerracotta : (level >= 3 ? SayPassTheme.sage : SayPassTheme.accent),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: 28, height: 28)

            if level >= 3 && !needsReview {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(SayPassTheme.sage)
            } else {
                Text("\(level)")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(needsReview ? SayPassTheme.bypassTerracotta : SayPassTheme.textSecondary)
            }
        }
    }
}

/// Tactile voluntary flip-flashcard review session for phrases stored in the Phrase Vault.
public struct VaultFlashcardReviewView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let language: TargetLanguage
    public let entries: [VaultPhraseEntry]

    @State private var index = 0
    @State private var isFlipped = false
    @State private var rememberedCount = 0
    @State private var didFinish = false

    public init(language: TargetLanguage, entries: [VaultPhraseEntry]) {
        self.language = language
        self.entries = entries
    }

    private var currentEntry: VaultPhraseEntry? {
        entries.indices.contains(index) ? entries[index] : nil
    }

    public var body: some View {
        ZStack {
            SayPassTheme.studioCanvas
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Button {
                        SayPassHaptics.tap()
                        appState.pronunciationSpeaker.stop()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.medium))
                            .foregroundStyle(SayPassTheme.studioSecondary)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Text("Flashcard Review")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(SayPassTheme.studioSecondary)

                    Spacer()

                    Text("\(min(index + (didFinish ? 0 : 1), max(1, entries.count)))/\(max(1, entries.count))")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(SayPassTheme.studioSecondary)
                        .frame(minWidth: 44, alignment: .trailing)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)

                if didFinish || currentEntry == nil {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(SayPassTheme.studioSage)
                        Text("Vault refreshed.")
                            .font(SayPassType.editorialHero)
                            .foregroundStyle(SayPassTheme.studioInk)
                        Text("Recalled \(rememberedCount) of \(entries.count) \(language.displayName) phrases.")
                            .font(.subheadline)
                            .foregroundStyle(SayPassTheme.studioSecondary)
                    }
                    Spacer()
                    Button("Back to Vault") {
                        SayPassHaptics.tap()
                        dismiss()
                    }
                    .buttonStyle(SayPassPrimaryButtonStyle(fill: SayPassTheme.studioSage, ink: Color(red: 0.07, green: 0.06, blue: 0.05)))
                    .padding(.horizontal, 22)
                    .padding(.bottom, 22)
                } else if let entry = currentEntry {
                    Spacer()

                    // Tactile Flip Card
                    Button {
                        SayPassHaptics.tap()
                        withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.8)) {
                            isFlipped.toggle()
                        }
                    } label: {
                        VStack(spacing: 16) {
                            Text(isFlipped ? "MEANING" : entry.topicTag.uppercased())
                                .font(.caption2.weight(.semibold))
                                .tracking(1.1)
                                .foregroundStyle(isFlipped ? SayPassTheme.studioSage : SayPassTheme.studioSecondary)

                            if isFlipped {
                                Text(entry.meaning)
                                    .font(SayPassType.editorialPrompt)
                                    .foregroundStyle(SayPassTheme.studioInk)
                                    .multilineTextAlignment(.center)

                                Text(entry.phrase)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(SayPassTheme.studioSecondary)
                                    .multilineTextAlignment(.center)
                            } else {
                                Text(entry.phrase)
                                    .font(SayPassType.editorialPrompt)
                                    .foregroundStyle(SayPassTheme.studioInk)
                                    .multilineTextAlignment(.center)

                                if let rom = entry.romanization, !rom.isEmpty {
                                    Text(rom)
                                        .font(.caption)
                                        .foregroundStyle(SayPassTheme.studioAmber.opacity(0.9))
                                        .multilineTextAlignment(.center)
                                }
                            }

                            Text(isFlipped ? "Tap card to flip back" : "Tap card to reveal meaning")
                                .font(.caption)
                                .foregroundStyle(SayPassTheme.textTertiary)
                                .padding(.top, 8)
                        }
                        .padding(28)
                        .frame(maxWidth: .infinity, minHeight: 280)
                        .background(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(SayPassTheme.studioSurface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(isFlipped ? SayPassTheme.studioSage.opacity(0.45) : SayPassTheme.studioInk.opacity(0.1), lineWidth: 1)
                        )
                    }
                    .buttonStyle(SpringTactileButtonStyle())
                    .padding(.horizontal, 22)

                    // Natural Audio Preview Row
                    HStack(spacing: 10) {
                        Button {
                            SayPassHaptics.tap()
                            appState.pronunciationSpeaker.speak(entry.phrase, language: entry.language)
                        } label: {
                            Label("Hear it", systemImage: "speaker.wave.2")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(SayPassTheme.studioInk)
                                .padding(.horizontal, 16)
                                .frame(minHeight: 38)
                                .background(Capsule(style: .continuous).fill(SayPassTheme.studioElevated))
                        }
                        .buttonStyle(SpringTactileButtonStyle())

                        Button {
                            SayPassHaptics.tap()
                            appState.pronunciationSpeaker.speak(entry.phrase, language: entry.language, slow: true)
                        } label: {
                            Text("0.8× Slow")
                                .font(.caption.weight(.medium).monospacedDigit())
                                .foregroundStyle(SayPassTheme.studioSecondary)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 38)
                                .background(Capsule(style: .continuous).fill(SayPassTheme.studioElevated.opacity(0.75)))
                        }
                        .buttonStyle(SpringTactileButtonStyle())
                    }
                    .padding(.top, 18)

                    Spacer()

                    // Recall Self-Grading Controls (Voluntary Review Only)
                    HStack(spacing: 12) {
                        Button {
                            gradeCurrent(entry, remembered: false)
                        } label: {
                            Label("Review Again", systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(SayPassSecondaryButtonStyle())

                        Button {
                            gradeCurrent(entry, remembered: true)
                        } label: {
                            Label("Got It", systemImage: "checkmark")
                        }
                        .buttonStyle(
                            SayPassPrimaryButtonStyle(
                                fill: SayPassTheme.studioSage,
                                ink: Color(red: 0.07, green: 0.06, blue: 0.05)
                            )
                        )
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 22)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onDisappear {
            appState.pronunciationSpeaker.stop()
        }
    }

    private func gradeCurrent(_ entry: VaultPhraseEntry, remembered: Bool) {
        if remembered {
            SayPassHaptics.medium()
            rememberedCount += 1
        } else {
            SayPassHaptics.tap()
        }
        appState.phraseVault.recordFlashcardOutcome(id: entry.id, remembered: remembered)

        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84)) {
            isFlipped = false
            if index + 1 < entries.count {
                index += 1
            } else {
                SayPassHaptics.success()
                didFinish = true
            }
        }
    }
}
