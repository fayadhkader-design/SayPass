import SwiftUI

/// High-craft Home Screen Streak Hero Card inspired by Opal, HabitKit, and Duolingo.
/// Displays the bold daily flame count, earned Streak Shield pill, and 7-day rolling M–S strip.
public struct StreakHeroCardView: View {
    public let currentStreak: Int
    public let longestStreak: Int
    public let weekDays: [RollingWeekDay]
    public let shieldStatus: StreakShieldStatus
    public let unlockedToday: Bool
    public let onTapShare: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulseRing = false

    public init(
        currentStreak: Int,
        longestStreak: Int,
        weekDays: [RollingWeekDay],
        shieldStatus: StreakShieldStatus,
        unlockedToday: Bool,
        onTapShare: @escaping () -> Void
    ) {
        self.currentStreak = currentStreak
        self.longestStreak = longestStreak
        self.weekDays = weekDays
        self.shieldStatus = shieldStatus
        self.unlockedToday = unlockedToday
        self.onTapShare = onTapShare
    }

    private var isAtRiskTonight: Bool {
        weekDays.contains { $0.state == .todayAtRisk }
    }

    private var accentColor: Color {
        if isAtRiskTonight { return SayPassTheme.bypassTerracotta }
        if unlockedToday { return SayPassTheme.sage }
        return SayPassTheme.accent
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header: Flame + big streak count on left, Shield badge on right
            HStack(alignment: .center, spacing: 12) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(accentColor.opacity(currentStreak > 0 || unlockedToday ? 0.16 : 0.08))
                            .frame(width: 42, height: 42)

                        Image(systemName: currentStreak > 0 ? "flame.fill" : "flame")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(currentStreak > 0 ? accentColor : SayPassTheme.textTertiary)
                            .symbolEffect(.bounce, value: currentStreak)
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text("\(currentStreak)")
                                .font(.system(size: 28, weight: .bold, design: .default).monospacedDigit())
                                .foregroundStyle(SayPassTheme.textPrimary)
                                .contentTransition(.numericText(value: Double(currentStreak)))

                            Text(currentStreak == 1 ? "day streak" : "day streak")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(SayPassTheme.textSecondary)
                        }

                        Text(statusSubtitle)
                            .font(.caption)
                            .foregroundStyle(isAtRiskTonight ? SayPassTheme.bypassTerracotta : SayPassTheme.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                Button {
                    SayPassHaptics.tap()
                    onTapShare()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: shieldStatus.earnedShields > 0 ? "shield.fill" : "shield")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(shieldStatus.earnedShields > 0 ? SayPassTheme.sage : SayPassTheme.textTertiary)

                        Text(shieldBadgeLabel)
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(SayPassTheme.textPrimary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule(style: .continuous)
                            .fill(SayPassTheme.surfaceElevated)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(SayPassTheme.separator, lineWidth: 0.75)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Streak shield status and share streak")
            }

            // 7-day rolling M–S completion strip
            HStack(spacing: 0) {
                ForEach(weekDays) { day in
                    VStack(spacing: 6) {
                        dayCircle(for: day)

                        Text(day.weekdayLetter)
                            .font(.caption2.weight(day.isToday ? .bold : .medium))
                            .foregroundStyle(day.isToday ? SayPassTheme.textPrimary : SayPassTheme.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(SayPassTheme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(
                    isAtRiskTonight
                        ? SayPassTheme.bypassTerracotta.opacity(0.45)
                        : (unlockedToday ? SayPassTheme.sage.opacity(0.28) : SayPassTheme.separator),
                    lineWidth: 1
                )
        )
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                pulseRing = true
            }
        }
    }

    @ViewBuilder
    private func dayCircle(for day: RollingWeekDay) -> some View {
        ZStack {
            switch day.state {
            case .completed:
                Circle()
                    .fill(SayPassTheme.sage)
                    .frame(width: 28, height: 28)
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(SayPassTheme.onAccent)

            case .todayPending:
                Circle()
                    .stroke(SayPassTheme.accent.opacity(pulseRing ? 0.95 : 0.45), lineWidth: 2)
                    .frame(width: 28, height: 28)
                Circle()
                    .fill(SayPassTheme.accent)
                    .frame(width: 7, height: 7)

            case .todayAtRisk:
                Circle()
                    .stroke(SayPassTheme.bypassTerracotta.opacity(pulseRing ? 1.0 : 0.45), lineWidth: 2)
                    .frame(width: 28, height: 28)
                Image(systemName: "exclamationmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(SayPassTheme.bypassTerracotta)

            case .bypassed:
                Circle()
                    .fill(SayPassTheme.bypassTerracotta.opacity(0.18))
                    .frame(width: 28, height: 28)
                Circle()
                    .fill(SayPassTheme.bypassTerracotta)
                    .frame(width: 7, height: 7)

            case .missed:
                Circle()
                    .fill(SayPassTheme.surfaceElevated.opacity(0.75))
                    .frame(width: 28, height: 28)

            case .future:
                Circle()
                    .stroke(SayPassTheme.separator, lineWidth: 1)
                    .frame(width: 28, height: 28)
            }
        }
    }

    private var statusSubtitle: String {
        if unlockedToday {
            return longestStreak > currentStreak
                ? "Today locked in · Best \(longestStreak)d"
                : "Today locked in · Apps open"
        }
        if isAtRiskTonight {
            return "Unlock before midnight to save streak"
        }
        if currentStreak == 0 {
            return "Finish 1 challenge to ignite Day 1"
        }
        return "Complete today's challenge to keep it alive"
    }

    private var shieldBadgeLabel: String {
        if shieldStatus.earnedShields > 0 {
            return "\(shieldStatus.earnedShields) Shield\(shieldStatus.earnedShields == 1 ? "" : "s")"
        }
        return "\(shieldStatus.daysUntilNextShield)d to Shield"
    }
}
