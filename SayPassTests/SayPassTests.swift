import Foundation
import XCTest
@testable import SayPass

final class SayPassTests: XCTestCase {

    // MARK: - Prompt Library

    func testPromptLibraryCoversAllLanguagesAndTiers() {
        XCTAssertEqual(PromptLibrary.allPrompts.count, 45)
        for language in TargetLanguage.allCases {
            for tier in FluencyTier.allCases {
                let pool = PromptLibrary.prompts(for: language, tier: tier)
                XCTAssertGreaterThanOrEqual(
                    pool.count,
                    3,
                    "Expected at least 3 prompts for \(language.displayName) \(tier.displayName)"
                )
            }
        }
    }

    func testDailyPromptDeterministicAndRotatesWithOffset() {
        let fixedDate = SayPassCalendar.date(fromISODay: "2026-12-16")!
        let first = PromptLibrary.dailyPrompt(for: .spanish, tier: .beginner, date: fixedDate, offset: 0)
        let repeated = PromptLibrary.dailyPrompt(for: .spanish, tier: .beginner, date: fixedDate, offset: 0)
        let shifted = PromptLibrary.dailyPrompt(for: .spanish, tier: .beginner, date: fixedDate, offset: 1)

        XCTAssertEqual(first.id, repeated.id)
        XCTAssertNotEqual(first.id, shifted.id)
    }

    // MARK: - On-Device Multilingual Speech Evaluator

    func testEvaluatorPassesAuthenticResponsesAcrossAllFiveLanguages() {
        let evaluator = OnDeviceSpeechEvaluator()

        for language in TargetLanguage.allCases {
            let prompt = PromptLibrary.prompts(for: language, tier: .beginner).first!
            let result = evaluator.evaluateSync(
                transcript: prompt.sampleResponse,
                durationSeconds: prompt.tier.targetSpeakingSeconds,
                prompt: prompt
            )
            XCTAssertTrue(result.passed, "Expected \(language.displayName) sample response to pass (score \(result.score))")
            XCTAssertGreaterThanOrEqual(result.score, 62)
            XCTAssertGreaterThan(result.unitCount, 0)
        }
    }

    func testEvaluatorRejectsEnglishSpokenForJapanesePrompt() {
        let evaluator = OnDeviceSpeechEvaluator()
        let prompt = PromptLibrary.prompts(for: .japanese, tier: .beginner).first!
        let result = evaluator.evaluateSync(
            transcript: "Hello good morning I would like a coffee with oat milk please thank you very much",
            durationSeconds: 25,
            prompt: prompt
        )
        XCTAssertFalse(result.passed)
        XCTAssertLessThanOrEqual(result.score, 34)
    }

    func testEvaluatorRejectsEnglishSpokenForSpanishPrompt() {
        let evaluator = OnDeviceSpeechEvaluator()
        let prompt = PromptLibrary.prompts(for: .spanish, tier: .intermediate).first!
        let result = evaluator.evaluateSync(
            transcript: "Hello this morning I would like to talk about what I plan to do today because there is a lot to finish",
            durationSeconds: 32,
            prompt: prompt
        )
        XCTAssertFalse(result.passed)
    }

    func testEvaluatorRejectsEmptyOrTooShortResponse() {
        let evaluator = OnDeviceSpeechEvaluator()
        let prompt = PromptLibrary.prompts(for: .french, tier: .beginner).first!

        let empty = evaluator.evaluateSync(transcript: "   ", durationSeconds: 12, prompt: prompt)
        XCTAssertFalse(empty.passed)
        XCTAssertEqual(empty.score, 0)

        let tooShort = evaluator.evaluateSync(transcript: "Bonjour merci", durationSeconds: 4, prompt: prompt)
        XCTAssertFalse(tooShort.passed)
    }

    // MARK: - Streak & 12-Week Heatmap

    func testStreakCalculatorCountsConsecutiveUnlockedDaysAndBreaksOnBypass() {
        let calendar = Calendar(identifier: .gregorian)
        let ref = SayPassCalendar.date(fromISODay: "2026-12-16", calendar: calendar)!

        let activeSummaries = [
            SessionDaySummary(dateISO: "2026-12-16", status: .unlocked, durationSeconds: 30),
            SessionDaySummary(dateISO: "2026-12-15", status: .unlocked, durationSeconds: 25),
            SessionDaySummary(dateISO: "2026-12-14", status: .unlocked, durationSeconds: 40),
            SessionDaySummary(dateISO: "2026-12-13", status: .bypassed, durationSeconds: 0),
            SessionDaySummary(dateISO: "2026-12-12", status: .unlocked, durationSeconds: 35)
        ]

        XCTAssertEqual(StreakCalculator.currentStreak(from: activeSummaries, referenceDate: ref, calendar: calendar), 3)
        XCTAssertEqual(StreakCalculator.longestStreak(from: activeSummaries, calendar: calendar), 3)
        XCTAssertEqual(StreakCalculator.totalSpeakingMinutes(from: activeSummaries), 2)
    }

    func testStreakCarriesOverFromYesterdayBeforeTodayUnlock() {
        let calendar = Calendar(identifier: .gregorian)
        let ref = SayPassCalendar.date(fromISODay: "2026-12-16", calendar: calendar)!

        let summaries = [
            SessionDaySummary(dateISO: "2026-12-15", status: .unlocked, durationSeconds: 28),
            SessionDaySummary(dateISO: "2026-12-14", status: .unlocked, durationSeconds: 22)
        ]

        XCTAssertEqual(StreakCalculator.currentStreak(from: summaries, referenceDate: ref, calendar: calendar), 2)
    }

