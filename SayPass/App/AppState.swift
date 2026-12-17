import Foundation
import Observation
import SwiftData
import SwiftUI
import WidgetKit

public enum AppTab: Hashable, Sendable {
    case today
    case circle
    case shield
}

/// Central application coordinator connecting speech sessions, Screen Time shielding,
/// SwiftData logs, Friend Circles, Widgets, and Live Activities.
@MainActor
@Observable
public final class AppState {
    public var selectedTab: AppTab = .today
    public var selectedUnlockMode: UnlockChallengeMode = .speak
    public var showSpeakingStudio: Bool = false
    public var showQuizUnlock: Bool = false
    public var showPhraseBuilderUnlock: Bool = false
    public var showPhraseVault: Bool = false
    public var showSettingsSheet: Bool = false

    public let preferences: UserPreferencesStore
    public let shieldService: ShieldService
    public let circleService: FriendCircleService
    public let phraseVault: PhraseVaultService
    public let speechCapture: SpeechCaptureService
    public let pronunciationSpeaker: PronunciationSpeaker
    public let clipPlayer: VoiceClipPlayer
    public let notificationService: NotificationService
    public let liveActivityService: LiveActivityService
    public let evaluator: HybridSpeechEvaluator

    public init() {
        self.preferences = UserPreferencesStore()
        self.shieldService = ShieldService()
        self.circleService = FriendCircleService()
        self.phraseVault = PhraseVaultService()
        self.speechCapture = SpeechCaptureService()
        self.pronunciationSpeaker = PronunciationSpeaker()
        self.clipPlayer = VoiceClipPlayer()
        self.notificationService = NotificationService()
        self.liveActivityService = LiveActivityService()
        self.evaluator = HybridSpeechEvaluator()

        self.notificationService.onDeepLink = { [weak self] url in
            self?.handleDeepLink(url)
        }
        #if DEBUG
        applyDebugLaunchArgumentsIfPresent()
        #endif
        syncPromptMetadataToShield()
    }

