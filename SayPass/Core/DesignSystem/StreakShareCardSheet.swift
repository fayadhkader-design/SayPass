import SwiftUI
import UIKit

/// Minimalist, exportable dark-studio Streak Proof Card for sharing milestones.
public struct StreakShareCardSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let streakDays: Int
    public let language: TargetLanguage
    public let tier: FluencyTier
    public let totalMinutes: Int
    public let recentDays: [HeatmapDay]
    public let todayPromptTitle: String

    @State private var renderedImage: UIImage?

    public init(
        streakDays: Int,
        language: TargetLanguage,
        tier: FluencyTier,
        totalMinutes: Int,
        recentDays: [HeatmapDay],
        todayPromptTitle: String
    ) {
        self.streakDays = streakDays
        self.language = language
        self.tier = tier
        self.totalMinutes = totalMinutes
        self.recentDays = Array(recentDays.suffix(42))
        self.todayPromptTitle = todayPromptTitle
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                SayPassCanvas()

                VStack(spacing: 24) {
                    cardContent
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .shadow(color: .black.opacity(0.28), radius: 22, x: 0, y: 12)
                        .padding(.horizontal, 24)

                    if let renderedImage {
                        let transferable = Image(uiImage: renderedImage)
                        ShareLink(
                            item: transferable,
                            preview: SharePreview(
                                "Day \(max(1, streakDays)) · \(language.displayName) · SayPass",
                                image: transferable
                            )
                        ) {
                            Label("Share Proof Card", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(SayPassPrimaryButtonStyle())
                        .padding(.horizontal, 24)
                    }

                    Spacer(minLength: 8)
                }
                .padding(.top, 16)
            }
            .navigationTitle("Streak Proof")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                renderShareImage()
            }
        }
    }

    private var cardContent: some View {
        let weeks = stride(from: 0, to: recentDays.count, by: 7).map { start in
            Array(recentDays[start..<min(start + 7, recentDays.count)])
        }

        return VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .center) {
                HStack(spacing: 7) {
                    Image(systemName: "waveform")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SayPassTheme.studioAmber)
                    Text("SayPass")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SayPassTheme.studioInk)
                }
                Spacer()
                Text("\(language.displayName) · \(tier.displayName)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(SayPassTheme.studioSecondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Day \(max(1, streakDays))")
                    .font(.system(.largeTitle, design: .serif, weight: .semibold))
                    .foregroundStyle(SayPassTheme.studioInk)

                Text("Spoke \(language.displayName) aloud before unlocking apps.")
                    .font(.subheadline)
                    .foregroundStyle(SayPassTheme.studioSecondary)
            }

            // Compact 6-week consistency grid
            HStack(spacing: 6) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { _, col in
                    VStack(spacing: 6) {
                        ForEach(col) { day in
                            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                .fill(staticCardHeatmapFill(for: day.intensityLevel))
                                .frame(width: 18, height: 18)
                        }
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 14) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(totalMinutes)m")
                            .font(.title2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(SayPassTheme.studioInk)
                        Text("Spoken total")
                            .font(.caption2)
                            .foregroundStyle(SayPassTheme.studioSecondary)
                    }
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(language.shortCode)
                            .font(.title2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(SayPassTheme.studioAmber)
                        Text(language.nativeName)
                            .font(.caption2)
                            .foregroundStyle(SayPassTheme.studioSecondary)
                    }
                }
            }

            Rectangle()
                .fill(SayPassTheme.studioInk.opacity(0.1))
                .frame(height: 0.5)

            HStack {
                Text(todayPromptTitle)
                    .font(.caption)
                    .foregroundStyle(SayPassTheme.studioSecondary)
                    .lineLimit(1)
                Spacer()
                Text("Speak to Unlock")
                    .font(.caption)
                    .foregroundStyle(SayPassTheme.studioSecondary.opacity(0.8))
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SayPassTheme.studioCanvas)
    }

    private func staticCardHeatmapFill(for intensity: Int) -> Color {
        switch intensity {
        case -1:
            return Color(red: 0.875, green: 0.416, blue: 0.384).opacity(0.75)
        case 1:
            return SayPassTheme.studioSage.opacity(0.32)
        case 2:
            return SayPassTheme.studioSage.opacity(0.55)
        case 3:
            return SayPassTheme.studioSage.opacity(0.78)
        case 4...:
            return SayPassTheme.studioSage
        default:
            return SayPassTheme.studioElevated
        }
    }

    @MainActor
    private func renderShareImage() {
        let renderer = ImageRenderer(
            content: cardContent
                .frame(width: 360)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        )
        renderer.scale = 3.0
        renderedImage = renderer.uiImage
    }
}
