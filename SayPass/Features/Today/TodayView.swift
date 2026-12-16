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

    private var totalMinutes: Int {
        StreakCalculator.totalSpeakingMinutes(from: summaries)
    }

    private var heatmapDays: [HeatmapDay] {
        StreakCalculator.heatmapDays(from: summaries, weeks: 12)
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
                VStack(alignment: .leading, spacing: 24) {
                    ritualStage
                    metricsLedger
                    heatmapSection

                    if !logs.isEmpty {
                        recentSessionsSection
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("Today")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 16) {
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

    // MARK: - Morning Ritual Stage

    private var ritualStage: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: statusIcon)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.color(for: status))

                Text(statusHeadline)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.color(for: status))

                Spacer()

                Text("\(prompt.language.displayName) · \(prompt.tier.displayName)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(SayPassTheme.textSecondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(prompt.title)
                    .font(SayPassType.editorialPrompt)
                    .foregroundStyle(SayPassTheme.textPrimary)

                Text(prompt.scenario)
                    .font(.body)
                    .foregroundStyle(SayPassTheme.textSecondary)
                    .lineSpacing(3)
            }

            if status == .unlocked, let todayLog {
                unlockedSummaryBlock(log: todayLog)
            } else {
                VStack(spacing: 10) {
                    Button {
                        SayPassHaptics.medium()
                        appState.showSpeakingStudio = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "waveform")
                            Text(status == .bypassed ? "Speak Anyway" : "Start Speaking · \(prompt.tier.targetSpeakingSeconds)s")
                        }
                    }
                    .buttonStyle(SayPassPrimaryButtonStyle())

                    HStack {
                        Button {
                            SayPassHaptics.tap()
                            appState.shuffleTodayPrompt()
                        } label: {
                            Label("Different prompt", systemImage: "arrow.triangle.2.circlepath")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(SayPassTheme.textSecondary)
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Text(prompt.settingTag)
                            .font(.footnote)
                            .foregroundStyle(SayPassTheme.textTertiary)
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(SayPassTheme.surface)
        )
    }

    private func unlockedSummaryBlock(log: DailySessionLog) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Rectangle()
                .fill(SayPassTheme.separator)
                .frame(height: 0.5)

            HStack(spacing: 14) {
                Text("\(log.durationSeconds)s spoken")
                    .font(SayPassType.compactNumeral)
                    .foregroundStyle(SayPassTheme.textPrimary)

                Text("Score \(log.score)")
                    .font(SayPassType.compactNumeral)
                    .foregroundStyle(SayPassTheme.sage)

                Spacer()

                if log.sharedToCircle {
                    Label("Shared", systemImage: "person.2")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(SayPassTheme.textSecondary)
                }
            }

            if !log.strengthNote.isEmpty {
                Text(log.strengthNote)
                    .font(.subheadline)
                    .foregroundStyle(SayPassTheme.textSecondary)
            }

            HStack(spacing: 10) {
                if let url = log.localClipURL {
                    let clipID = "today-\(log.dateISO)"
                    let isPlaying = appState.clipPlayer.playingIdentifier == clipID
                    Button {
                        SayPassHaptics.tap()
                        appState.clipPlayer.togglePlay(id: clipID, url: url, simulatedDuration: log.durationSeconds)
                    } label: {
                        Label(isPlaying ? "Stop Clip" : "Replay Clip", systemImage: isPlaying ? "stop.fill" : "play.fill")
                    }
                    .buttonStyle(SayPassSecondaryButtonStyle())
                }

                Button {
                    SayPassHaptics.tap()
                    appState.shuffleTodayPrompt()
                    appState.showSpeakingStudio = true
                } label: {
                    Text("Practice Another")
                }
                .buttonStyle(SayPassSecondaryButtonStyle())
            }
        }
    }

    // MARK: - Latent-Style Metric Ledger

    private var metricsLedger: some View {
        let primaryCircle = appState.circleService.primaryCircle
        let circleRatio = primaryCircle.map { "\($0.unlockedCount)/\($0.members.count)" } ?? "—"

        return HStack(spacing: 0) {
            metricCell(
                value: "\(currentStreak)",
                label: currentStreak == 1 ? "Day streak" : "Day streak"
            )

            verticalDivider

            metricCell(
                value: "\(totalMinutes)m",
                label: "Spoken total"
            )

            verticalDivider

            Button {
                SayPassHaptics.tap()
                appState.selectedTab = .circle
            } label: {
                metricCell(
                    value: circleRatio,
                    label: "Circle today"
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(SayPassTheme.surface)
        )
    }

    private func metricCell(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(SayPassType.heroNumeral)
                .foregroundStyle(SayPassTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(label)
                .font(.caption)
                .foregroundStyle(SayPassTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 48)
    }

    private var verticalDivider: some View {
        Rectangle()
            .fill(SayPassTheme.separator)
            .frame(width: 0.5, height: 38)
    }

    // MARK: - 12-Week Consistency Heatmap

    private var heatmapSection: some View {
        SpeakingHeatmapView(days: heatmapDays)
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(SayPassTheme.surface)
            )
    }

    // MARK: - Recent Sessions

    private var recentSessionsSection: some View {
        let recent = Array(logs.prefix(5))

        return VStack(alignment: .leading, spacing: 10) {
            Text("Recent")
                .font(.headline)
                .foregroundStyle(SayPassTheme.textPrimary)
                .padding(.horizontal, 4)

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
                    .padding(.horizontal, 16)
                    .frame(minHeight: 54)

                    if idx < recent.count - 1 {
                        Rectangle()
                            .fill(SayPassTheme.separator)
                            .frame(height: 0.5)
                            .padding(.leading, 44)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(SayPassTheme.surface)
            )
        }
    }

    private var statusIcon: String {
        switch status {
        case .locked: "lock.shield"
        case .unlocked: "checkmark.circle.fill"
        case .bypassed: "exclamationmark.triangle"
        }
    }

    private var statusHeadline: String {
        switch status {
        case .locked:
            let count = appState.shieldService.effectiveShieldedCount
            if count > 0 {
                return "\(count) app\(count == 1 ? "" : "s") locked"
            }
            return "Morning lock ready"
        case .unlocked:
            return "Unlocked for today"
        case .bypassed:
            return "Unlocked via weekly bypass"
        }
    }

    private func formattedDate(_ iso: String) -> String {
        if iso == appState.todayISO {
            return "Today"
        }
        guard let date = SayPassCalendar.date(fromISODay: iso) else { return iso }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }
}