    func testHeatmapGenerates84DaysWithExpectedIntensityLevels() {
        let calendar = Calendar(identifier: .gregorian)
        let ref = SayPassCalendar.date(fromISODay: "2026-12-16", calendar: calendar)!
        let summaries = [
            SessionDaySummary(dateISO: "2026-12-16", status: .unlocked, durationSeconds: 50),
            SessionDaySummary(dateISO: "2026-12-15", status: .bypassed, durationSeconds: 0),
            SessionDaySummary(dateISO: "2026-12-14", status: .unlocked, durationSeconds: 15)
        ]

        let days = StreakCalculator.heatmapDays(from: summaries, weeks: 12, referenceDate: ref, calendar: calendar)
        XCTAssertEqual(days.count, 84)
        XCTAssertEqual(days.last?.dateISO, "2026-12-16")
        XCTAssertEqual(days.last?.intensityLevel, 4)
        XCTAssertEqual(days[82].intensityLevel, -1)
        XCTAssertEqual(days[81].intensityLevel, 1)
        XCTAssertEqual(days[80].intensityLevel, 0)
    }

    // MARK: - Weekly Emergency Bypass Policy

    func testEmergencyBypassAllowsOncePerISOWeekAndResetsNextWeek() {
        let calendar = Calendar(identifier: .iso8601)
        let wednesday = SayPassCalendar.date(fromISODay: "2026-12-16", calendar: calendar)!
        let fridaySameWeek = SayPassCalendar.date(fromISODay: "2026-12-18", calendar: calendar)!
        let mondayNextWeek = SayPassCalendar.date(fromISODay: "2026-12-21", calendar: calendar)!

        let initial = MorningShieldConfig()
        XCTAssertTrue(EmergencyBypassPolicy.canUseBypass(config: initial, on: wednesday, calendar: calendar))

        let afterUse = EmergencyBypassPolicy.applyBypass(to: initial, on: wednesday, calendar: calendar)
        XCTAssertEqual(afterUse.lastBypassedDateISO, "2026-12-16")
        XCTAssertFalse(EmergencyBypassPolicy.canUseBypass(config: afterUse, on: fridaySameWeek, calendar: calendar))
        XCTAssertEqual(EmergencyBypassPolicy.remainingBypassesThisWeek(config: afterUse, on: fridaySameWeek, calendar: calendar), 0)
        XCTAssertTrue(EmergencyBypassPolicy.canUseBypass(config: afterUse, on: mondayNextWeek, calendar: calendar))
    }

    // MARK: - Friend Circle & Snapshot Persistence

    @MainActor
    func testFriendCircleLifecycleAndOptInVoiceClipSync() {
        let suiteName = "saypass.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = FriendCircleService(defaults: defaults)
        XCTAssertEqual(service.circles.count, 1)

        let created = service.createCircle(
            name: "Dawn Speakers",
            userName: "Fahmil",
            language: .spanish,
            currentStatus: .locked,
            currentStreak: 0
        )
        XCTAssertNotNil(created)
        XCTAssertEqual(created?.inviteCode.count, 6)

        let invalidJoin = service.joinCircle(
            code: "AB1",
            userName: "Fahmil",
            language: .spanish,
            currentStatus: .locked,
            currentStreak: 0
        )
        if case .failure(let error) = invalidJoin {
            XCTAssertEqual(error, .invalidCodeLength)
        } else {
            XCTFail("Expected invalidCodeLength error")
        }

        let clip = SharedVoiceClip(durationSeconds: 26, promptTitle: "Morning Coffee", transcriptSnippet: "Hola buenos dias")
        service.syncCurrentUser(
            displayName: "Fahmil",
            language: .spanish,
            status: .unlocked,
            streak: 4,
            sharedClip: clip
        )

        let me = service.circles.first?.members.first(where: { $0.isCurrentUser })
        XCTAssertEqual(me?.status, .unlocked)
        XCTAssertEqual(me?.streak, 4)
        XCTAssertEqual(me?.sharedClip?.durationSeconds, 26)
    }

    func testWidgetSnapshotRoundTrip() {
        let suiteName = "saypass.snapshot.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let expected = SayPassWidgetSnapshot.placeholder
        SayPassSnapshotStore.save(expected, defaults: defaults)
        let loaded = SayPassSnapshotStore.load(defaults: defaults)

        XCTAssertEqual(loaded.language, expected.language)
        XCTAssertEqual(loaded.currentStreak, expected.currentStreak)
        XCTAssertEqual(loaded.promptTitle, expected.promptTitle)
        XCTAssertEqual(loaded.recentIntensities.count, 28)
    }

    // MARK: - Onboarding Scroll-to-Fluency Projection & Warm-Ups

    func testScrollToFluencyProjectionArithmetic() {
        let projection = ScrollToFluencyProjection(morningScrollMinutes: 30, targetSpeakingSeconds: 30)
        XCTAssertEqual(projection.yearlyScrollHours, 183)
        XCTAssertEqual(projection.yearlyScrollDays, 7.6, accuracy: 0.1)
        XCTAssertEqual(projection.yearlyConversations, 365)
        XCTAssertEqual(projection.yearlySpokenMinutes, 183)
        XCTAssertGreaterThan(projection.estimatedSpokenWordsPerYear, 10_000)
    }

    func testAllLanguagesProvideOnboardingWarmUpPhrases() {
        for language in TargetLanguage.allCases {
            let warmUp = language.onboardingWarmUp
            XCTAssertFalse(warmUp.phrase.isEmpty)
            XCTAssertFalse(warmUp.meaning.isEmpty)
            XCTAssertFalse(warmUp.matchTokens.isEmpty)
        }
    }
}
