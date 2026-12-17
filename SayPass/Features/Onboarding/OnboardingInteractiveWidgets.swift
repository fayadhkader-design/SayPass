import SwiftUI
import UIKit

/// Tactile horizontal precision drag ruler (`15m` – `180m`) modeled after Opal & Roots.
/// Fires crisp selection haptic detents at every 15-minute tick while live-updating
/// yearly days lost.
public struct HapticScrollRuler: View {
    @Binding public var minutes: Int

    @State private var dragStartMinutes: Int?
    private let minMinutes = 15
    private let maxMinutes = 180
    private let stepMinutes = 15
    private let selectionFeedback = UISelectionFeedbackGenerator()

    public init(minutes: Binding<Int>) {
        self._minutes = minutes
    }

    private var stepCount: Int {
        (maxMinutes - minMinutes) / stepMinutes
    }

    private var currentStepIndex: Int {
        (minutes - minMinutes) / stepMinutes
    }

    private var formattedDuration: String {
        if minutes < 60 {
            return "\(minutes) min"
        }
        let hrs = minutes / 60
        let rem = minutes % 60
        return rem == 0 ? "\(hrs) hr" : "\(hrs)h \(rem)m"
    }

    private var yearlyDaysLost: Double {
        (Double(minutes * 365) / 1440.0 * 10).rounded() / 10.0
    }

    public var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 4) {
                Text(formattedDuration)
                    .font(.system(size: 52, weight: .semibold, design: .default).monospacedDigit())
                    .foregroundStyle(SayPassTheme.studioInk)
                    .contentTransition(.numericText(value: Double(minutes)))

                Text("\(String(format: "%.1f", yearlyDaysLost)) full days a year before getting out of bed")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(SayPassTheme.bypassTerracotta)
                    .contentTransition(.numericText(value: yearlyDaysLost))
            }

            // Interactive precision tick ruler
            GeometryReader { geo in
                let width = geo.size.width
                let tickSpacing = width / CGFloat(stepCount)

                ZStack(alignment: .top) {
                    // Baseline hairline aligned under every tick mark
                    Rectangle()
                        .fill(SayPassTheme.separator)
                        .frame(height: 1)
                        .offset(y: 36)

                    // Tick marks with uniform 36pt baseline slot so labels align cleanly
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(0...stepCount, id: \.self) { idx in
                            let tickMinutes = minMinutes + idx * stepMinutes
                            let isHour = (tickMinutes % 60 == 0)
                            let isCurrent = (idx == currentStepIndex)
                            let isPassed = (idx <= currentStepIndex)

                            VStack(spacing: 8) {
                                Capsule(style: .continuous)
                                    .fill(
                                        isCurrent
                                            ? SayPassTheme.studioAmber
                                            : (isPassed ? SayPassTheme.studioAmber.opacity(0.55) : SayPassTheme.textTertiary.opacity(0.35))
                                    )
                                    .frame(
                                        width: isCurrent ? 3 : (isHour ? 2 : 1.25),
                                        height: isCurrent ? 34 : (isHour ? 22 : 12)
                                    )
                                    .frame(height: 36, alignment: .bottom)

                                Text(isHour ? "\(tickMinutes / 60)h" : (idx == 0 ? "15m" : ""))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(isCurrent ? SayPassTheme.studioAmber : SayPassTheme.textTertiary)
                                    .frame(height: 12)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if dragStartMinutes == nil {
                                selectionFeedback.prepare()
                                dragStartMinutes = minutes
                            }
                            let clampedX = max(0, min(width, value.location.x))
                            let rawIndex = Int((clampedX / max(1, tickSpacing)).rounded())
                            let nextMinutes = min(maxMinutes, max(minMinutes, minMinutes + rawIndex * stepMinutes))
                            if nextMinutes != minutes {
                                selectionFeedback.selectionChanged()
                                withAnimation(.snappy(duration: 0.14)) {
                                    minutes = nextMinutes
                                }
                            }
                        }
                        .onEnded { _ in
                            dragStartMinutes = nil
                        }
                )
            }
            .frame(height: 62)

            Text("Drag across the dial")
                .font(.caption)
                .foregroundStyle(SayPassTheme.textTertiary)
        }
    }
}

/// Interactive frosted-glass app lock grid modeled after Pushscroll, Steppin & Opal.
public struct FrostedAppTrapGrid: View {
    public let apps: [String]
    @Binding public var selectedApps: [String]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(apps: [String], selectedApps: Binding<[String]>) {
        self.apps = apps
        self._selectedApps = selectedApps
    }

