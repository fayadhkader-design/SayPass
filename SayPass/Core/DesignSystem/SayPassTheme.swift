import SwiftUI
import UIKit

/// Quiet Studio palette — Latent-first dark obsidian with warm alabaster Adaptive Light Mode.
/// Restrained semantic color: warm amber-sand (voice), sage (unlocked), slate (shield), terracotta (bypass).
public enum SayPassTheme {
    private static func dynamicColor(
        light: (CGFloat, CGFloat, CGFloat, CGFloat),
        dark: (CGFloat, CGFloat, CGFloat, CGFloat)
    ) -> Color {
        Color(
            uiColor: UIColor { traits in
                if traits.userInterfaceStyle == .dark {
                    return UIColor(red: dark.0, green: dark.1, blue: dark.2, alpha: dark.3)
                }
                return UIColor(red: light.0, green: light.1, blue: light.2, alpha: light.3)
            }
        )
    }

    public static let canvas = dynamicColor(
        light: (0.965, 0.957, 0.937, 1.0), // #F6F4EF
        dark: (0.039, 0.039, 0.047, 1.0)   // #0A0A0C
    )

    public static let surface = dynamicColor(
        light: (1.000, 1.000, 1.000, 1.0), // #FFFFFF
        dark: (0.078, 0.078, 0.090, 1.0)   // #141417
    )

    public static let surfaceElevated = dynamicColor(
        light: (0.925, 0.914, 0.886, 1.0), // #ECE9E2
        dark: (0.118, 0.118, 0.133, 1.0)   // #1E1E22
    )

    public static let separator = dynamicColor(
        light: (0.082, 0.078, 0.071, 0.09),
        dark: (0.961, 0.949, 0.925, 0.10)
    )

    public static let accent = dynamicColor(
        light: (0.710, 0.455, 0.157, 1.0), // #B57428
        dark: (0.878, 0.643, 0.345, 1.0)   // #E0A458
    )

    public static let onAccent = dynamicColor(
        light: (1.000, 1.000, 1.000, 1.0), // #FFFFFF
        dark: (0.071, 0.063, 0.055, 1.0)   // #12100E
    )

    public static let sage = dynamicColor(
        light: (0.169, 0.431, 0.310, 1.0), // #2B6E4F
        dark: (0.341, 0.655, 0.498, 1.0)   // #57A77F
    )

    public static let shieldSlate = dynamicColor(
        light: (0.275, 0.384, 0.502, 1.0), // #466280
        dark: (0.518, 0.635, 0.761, 1.0)   // #84A2C2
    )

    public static let bypassTerracotta = dynamicColor(
        light: (0.737, 0.259, 0.231, 1.0), // #BC423B
        dark: (0.875, 0.416, 0.384, 1.0)   // #DF6A62
    )

    public static let textPrimary = dynamicColor(
        light: (0.082, 0.078, 0.071, 1.0), // #151412
        dark: (0.961, 0.949, 0.925, 1.0)   // #F5F2EC
    )

    public static let textSecondary = dynamicColor(
        light: (0.361, 0.345, 0.318, 1.0), // #5C5851
        dark: (0.643, 0.627, 0.600, 1.0)   // #A4A099
    )

    public static let textTertiary = dynamicColor(
        light: (0.447, 0.431, 0.400, 1.0), // #726E66
        dark: (0.478, 0.467, 0.443, 1.0)   // #7A7771
    )

    // MARK: - Pitch-Black OLED Speaking Studio Tokens

    public static let studioCanvas = Color(red: 0.0, green: 0.0, blue: 0.0)
    public static let studioSurface = Color(red: 0.067, green: 0.067, blue: 0.078) // #111114
    public static let studioElevated = Color(red: 0.114, green: 0.114, blue: 0.129)
    public static let studioAmber = Color(red: 0.878, green: 0.643, blue: 0.345)   // #E0A458
    public static let studioSage = Color(red: 0.341, green: 0.655, blue: 0.498)    // #57A77F
    public static let studioInk = Color(red: 0.961, green: 0.949, blue: 0.925)     // #F5F2EC
    public static let studioSecondary = Color(red: 0.604, green: 0.588, blue: 0.561)

    public static func color(for status: DailyUnlockStatus) -> Color {
        switch status {
        case .unlocked: sage
        case .locked: shieldSlate
        case .bypassed: bypassTerracotta
        }
    }