    #if DEBUG
    private func applyDebugLaunchArgumentsIfPresent() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-ui-reset-onboarding") {
            preferences.hasCompletedOnboarding = false
        }
        if args.contains("-ui-skip-onboarding") {
            preferences.hasCompletedOnboarding = true
        }
        if args.contains("-ui-light") {
            preferences.appearance = .light
        } else if args.contains("-ui-dark") {
            preferences.appearance = .dark
        }
        if args.contains("-ui-tab-circle") {
            selectedTab = .circle
        } else if args.contains("-ui-tab-shield") {
            selectedTab = .shield
        } else if args.contains("-ui-tab-today") {
            selectedTab = .today
        }
        if args.contains("-ui-open-studio") {
            preferences.hasCompletedOnboarding = true
            showSpeakingStudio = true
        }
        if args.contains("-ui-open-quiz") {
            preferences.hasCompletedOnboarding = true
            showQuizUnlock = true
        }
        if args.contains("-ui-open-builder") {
            preferences.hasCompletedOnboarding = true
            showPhraseBuilderUnlock = true
        }
        if args.contains("-ui-open-vault") {
            preferences.hasCompletedOnboarding = true
            showPhraseVault = true
        }
    }
    #endif

    public var todayISO: String {
        SayPassCalendar.isoDayString()
    }

    public var todayPrompt: SpeakingPrompt {
        PromptLibrary.dailyPrompt(
            for: preferences.targetLanguage,
            tier: preferences.fluencyTier,
            offset: preferences.promptOffset
        )
    }

    public var preferredColorScheme: ColorScheme? {
        switch preferences.appearance {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }

    public func syncPromptMetadataToShield() {
        let prompt = todayPrompt
        shieldService.updatePromptMetadata(
            language: preferences.targetLanguage,
            tier: preferences.fluencyTier,
            promptTitle: prompt.title
        )
    }

    public func shuffleTodayPrompt() {
        preferences.promptOffset += 1
        syncPromptMetadataToShield()
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.DeepLink.scheme else { return }
        switch url.host?.lowercased() {
        case "speak":
            selectedTab = .today
            if preferences.hasCompletedOnboarding {
                showSpeakingStudio = true
            }
        case "circle":
            selectedTab = .circle
        case "shield":
            selectedTab = .shield
        default:
            break
        }
    }

    public func completeOnboarding(modelContext: ModelContext) async {
        preferences.hasCompletedOnboarding = true
        syncPromptMetadataToShield()
        shieldService.syncMorningSchedule()
        if preferences.morningReminderEnabled {
            _ = await notificationService.requestPermission()
            notificationService.scheduleMorningReminder(
                hour: shieldService.config.lockHour,
                minute: shieldService.config.lockMinute,
                language: preferences.targetLanguage,
                targetSeconds: preferences.fluencyTier.targetSpeakingSeconds
            )
        }
        let logs = fetchAllLogs(from: modelContext)
        await refreshSharedSurfaces(logs: logs)
    }

    public func launchUnlockChallenge(mode: UnlockChallengeMode? = nil) {
        let chosen = mode ?? selectedUnlockMode
        selectedUnlockMode = chosen
        switch chosen {
        case .speak:
            showSpeakingStudio = true
        case .quizSprint:
            showQuizUnlock = true
        case .phraseBuilder:
            showPhraseBuilderUnlock = true
        }
    }

    public func completeSpeakingUnlock(
        result: EvaluationResult,
        prompt: SpeakingPrompt,
        clipURL: URL?,
        shareToCircle: Bool,
        modelContext: ModelContext
    ) async {
        let iso = todayISO
        let clipFilename = clipURL?.lastPathComponent

        phraseVault.recordSpeakingPrompt(prompt)

        upsertLog(
            dateISO: iso,
            language: prompt.language,
            tier: prompt.tier,
            status: .unlocked,
            prompt: prompt,
            result: result,
            clipFilename: clipFilename,
            sharedToCircle: shareToCircle,
            modelContext: modelContext
        )

        shieldService.markUnlockedForToday()

        let logs = fetchAllLogs(from: modelContext)
        let summaries = logs.map {
            SessionDaySummary(dateISO: $0.dateISO, status: $0.status, durationSeconds: $0.durationSeconds)
        }
        let streak = StreakCalculator.currentStreak(from: summaries)

        let sharedClip: SharedVoiceClip? = shareToCircle
            ? SharedVoiceClip(
                durationSeconds: max(1, result.durationSeconds),
                promptTitle: prompt.title,
                transcriptSnippet: String(result.transcript.prefix(120)),
                localFilename: clipFilename
            )
            : nil

        circleService.syncCurrentUser(
            displayName: preferences.displayName,
            language: preferences.targetLanguage,
            status: .unlocked,
            streak: streak,
            sharedClip: sharedClip,
            clearClip: !shareToCircle
        )

        await refreshSharedSurfaces(logs: logs)
    }

    /// Completes a silent-safe unlock challenge (Quick Quiz Sprint or Build the Phrase),
    /// lifts today's morning shield, logs the unlock for streaks & heatmap, and syncs the Friend Circle.
    public func completeChallengeUnlock(
        mode: UnlockChallengeMode,
        language: TargetLanguage,
        tier: FluencyTier,
        score: Int,
        clearedPhrases: [VaultPhraseSeed],
        missedPhrases: [VaultPhraseSeed],
        summaryTitle: String,
        modelContext: ModelContext
    ) async {
        phraseVault.recordChallengeResults(cleared: clearedPhrases, missed: missedPhrases)

        let syntheticPrompt = SpeakingPrompt(
            id: "\(mode.rawValue)-\(todayISO)",
            language: language,
            tier: tier,
            title: summaryTitle,
            scenario: mode.shortSubtitle,
            settingTag: mode.title,
            vocabularyHints: [],
            expectedKeywords: [],
            sampleResponse: ""
        )

        let syntheticResult = EvaluationResult(
            passed: true,
            score: max(65, min(100, score)),
            durationSeconds: max(20, clearedPhrases.count * 5),
            unitCount: clearedPhrases.count,
            matchedKeywords: clearedPhrases.map(\.phrase),
            transcript: clearedPhrases.map(\.phrase).joined(separator: " · "),
            strengthNote: "Cleared \(clearedPhrases.count) \(language.displayName) phrases in \(mode.title).",
            improvementTip: missedPhrases.isEmpty
                ? "Perfect run — zero misses."
                : "Missed phrases were saved to your Phrase Vault for review.",
            source: .onDevice
        )

        upsertLog(
            dateISO: todayISO,
            language: language,
            tier: tier,
            status: .unlocked,
            prompt: syntheticPrompt,
            result: syntheticResult,
            clipFilename: nil,
            sharedToCircle: false,
            modelContext: modelContext
        )

        shieldService.markUnlockedForToday()

        let logs = fetchAllLogs(from: modelContext)
        let summaries = logs.map {
            SessionDaySummary(dateISO: $0.dateISO, status: $0.status, durationSeconds: $0.durationSeconds)
        }
        let streak = StreakCalculator.currentStreak(from: summaries)

        circleService.syncCurrentUser(
            displayName: preferences.displayName,
            language: language,
            status: .unlocked,
            streak: streak,
            clearClip: false
        )

        await refreshSharedSurfaces(logs: logs)
    }

    @discardableResult
    public func executeEmergencyBypass(modelContext: ModelContext) async -> Bool {
        guard shieldService.performEmergencyBypass() else {
            return false
        }

        let prompt = todayPrompt
        upsertLog(
            dateISO: todayISO,
            language: preferences.targetLanguage,
            tier: preferences.fluencyTier,
            status: .bypassed,
            prompt: prompt,
            result: nil,
            clipFilename: nil,
            sharedToCircle: false,
            modelContext: modelContext
        )

        let logs = fetchAllLogs(from: modelContext)
        let summaries = logs.map {
            SessionDaySummary(dateISO: $0.dateISO, status: $0.status, durationSeconds: $0.durationSeconds)
        }
        let streak = StreakCalculator.currentStreak(from: summaries)

        circleService.syncCurrentUser(
            displayName: preferences.displayName,
            language: preferences.targetLanguage,
            status: .bypassed,
            streak: streak,
            clearClip: true
        )

        await refreshSharedSurfaces(logs: logs)
        return true
    }

    public func relockTodayForTesting(modelContext: ModelContext) async {
        let iso = todayISO
        let descriptor = FetchDescriptor<DailySessionLog>(
            predicate: #Predicate { $0.dateISO == iso }
        )
        if let existing = try? modelContext.fetch(descriptor) {
            for item in existing {
                modelContext.delete(item)
            }
            try? modelContext.save()
        }
        shieldService.relockForToday()
        let logs = fetchAllLogs(from: modelContext)
        let summaries = logs.map {
            SessionDaySummary(dateISO: $0.dateISO, status: $0.status, durationSeconds: $0.durationSeconds)
        }
        let streak = StreakCalculator.currentStreak(from: summaries)
        circleService.syncCurrentUser(
            displayName: preferences.displayName,
            language: preferences.targetLanguage,
            status: .locked,
            streak: streak,
            clearClip: true
        )
        await refreshSharedSurfaces(logs: logs)
    }

    public func refreshSharedSurfaces(logs: [DailySessionLog]) async {
        syncPromptMetadataToShield()
        let summaries = logs.map {
            SessionDaySummary(dateISO: $0.dateISO, status: $0.status, durationSeconds: $0.durationSeconds)
        }
        let streak = StreakCalculator.currentStreak(from: summaries)
        let totalMinutes = StreakCalculator.totalSpeakingMinutes(from: summaries)
        let recent = StreakCalculator.heatmapDays(from: summaries, weeks: 4).map(\.intensityLevel)
        let primaryCircle = circleService.primaryCircle
        let status = shieldService.todayStatus

        let snapshot = SayPassWidgetSnapshot(
            dateISO: todayISO,
            language: preferences.targetLanguage,
            tier: preferences.fluencyTier,
            status: status,
            currentStreak: streak,
            totalSpeakingMinutes: totalMinutes,
            promptTitle: todayPrompt.title,
            shieldedItemCount: shieldService.effectiveShieldedCount,
            circleName: primaryCircle?.name,
            circleUnlockedCount: primaryCircle?.unlockedCount ?? 0,
            circleMemberCount: primaryCircle?.members.count ?? 0,
            recentIntensities: recent
        )
        SayPassSnapshotStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()

        await liveActivityService.syncActivity(
            status: status,
            language: preferences.targetLanguage,
            tier: preferences.fluencyTier,
            promptTitle: todayPrompt.title,
            currentStreak: streak
        )
    }

    private func upsertLog(
        dateISO: String,
        language: TargetLanguage,
        tier: FluencyTier,
        status: DailyUnlockStatus,
        prompt: SpeakingPrompt,
        result: EvaluationResult?,
        clipFilename: String?,
        sharedToCircle: Bool,
        modelContext: ModelContext
    ) {
        let descriptor = FetchDescriptor<DailySessionLog>(
            predicate: #Predicate { $0.dateISO == dateISO }
        )
        if let existing = try? modelContext.fetch(descriptor).first {
            existing.languageRaw = language.rawValue
            existing.tierRaw = tier.rawValue
            existing.statusRaw = status.rawValue
            existing.promptID = prompt.id
            existing.promptTitle = prompt.title
            if let result {
                existing.transcript = result.transcript
                existing.durationSeconds = result.durationSeconds
                existing.score = result.score
                existing.strengthNote = result.strengthNote
                existing.improvementTip = result.improvementTip
            }
            existing.localClipFilename = clipFilename ?? existing.localClipFilename
            existing.sharedToCircle = sharedToCircle
            existing.completedAt = .now
        } else {
            let log = DailySessionLog(
                dateISO: dateISO,
                language: language,
                tier: tier,
                status: status,
                promptID: prompt.id,
                promptTitle: prompt.title,
                transcript: result?.transcript ?? "",
                durationSeconds: result?.durationSeconds ?? 0,
                score: result?.score ?? 0,
                strengthNote: result?.strengthNote ?? "",
                improvementTip: result?.improvementTip ?? "",
                localClipFilename: clipFilename,
                sharedToCircle: sharedToCircle,
                completedAt: .now
            )
            modelContext.insert(log)
        }
        try? modelContext.save()
    }

    private func fetchAllLogs(from modelContext: ModelContext) -> [DailySessionLog] {
        let descriptor = FetchDescriptor<DailySessionLog>(
            sortBy: [SortDescriptor(\.dateISO, order: .reverse)]
        )
        return (try? modelContext.fetch(descriptor)) ?? []
    }
}
