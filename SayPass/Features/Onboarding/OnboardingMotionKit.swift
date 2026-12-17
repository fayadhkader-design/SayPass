import SwiftUI

// MARK: - Spatial Depth Slide Transition & Staggered Blur-to-Sharp Reveal

/// Spatial depth slide modifier inspired by Opal & Apple Vision transitions:
/// outgoing slides gently recede (scale 0.94 + soft blur + fade) while incoming
/// slides arrive smoothly with spring physics.
public struct SpatialDepthModifier: ViewModifier {
    public let offsetX: CGFloat
    public let scale: CGFloat
    public let blurRadius: CGFloat
    public let opacity: Double

    public func body(content: Content) -> some View {
        content
            .offset(x: offsetX)
            .scaleEffect(scale)
            .blur(radius: blurRadius)
            .opacity(opacity)
    }
}

public extension AnyTransition {
    static func spatialDepth(forward: Bool, reduceMotion: Bool) -> AnyTransition {
        if reduceMotion { return .opacity }
        let enterOffset: CGFloat = forward ? 28 : -28
        let exitOffset: CGFloat = forward ? -18 : 18
        return .asymmetric(
            insertion: .modifier(
                active: SpatialDepthModifier(offsetX: enterOffset, scale: 0.96, blurRadius: 5, opacity: 0),
                identity: SpatialDepthModifier(offsetX: 0, scale: 1.0, blurRadius: 0, opacity: 1)
            ),
            removal: .modifier(
                active: SpatialDepthModifier(offsetX: exitOffset, scale: 0.93, blurRadius: 6, opacity: 0),
                identity: SpatialDepthModifier(offsetX: 0, scale: 1.0, blurRadius: 0, opacity: 1)
            )
        )
    }
}

/// Staggered blur-to-sharp kinetic entrance for headlines and billboard numbers.
public struct BlurRevealModifier: ViewModifier {
    public let delay: Double
    public let offsetY: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false

    public func body(content: Content) -> some View {
        content
            .opacity(revealed ? 1 : 0)
            .offset(y: (revealed || reduceMotion) ? 0 : offsetY)
            .blur(radius: (revealed || reduceMotion) ? 0 : 8)
            .onAppear {
                if reduceMotion {
                    revealed = true
                } else {
                    withAnimation(.spring(response: 0.58, dampingFraction: 0.86).delay(delay)) {
                        revealed = true
                    }
                }
            }
    }
}

public extension View {
    func kineticReveal(delay: Double = 0, offsetY: CGFloat = 14) -> some View {
        modifier(BlurRevealModifier(delay: delay, offsetY: offsetY))
    }
}

/// Weighted tactile pill/card press physics matching Opal & Duolingo controls.
public struct SpringTactileButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.965 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.68), value: configuration.isPressed)
    }
}

// MARK: - Persistent Shared-Element Living Acoustic Orb

public enum LivingOrbState: Equatable {
    case dormant
    case awakened
    case listening
    case unlocked
}

/// Persistent hero orb shared across onboarding beats via `@Namespace`.
/// Combines Opal's tactile awakening object, One Sec's sinusoidal breathing wave,
/// and Speak's 3-state live audio-reactive orb.
public struct SayPassLivingOrb: View {
    public let state: LivingOrbState
    public let audioLevel: CGFloat
    public let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(state: LivingOrbState, audioLevel: CGFloat = 0.2, size: CGFloat = 148) {
        self.state = state
        self.audioLevel = audioLevel
        self.size = size
    }

    private var coreTint: Color {
        switch state {
        case .dormant: SayPassTheme.shieldSlate
        case .awakened, .listening: SayPassTheme.studioAmber
        case .unlocked: SayPassTheme.studioSage
        }
    }

    private var centerIcon: String {
        switch state {
        case .dormant: "lock.fill"
        case .awakened: "waveform"
        case .listening: "mic.fill"
        case .unlocked: "checkmark"
        }
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let breath = reduceMotion ? 0.5 : (sin(t * 2.1) * 0.5 + 0.5)
            let reactiveBoost: CGFloat = state == .listening ? max(0, min(1, audioLevel)) : 0
            let outerScale: CGFloat = 1.0 + CGFloat(breath) * 0.08 + reactiveBoost * 0.24
            let midScale: CGFloat = 1.0 + CGFloat(breath) * 0.04 + reactiveBoost * 0.14

            ZStack {
                // Soft concentric acoustic bloom (strictly earned on active/unlocked states)
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                coreTint.opacity(state == .dormant ? 0.14 : 0.34),
                                coreTint.opacity(state == .dormant ? 0.02 : 0.08),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: size * 0.12,
                            endRadius: size * 0.72
                        )
                    )
                    .frame(width: size * 1.42, height: size * 1.42)
                    .scaleEffect(outerScale)

                // Breathing outer precision ring
                Circle()
                    .stroke(coreTint.opacity(state == .dormant ? 0.26 : 0.55), lineWidth: 1.2)
                    .frame(width: size * 1.06, height: size * 1.06)
                    .scaleEffect(midScale)

                // Secondary subtle ripple while actively listening
                if state == .listening {
                    Circle()
                        .stroke(SayPassTheme.studioAmber.opacity(0.32), lineWidth: 1)
                        .frame(width: size * 1.24, height: size * 1.24)
                        .scaleEffect(outerScale)
                }

