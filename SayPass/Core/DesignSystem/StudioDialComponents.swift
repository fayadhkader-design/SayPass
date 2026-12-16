import SwiftUI

/// Precision 60-tick architectural studio dial inspired by Latent and Steppin.
/// Sits directly on the obsidian/alabaster canvas without a wrapping card box.
public struct PrecisionStudioDial: View {
    public let status: DailyUnlockStatus
    public let centerPrimary: String
    public let centerSecondary: String
    public let progress: Double
    public let isLiveSpeaking: Bool
    public let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        status: DailyUnlockStatus,
        centerPrimary: String,
        centerSecondary: String,
        progress: Double,
        isLiveSpeaking: Bool = false,
        size: CGFloat = 228
    ) {
        self.status = status
        self.centerPrimary = centerPrimary
        self.centerSecondary = centerSecondary
        self.progress = progress
        self.isLiveSpeaking = isLiveSpeaking
        self.size = size
    }

    private var activeTint: Color {
        if isLiveSpeaking {
            return progress >= 1.0 ? SayPassTheme.sage : SayPassTheme.accent
        }
        return SayPassTheme.color(for: status)
    }

    private var statusSymbol: String {
        if isLiveSpeaking {
            return progress >= 1.0 ? "checkmark" : "waveform"
        }
        switch status {
        case .locked: return "lock.fill"
        case .unlocked: return "lock.open.fill"
        case .bypassed: return "exclamationmark.triangle.fill"
        }
    }

    public var body: some View {
        ZStack {
            // 60 precision studio perimeter ticks
            Canvas { context, canvasSize in
                let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                let outerRadius = min(canvasSize.width, canvasSize.height) / 2 - 4
                let tickCount = 60
                let activeTicks = Int((min(max(progress, 0), 1) * Double(tickCount)).rounded())

                for i in 0..<tickCount {
                    let angle = (Double(i) / Double(tickCount)) * 2 * .pi - .pi / 2
                    let isMajor = (i % 5 == 0)
                    let length: CGFloat = isMajor ? 10 : 5.5
                    let innerRadius = outerRadius - length

                    let p1 = CGPoint(
                        x: center.x + cos(angle) * innerRadius,
                        y: center.y + sin(angle) * innerRadius
                    )
                    let p2 = CGPoint(
                        x: center.x + cos(angle) * outerRadius,
                        y: center.y + sin(angle) * outerRadius
                    )

                    var path = Path()
                    path.move(to: p1)
                    path.addLine(to: p2)

                    let isLit = i < activeTicks
                    let tickColor: Color = isLit
                        ? activeTint
                        : SayPassTheme.textTertiary.opacity(isMajor ? 0.36 : 0.18)

                    context.stroke(
                        path,
                        with: .color(tickColor),
                        style: StrokeStyle(lineWidth: isMajor ? 1.6 : 1.0, lineCap: .round)
                    )
                }
            }
            .frame(width: size, height: size)

            // Crisp inner hairline track + smooth progress arc
            Circle()
                .stroke(SayPassTheme.separator, lineWidth: 1)
                .frame(width: size - 36, height: size - 36)

            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(
                    activeTint,
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: size - 36, height: size - 36)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: progress)

            // Center editorial + tabular focus readout
            VStack(spacing: 6) {
                Image(systemName: statusSymbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(activeTint)
                    .contentTransition(.symbolEffect(.replace))

                Text(centerPrimary)
                    .font(.system(.largeTitle, design: .default, weight: .semibold).monospacedDigit())
                    .foregroundStyle(SayPassTheme.textPrimary)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(centerSecondary)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(SayPassTheme.textSecondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 28)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .combine)
    }
}

/// Tactile lock-to-unlock badge animation used during Onboarding's hero hook
/// and the live First Speaking Moment unlock payoff.
public struct KineticAppUnlockPill: View {
    public let appName: String
    public let isUnlocked: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(appName: String, isUnlocked: Bool) {
        self.appName = appName
        self.isUnlocked = isUnlocked
    }