    public static func heatmapFill(for intensity: Int) -> Color {
        switch intensity {
        case -1:
            return bypassTerracotta.opacity(0.75)
        case 1:
            return sage.opacity(0.32)
        case 2:
            return sage.opacity(0.55)
        case 3:
            return sage.opacity(0.78)
        case 4...:
            return sage
        default:
            return surfaceElevated
        }
    }
}

public enum SayPassType {
    /// Landmark display voice using Apple New York serif (Dynamic Type enabled).
    public static let editorialHero = Font.system(.largeTitle, design: .serif, weight: .semibold)
    public static let editorialPrompt = Font.system(.title2, design: .serif, weight: .medium)
    public static let editorialSection = Font.system(.title3, design: .serif, weight: .semibold)

    /// Latent-inspired crisp tabular numerals in SF Pro.
    public static let heroNumeral = Font.system(.largeTitle, design: .default, weight: .semibold).monospacedDigit()
    public static let stopwatch = Font.system(.largeTitle, design: .default, weight: .light).monospacedDigit()
    public static let statNumeral = Font.title2.weight(.semibold).monospacedDigit()
    public static let compactNumeral = Font.subheadline.weight(.medium).monospacedDigit()
    public static let code = Font.body.weight(.medium).monospacedDigit()
}

public enum SayPassHaptics {
    @MainActor
    public static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    @MainActor
    public static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    @MainActor
    public static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    @MainActor
    public static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}

public struct SayPassCanvas: View {
    public init() {}

    public var body: some View {
        SayPassTheme.canvas
            .ignoresSafeArea()
    }
}

public struct SayPassPrimaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let fill: Color
    private let ink: Color

    public init(fill: Color = SayPassTheme.accent, ink: Color = SayPassTheme.onAccent) {
        self.fill = fill
        self.ink = ink
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 18)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(fill.opacity(configuration.isPressed ? 0.86 : 1.0))
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

public struct SayPassSecondaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(SayPassTheme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 16)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(SayPassTheme.surfaceElevated.opacity(configuration.isPressed ? 0.72 : 1.0))
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.988 : 1.0)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

/// Architectural vertical acoustic waveform bars driven by real microphone decibels.
public struct VoiceCadenceWave: View {
    public let levels: [CGFloat]
    public let isActive: Bool
    public let tint: Color
    public let maxHeight: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        levels: [CGFloat],
        isActive: Bool,
        tint: Color = SayPassTheme.studioAmber,
        maxHeight: CGFloat = 56
    ) {
        self.levels = levels
        self.isActive = isActive
        self.tint = tint
        self.maxHeight = maxHeight
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 4) {
            ForEach(Array(levels.enumerated()), id: \.offset) { index, level in
                let centerBias = 1.0 - abs(Double(index) - Double(levels.count - 1) / 2.0) / Double(max(1, levels.count))
                let restingHeight = max(6, maxHeight * CGFloat(0.14 + centerBias * 0.16))
                let activeHeight = max(8, maxHeight * level * CGFloat(0.62 + centerBias * 0.38))
                let height = isActive ? activeHeight : restingHeight

                Capsule(style: .continuous)
                    .fill(isActive ? tint : tint.opacity(0.32))
                    .frame(width: 3, height: height)
                    .animation(
                        reduceMotion ? nil : .easeOut(duration: 0.12),
                        value: height
                    )
            }
        }
        .frame(height: maxHeight)
        .accessibilityHidden(true)
    }
}

/// Compact inline acoustic bar graphic for shared Friend Circle voice clips.
public struct InlineClipWaveform: View {
    public let progress: Double
    public let isPlaying: Bool
    public let tint: Color

    private let pattern: [CGFloat] = [
        0.35, 0.62, 0.48, 0.85, 0.70, 0.40, 0.92, 0.66, 0.50, 0.78,
        0.54, 0.88, 0.44, 0.72, 0.60, 0.82, 0.38, 0.56, 0.74, 0.42
    ]

    public init(progress: Double, isPlaying: Bool, tint: Color = SayPassTheme.accent) {
        self.progress = progress
        self.isPlaying = isPlaying
        self.tint = tint
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(Array(pattern.enumerated()), id: \.offset) { index, factor in
                let threshold = Double(index + 1) / Double(pattern.count)
                let filled = isPlaying && progress >= threshold
                Capsule(style: .continuous)
                    .fill(filled ? tint : SayPassTheme.textTertiary.opacity(0.45))
                    .frame(width: 2.5, height: max(5, 22 * factor))
            }
        }
        .frame(height: 22)
        .accessibilityHidden(true)
    }
}