                // Precision 48-tick studio bezel
                Canvas { context, canvasSize in
                    let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                    let outerR = min(canvasSize.width, canvasSize.height) / 2 - 2
                    let count = 48
                    for i in 0..<count {
                        let angle = (Double(i) / Double(count)) * 2 * .pi - .pi / 2
                        let major = (i % 4 == 0)
                        let len: CGFloat = major ? 6.5 : 3.5
                        let innerR = outerR - len
                        var path = Path()
                        path.move(to: CGPoint(x: center.x + cos(angle) * innerR, y: center.y + sin(angle) * innerR))
                        path.addLine(to: CGPoint(x: center.x + cos(angle) * outerR, y: center.y + sin(angle) * outerR))
                        context.stroke(
                            path,
                            with: .color(coreTint.opacity(major ? 0.65 : 0.24)),
                            style: StrokeStyle(lineWidth: major ? 1.4 : 0.9, lineCap: .round)
                        )
                    }
                }
                .frame(width: size, height: size)

                // Dark studio core sphere
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.13, green: 0.13, blue: 0.15),
                                Color(red: 0.05, green: 0.05, blue: 0.06)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: size * 0.72, height: size * 0.72)
                    .overlay(
                        Circle()
                            .stroke(coreTint.opacity(0.45), lineWidth: 1)
                    )

                Image(systemName: centerIcon)
                    .font(.system(size: size * 0.22, weight: .semibold))
                    .foregroundStyle(state == .dormant ? SayPassTheme.studioInk : coreTint)
                    .contentTransition(.symbolEffect(.replace))
            }
            .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.76), value: state)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Speak-Style Live Word-by-Word Karaoke Flow Layout

/// Custom SwiftUI wrapping layout for live word-by-word karaoke highlighting.
public struct KaraokeFlowLayout: Layout {
    public var horizontalSpacing: CGFloat
    public var verticalSpacing: CGFloat

    public init(horizontalSpacing: CGFloat = 8, verticalSpacing: CGFloat = 8) {
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 320
        let rows = computeRows(maxWidth: maxWidth, subviews: subviews)
        let totalHeight = rows.reduce(CGFloat(0)) { partial, row in
            partial + row.height
        } + CGFloat(max(0, rows.count - 1)) * verticalSpacing
        return CGSize(width: maxWidth, height: totalHeight)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = computeRows(maxWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX + max(0, (bounds.width - row.width) / 2)
            for item in row.items {
                item.subview.place(
                    at: CGPoint(x: x, y: y + (row.height - item.size.height) / 2),
                    proposal: ProposedViewSize(item.size)
                )
                x += item.size.width + horizontalSpacing
            }
            y += row.height + verticalSpacing
        }
    }

    private struct RowItem {
        let subview: LayoutSubview
        let size: CGSize
    }

    private struct Row {
        var items: [RowItem] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func computeRows(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let projected = current.items.isEmpty ? size.width : current.width + horizontalSpacing + size.width
            if !current.items.isEmpty && projected > maxWidth {
                rows.append(current)
                current = Row(items: [RowItem(subview: subview, size: size)], width: size.width, height: size.height)
            } else {
                current.items.append(RowItem(subview: subview, size: size))
                current.width = projected
                current.height = max(current.height, size.height)
            }
        }
        if !current.items.isEmpty {
            rows.append(current)
        }
        return rows
    }
}

/// Word-by-word real-time karaoke display modeled after Speak's Speaking Card.
public struct KaraokePhraseView: View {
    public let phrase: String
    public let language: TargetLanguage
    public let liveTranscript: String
    public let isListening: Bool
    public let forceAllLit: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        phrase: String,
        language: TargetLanguage,
        liveTranscript: String,
        isListening: Bool = false,
        forceAllLit: Bool = false
    ) {
        self.phrase = phrase
        self.language = language
        self.liveTranscript = liveTranscript
        self.isListening = isListening
        self.forceAllLit = forceAllLit
    }

    private var tokens: [String] {
        if language.usesCharacterBasedCounting {
            // Split Japanese/Korean cleanly into short readable chunks (2–3 chars or space-delimited)
            let spaceParts = phrase.split(separator: " ").map(String.init)
            if spaceParts.count >= 2 { return spaceParts }
            let chars = Array(phrase)
            return stride(from: 0, to: chars.count, by: 3).map {
                String(chars[$0..<min($0 + 3, chars.count)])
            }
        }
        return phrase.split(separator: " ").map(String.init)
    }

    private func isTokenMatched(_ token: String) -> Bool {
        if forceAllLit { return true }
        guard !liveTranscript.isEmpty else { return false }
        let normTranscript = liveTranscript
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
        let cleaned = token
            .trimmingCharacters(in: CharacterSet.punctuationCharacters)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
        guard !cleaned.isEmpty else { return false }
        if normTranscript.contains(cleaned) { return true }
        if cleaned.count >= 4 {
            let prefix = String(cleaned.prefix(cleaned.count - 1))
            if normTranscript.contains(prefix) { return true }
        }
        return false
    }

    public var body: some View {
        KaraokeFlowLayout(horizontalSpacing: 7, verticalSpacing: 8) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { _, word in
                let lit = isTokenMatched(word)
                Text(word)
                    .font(SayPassType.editorialPrompt)
                    .foregroundStyle(
                        forceAllLit
                            ? SayPassTheme.studioSage
                            : (lit
                                ? SayPassTheme.studioAmber
                                : (isListening ? SayPassTheme.studioInk.opacity(0.42) : SayPassTheme.studioInk))
                    )
                    .scaleEffect(lit && !reduceMotion ? 1.06 : 1.0)
                    .animation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.65), value: lit)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