    public var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(apps, id: \.self) { appName in
                let isLocked = selectedApps.contains(appName)
                Button {
                    toggle(appName)
                } label: {
                    VStack(spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(isLocked ? SayPassTheme.studioSurface : SayPassTheme.surface)
                                .frame(width: 44, height: 44)

                            Image(systemName: iconName(for: appName))
                                .font(.body.weight(.medium))
                                .foregroundStyle(isLocked ? SayPassTheme.textTertiary.opacity(0.45) : SayPassTheme.textPrimary)

                            if isLocked {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(.ultraThinMaterial)
                                    .frame(width: 44, height: 44)

                                Image(systemName: "lock.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(SayPassTheme.studioAmber)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }

                        Text(appName)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(isLocked ? SayPassTheme.studioInk : SayPassTheme.textSecondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 86)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isLocked ? SayPassTheme.surfaceElevated : SayPassTheme.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(isLocked ? SayPassTheme.studioAmber.opacity(0.55) : SayPassTheme.separator, lineWidth: isLocked ? 1 : 0.5)
                    )
                }
                .buttonStyle(SpringTactileButtonStyle())
                .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.72), value: isLocked)
            }
        }
    }

    private func toggle(_ name: String) {
        if selectedApps.contains(name) {
            if selectedApps.count > 1 {
                SayPassHaptics.tap()
                selectedApps.removeAll { $0 == name }
            }
        } else {
            SayPassHaptics.medium()
            selectedApps.append(name)
        }
    }

    public static func symbolName(for appName: String) -> String {
        switch appName.lowercased() {
        case "tiktok": "play.rectangle.fill"
        case "instagram": "camera.aperture"
        case "youtube": "play.fill"
        case "x": "bubble.left.and.bubble.right"
        case "reddit": "text.bubble"
        case "snapchat": "bolt.horizontal.circle"
        default: "app.fill"
        }
    }

    private func iconName(for appName: String) -> String {
        Self.symbolName(for: appName)
    }
}

/// Clearspace-inspired live impulse simulation: user taps their favorite scroll app
/// like they normally do at 8 AM, triggering a crisp frosted-glass shield slam.
public struct ClearspaceImpulseTile: View {
    public let appName: String
    public let isShieldSlammed: Bool
    public let isUnlocked: Bool
    public let onTapApp: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        appName: String,
        isShieldSlammed: Bool,
        isUnlocked: Bool,
        onTapApp: @escaping () -> Void
    ) {
        self.appName = appName
        self.isShieldSlammed = isShieldSlammed
        self.isUnlocked = isUnlocked
        self.onTapApp = onTapApp
    }

    public var body: some View {
        Button {
            onTapApp()
        } label: {
            VStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.16, green: 0.16, blue: 0.19),
                                    Color(red: 0.08, green: 0.08, blue: 0.10)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 92, height: 92)
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(
                                    isUnlocked
                                        ? SayPassTheme.studioSage.opacity(0.75)
                                        : (isShieldSlammed ? SayPassTheme.studioAmber.opacity(0.65) : SayPassTheme.studioInk.opacity(0.16)),
                                    lineWidth: 1.2
                                )
                        )

                    Image(systemName: FrostedAppTrapGrid.symbolName(for: appName))
                        .font(.system(size: 34, weight: .medium))
                        .foregroundStyle(isShieldSlammed && !isUnlocked ? SayPassTheme.textTertiary.opacity(0.28) : SayPassTheme.studioInk)

                    if isShieldSlammed && !isUnlocked {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .frame(width: 92, height: 92)

                        Image(systemName: "lock.fill")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundStyle(SayPassTheme.studioAmber)
                            .transition(.scale(scale: 1.5).combined(with: .opacity))
                    } else if isUnlocked {
                        Image(systemName: "lock.open.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(SayPassTheme.onAccent)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(SayPassTheme.studioSage))
                            .offset(x: 34, y: -34)
                            .transition(.scale.combined(with: .opacity))
                    }
                }

                Text(appName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(SayPassTheme.studioInk)
            }
            .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.68), value: isShieldSlammed)
            .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.68), value: isUnlocked)
        }
        .buttonStyle(SpringTactileButtonStyle())
        .disabled(isShieldSlammed)
    }
}