    public var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isUnlocked ? "lock.open.fill" : "lock.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isUnlocked ? SayPassTheme.sage : SayPassTheme.shieldSlate)
                .contentTransition(.symbolEffect(.replace))

            Text(appName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(SayPassTheme.textPrimary)

            Text(isUnlocked ? "Unlocked" : "Locked")
                .font(.caption.weight(.medium))
                .foregroundStyle(isUnlocked ? SayPassTheme.sage : SayPassTheme.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            Capsule(style: .continuous)
                .fill(SayPassTheme.surface)
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(
                            isUnlocked ? SayPassTheme.sage.opacity(0.45) : SayPassTheme.separator,
                            lineWidth: 1
                        )
                )
        )
        .scaleEffect(isUnlocked && !reduceMotion ? 1.03 : 1.0)
        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.72), value: isUnlocked)
    }
}

/// Tactile 1.8-second press-and-hold biometric-style seal for sealing the user's
/// morning commitment pact at the finale of onboarding.
public struct HoldToSealPactButton: View {
    public let title: String
    public let onSealed: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHolding = false
    @State private var progress: Double = 0
    @State private var isSealed = false
    @State private var timer: Timer?
    @State private var lastTickStep = 0

    private let holdDuration: TimeInterval = 1.6

    public init(title: String = "Hold to seal your pact", onSealed: @escaping () -> Void) {
        self.title = title
        self.onSealed = onSealed
    }

    public var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(isSealed ? SayPassTheme.sage.opacity(0.14) : SayPassTheme.surface)
                    .frame(width: 112, height: 112)

                Circle()
                    .stroke(SayPassTheme.separator, lineWidth: 2)
                    .frame(width: 112, height: 112)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        isSealed ? SayPassTheme.sage : SayPassTheme.accent,
                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 112, height: 112)
                    .animation(reduceMotion ? nil : .linear(duration: 0.04), value: progress)

                Image(systemName: isSealed ? "checkmark" : "waveform")
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(isSealed ? SayPassTheme.sage : (isHolding ? SayPassTheme.accent : SayPassTheme.textPrimary))
                    .scaleEffect(isHolding && !reduceMotion ? 1.12 : 1.0)
                    .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.7), value: isHolding)
                    .contentTransition(.symbolEffect(.replace))
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !isSealed, !isHolding else { return }
                        beginHold()
                    }
                    .onEnded { _ in
                        guard !isSealed else { return }
                        cancelHold()
                    }
            )
            .accessibilityLabel(title)
            .accessibilityHint("Press and hold for two seconds to commit to your morning speaking ritual.")

            Text(isSealed ? "Pact sealed." : (isHolding ? "Keep holding..." : title))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isSealed ? SayPassTheme.sage : SayPassTheme.textSecondary)
        }
        .onDisappear {
            timer?.invalidate()
            timer = nil
        }
    }

    private func beginHold() {
        isHolding = true
        progress = 0
        lastTickStep = 0
        SayPassHaptics.tap()
        let start = Date.now

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { _ in
            Task { @MainActor in
                guard isHolding else { return }
                let elapsed = Date.now.timeIntervalSince(start)
                let next = min(1.0, elapsed / holdDuration)
                progress = next

                let step = Int(next * 6)
                if step > lastTickStep && step < 6 {
                    lastTickStep = step
                    if step >= 4 {
                        SayPassHaptics.medium()
                    } else {
                        SayPassHaptics.tap()
                    }
                }

                if next >= 1.0 {
                    timer?.invalidate()
                    timer = nil
                    isHolding = false
                    isSealed = true
                    SayPassHaptics.success()
                    try? await Task.sleep(for: .milliseconds(360))
                    onSealed()
                }
            }
        }
    }

    private func cancelHold() {
        timer?.invalidate()
        timer = nil
        isHolding = false
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            progress = 0
        }
    }
}
