import ActivityKit
import SwiftUI
import WidgetKit

struct SayPassLiveActivity: Widget {
    private let amber = Color(red: 0.878, green: 0.643, blue: 0.345)
    private let sage = Color(red: 0.341, green: 0.655, blue: 0.498)
    private let ink = Color(red: 0.961, green: 0.949, blue: 0.925)
    private let secondary = Color(red: 0.643, green: 0.627, blue: 0.600)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SayPassActivityAttributes.self) { context in
            HStack(spacing: 14) {
                Image(systemName: context.state.status == .unlocked ? "checkmark.circle.fill" : "waveform")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(context.state.status == .unlocked ? sage : amber)

                VStack(alignment: .leading, spacing: 2) {
                    Text(context.state.status == .locked ? "Speak to Unlock" : "SayPass Earned")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ink)
                    Text(context.state.status == .locked
                         ? "\(context.state.targetSeconds)s \(context.state.languageName) · \(context.state.promptTitle)"
                         : "Apps unlocked · \(context.state.currentStreak)d streak")
                        .font(.caption)
                        .foregroundStyle(secondary)
                        .lineLimit(1)
                }

                Spacer()

                Text(context.state.languageCode)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(amber)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .activityBackgroundTint(Color(red: 0.039, green: 0.039, blue: 0.047))
            .widgetURL(AppConstants.DeepLink.speakStudioURL)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: context.state.status == .unlocked ? "checkmark.circle.fill" : "waveform")
                        .font(.title3)
                        .foregroundStyle(context.state.status == .unlocked ? sage : amber)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(context.state.currentStreak)d")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(ink)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(context.state.promptTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ink)
                        Text(context.state.status == .locked
                             ? "Tap to speak \(context.state.targetSeconds)s of \(context.state.languageName)"
                             : "Apps unlocked for today")
                            .font(.caption)
                            .foregroundStyle(secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                Image(systemName: context.state.status == .unlocked ? "checkmark.circle.fill" : "waveform")
                    .foregroundStyle(context.state.status == .unlocked ? sage : amber)
            } compactTrailing: {
                Text(context.state.languageCode)
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(ink)
            } minimal: {
                Image(systemName: "waveform")
                    .foregroundStyle(amber)
            }
            .widgetURL(AppConstants.DeepLink.speakStudioURL)
        }
    }
}
