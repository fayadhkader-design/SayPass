import SwiftData
import SwiftUI

public struct TodayView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \DailySessionLog.dateISO, order: .reverse) private var logs: [DailySessionLog]

    @State private var showShareCard = false

    public init() {}

    private var summaries: [SessionDaySummary] {
        logs.map {
            SessionDaySummary(dateISO: $0.dateISO, status: $0.status, durationSeconds: $0.durationSeconds)
        }
    }

    private var currentStreak: Int {
        StreakCalculator.currentStreak(from: summaries)
    }

    private var longestStreak: Int {
        StreakCalculator.longestStreak(from: summaries)
    }

    private var totalMinutes: Int {
        StreakCalculator.totalSpeakingMinutes(from: summaries)
    }

    private var heatmapDays: [HeatmapDay] {
        StreakCalculator.heatmapDays(from: summaries, weeks: 12)
    }

    private var weekDays: [RollingWeekDay] {
        StreakCalculator.currentWeekDays(from: summaries)
    }

    private var shieldStatus: StreakShieldStatus {
        StreakCalculator.streakShieldProgress(from: summaries)
    }

    private var todayLog: DailySessionLog? {
        logs.first { $0.dateISO == appState.todayISO }
    }

    private var status: DailyUnlockStatus {
        if let todayLog {
            return todayLog.status
        }
        return appState.shieldService.todayStatus
    }

    private var prompt: SpeakingPrompt {
        appState.todayPrompt
    }

    public var body: some View {
        ZStack {
            SayPassCanvas()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    StreakHeroCardView(
                        currentStreak: currentStreak,
                        longestStreak: longestStreak,
                        weekDays: weekDays,
                        shieldStatus: shieldStatus,
                        unlockedToday: status == .unlocked,
                        onTapShare: { showShareCard = true }
                    )

                    heroDialStage
                    unlockModeSelector
                    thumbZoneCTA

                    if let circle = appState.circleService.primaryCircle {
                        hairline
                        inlineCircleStrip(circle)
                    }

                    hairline
                    phraseVaultCard

                    hairline
                    openConsistencySection

                    if !logs.isEmpty {
                        hairline
                        recentSessionsLedger
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 108)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    SayPassHaptics.tap()
                    appState.showSettingsSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Text(prompt.language.shortCode)
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(SayPassTheme.accent)
                        Text(prompt.tier.displayName)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(SayPassTheme.textPrimary)
                    }
                    .fixedSize()
                }
                .buttonStyle(.plain)
            }

            ToolbarItem(placement: .principal) {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(currentStreak > 0 ? SayPassTheme.accent : SayPassTheme.textTertiary)
                    Text("\(currentStreak)d")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(SayPassTheme.textPrimary)
                }
                .fixedSize()
            }

            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 14) {
                    Button {
                        SayPassHaptics.tap()
                        showShareCard = true
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .font(.body.weight(.medium))
                    }
                    .accessibilityLabel("Share streak proof card")

                    Button {
                        SayPassHaptics.tap()
                        appState.showSettingsSheet = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.body.weight(.medium))
                    }
                    .accessibilityLabel("Open settings")
                }
            }
        }
        .sheet(isPresented: $showShareCard) {
            StreakShareCardSheet(
                streakDays: currentStreak,
                language: appState.preferences.targetLanguage,
                tier: appState.preferences.fluencyTier,
                totalMinutes: totalMinutes,
                recentDays: heatmapDays,
                todayPromptTitle: prompt.title
            )
            .preferredColorScheme(appState.preferredColorScheme)
        }
    }

    // MARK: - Full-Bleed Hero Precision Dial Stage

    private var heroDialStage: some View {
        VStack(spacing: 20) {
            PrecisionStudioDial(
                status: status,
                centerPrimary: dialPrimaryText,
                centerSecondary: dialSecondaryText,
                progress: dialProgress,
                isLiveSpeaking: false,
                size: 224
            )
            .padding(.top, 4)

            VStack(spacing: 8) {
                Text(prompt.title)
                    .font(SayPassType.editorialPrompt)
                    .foregroundStyle(SayPassTheme.textPrimary)
                    .multilineTextAlignment(.center)

                Text(prompt.scenario)
                    .font(.subheadline)
                    .foregroundStyle(SayPassTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 320)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Thumb-Zone Primary Action

    private var thumbZoneCTA: some View {
        VStack(spacing: 12) {
            if status == .unlocked, let todayLog {
                if !todayLog.strengthNote.isEmpty {
                    Text(todayLog.strengthNote)
                        .font(.footnote)
                        .foregroundStyle(SayPassTheme.sage)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 10) {
                    if let url = todayLog.localClipURL {
                        let clipID = "today-\(todayLog.dateISO)"
                        let isPlaying = appState.clipPlayer.playingIdentifier == clipID
                        Button {
                            SayPassHaptics.tap()
                            appState.clipPlayer.togglePlay(
                                id: clipID,
                                url: url,
                                simulatedDuration: todayLog.durationSeconds
                            )
                        } label: {
                            Label(isPlaying ? "Stop Clip" : "Replay", systemImage: isPlaying ? "stop.fill" : "play.fill")
                        }
                        .buttonStyle(SayPassSecondaryButtonStyle())
                    }

                    Button {
                        SayPassHaptics.tap()
                        appState.shuffleTodayPrompt()
                        appState.showSpeakingStudio = true
                    } label: {
                        Label("Practice Another", systemImage: "waveform")
                    }
                    .buttonStyle(SayPassPrimaryButtonStyle(fill: SayPassTheme.surfaceElevated, ink: SayPassTheme.textPrimary))
                }
            } else {
                HStack(spacing: 10) {
                    Button {
                        SayPassHaptics.medium()
                        appState.launchUnlockChallenge()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: appState.selectedUnlockMode.symbolName)
                            Text(primaryActionLabel)
                        }
                    }
                    .buttonStyle(SayPassPrimaryButtonStyle())

                    if appState.selectedUnlockMode == .speak {
                        Button {
                            SayPassHaptics.tap()
                            appState.shuffleTodayPrompt()
                        } label: {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.body.weight(.medium))
                                .foregroundStyle(SayPassTheme.textSecondary)
                                .frame(width: 52, height: 52)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(SayPassTheme.surface)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Different prompt")
                    }
                }
            }
        }
    }

    // MARK: - Unlock Mode Selector (Speak · Quick Quiz · Build Phrase)

    private var unlockModeSelector: some View {
        HStack(spacing: 6) {
            ForEach(UnlockChallengeMode.allCases) { mode in
                let isSelected = appState.selectedUnlockMode == mode
                Button {
                    SayPassHaptics.tap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        appState.selectedUnlockMode = mode
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: mode.symbolName)
                            .font(.caption.weight(.semibold))
                        Text(mode.title)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? SayPassTheme.onAccent : SayPassTheme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 38)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(isSelected ? SayPassTheme.accent : SayPassTheme.surface)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(SayPassTheme.surface.opacity(0.65))
        )
    }

    private var primaryActionLabel: String {
        switch appState.selectedUnlockMode {
        case .speak:
            return status == .bypassed ? "Speak Anyway" : "Start Speaking"
        case .quizSprint:
            return "Start Quick Quiz"
        case .phraseBuilder:
            return "Build 3 Phrases"
        }
    }

    // MARK: - Inline Phrase Vault Row

    private var phraseVaultCard: some View {
        let lang = appState.preferences.targetLanguage
        let savedCount = appState.phraseVault.totalCount(for: lang)
        let mastered = appState.phraseVault.masteredCount(for: lang)
        let mistakes = appState.phraseVault.mistakesCount(for: lang)

        return Button {
            SayPassHaptics.tap()
            appState.phraseVault.ensureStarterPhrases(for: lang, tier: appState.preferences.fluencyTier)
            appState.showPhraseVault = true
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(SayPassTheme.surfaceElevated)
                        .frame(width: 44, height: 44)
                    Image(systemName: "rectangle.on.rectangle.angled")
                        .font(.body.weight(.medium))
                        .foregroundStyle(SayPassTheme.accent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Phrase Vault & Flashcards")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SayPassTheme.textPrimary)

                    Text(
                        savedCount > 0
                            ? "\(savedCount) \(lang.displayName) phrases · \(mastered) mastered"
                            : "Review \(lang.displayName) phrases & flip flashcards"
                    )
                    .font(.caption)
                    .foregroundStyle(SayPassTheme.textSecondary)
                }

                Spacer()

                if mistakes > 0 {
                    Text("\(mistakes) to fix")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(SayPassTheme.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule(style: .continuous)
                                .fill(SayPassTheme.accent.opacity(0.14))
                        )
                } else {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(SayPassTheme.textTertiary)
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(SayPassTheme.surface)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Inline Live Circle Strip (Directly on Home)

    private func inlineCircleStrip(_ circle: FriendCircle) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                SayPassHaptics.tap()
                appState.selectedTab = .circle
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    Text(circle.name)
                        .font(.headline)
                        .foregroundStyle(SayPassTheme.textPrimary)

                    Spacer()

                    HStack(spacing: 4) {
                        Text("\(circle.unlockedCount)/\(circle.members.count) unlocked")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(SayPassTheme.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(SayPassTheme.textTertiary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(circle.members) { member in
                        Button {
                            SayPassHaptics.tap()
                            appState.selectedTab = .circle
                        } label: {
                            VStack(spacing: 6) {
                                ZStack(alignment: .bottomTrailing) {
                                    Circle()
                                        .fill(SayPassTheme.surface)
                                        .frame(width: 48, height: 48)
                                        .overlay(
                                            Circle()
                                                .stroke(SayPassTheme.color(for: member.status), lineWidth: 2)
                                        )
                                        .overlay(
                                            Text(member.initials)
                                                .font(.footnote.weight(.semibold))
                                                .foregroundStyle(SayPassTheme.textPrimary)
                                        )

                                    if member.sharedClip != nil {
                                        Circle()
                                            .fill(SayPassTheme.accent)
                                            .frame(width: 16, height: 16)
                                            .overlay(
                                                Image(systemName: "play.fill")
                                                    .font(.system(size: 7, weight: .bold))
                                                    .foregroundStyle(SayPassTheme.onAccent)
                                            )
                                    }
                                }

                                Text(member.displayName)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(SayPassTheme.textPrimary)
                                    .lineLimit(1)
                            }
                            .frame(width: 56)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Open Latent Consistency Section (No Box Wrapper)

    private var openConsistencySection: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 0) {
                statColumn(value: "\(currentStreak)d", label: "Current streak")
                statColumn(value: "\(totalMinutes)m", label: "Spoken total")
                statColumn(value: "\(longestStreak)d", label: "Best streak")
            }

            SpeakingHeatmapView(days: heatmapDays)
        }
    }

    private func statColumn(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(SayPassType.statNumeral)
                .foregroundStyle(SayPassTheme.textPrimary)
            Text(label)
                .font(.caption)
                .foregroundStyle(SayPassTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Recent Ledger

    private var recentSessionsLedger: some View {
        let recent = Array(logs.prefix(4))

        return VStack(alignment: .leading, spacing: 10) {
            Text("Recent")
                .font(.headline)
                .foregroundStyle(SayPassTheme.textPrimary)

            VStack(spacing: 0) {
                ForEach(Array(recent.enumerated()), id: \.element.dateISO) { idx, log in
                    HStack(spacing: 12) {
                        Image(systemName: log.status == .unlocked ? "checkmark.circle.fill" : "exclamationmark.triangle")
                            .font(.subheadline)
                            .foregroundStyle(SayPassTheme.color(for: log.status))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(log.promptTitle)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(SayPassTheme.textPrimary)
                                .lineLimit(1)
                            Text("\(formattedDate(log.dateISO)) · \(log.language.displayName)")
                                .font(.caption)
                                .foregroundStyle(SayPassTheme.textSecondary)
                        }

                        Spacer()

                        Text(log.status == .unlocked ? "\(log.durationSeconds)s" : "Bypassed")
                            .font(SayPassType.compactNumeral)
                            .foregroundStyle(log.status == .unlocked ? SayPassTheme.textSecondary : SayPassTheme.bypassTerracotta)
                    }
                    .frame(minHeight: 50)

                    if idx < recent.count - 1 {
                        hairline
                    }
                }
            }
        }
    }

    // MARK: - Dial Computed State

    private var dialPrimaryText: String {
        switch status {
        case .locked:
            switch appState.selectedUnlockMode {
            case .speak: return "\(prompt.tier.targetSpeakingSeconds)s"
            case .quizSprint: return "5 Cards"
            case .phraseBuilder: return "3 Tiles"
            }
        case .unlocked:
            if currentStreak > 0 {
                return "Day \(currentStreak)"
            }
            return "Unlocked"
        case .bypassed:
            return "Bypassed"
        }
    }

    private var dialSecondaryText: String {
        switch status {
        case .locked:
            let count = appState.shieldService.effectiveShieldedCount
            return count > 0 ? "\(count) app\(count == 1 ? "" : "s") locked" : "Morning lock armed"
        case .unlocked:
            if let todayLog {
                return "Score \(todayLog.score) · \(todayLog.durationSeconds)s"
            }
            return "Apps open today"
        case .bypassed:
            return "Resets \(appState.shieldService.config.formattedLockTime)"
        }
    }

    private var dialProgress: Double {
        switch status {
        case .locked: 0.0
        case .unlocked: 1.0
        case .bypassed: 0.35
        }
    }

    private var hairline: some View {
        Rectangle()
            .fill(SayPassTheme.separator)
            .frame(height: 0.5)
    }

    private func formattedDate(_ iso: String) -> String {
        if iso == appState.todayISO { return "Today" }
        guard let date = SayPassCalendar.date(fromISODay: iso) else { return iso }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }
}
