import SwiftUI
import WidgetKit

struct SayPassWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: SayPassWidgetSnapshot
}

struct SayPassTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> SayPassWidgetEntry {
        SayPassWidgetEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (SayPassWidgetEntry) -> Void) {
        completion(SayPassWidgetEntry(date: .now, snapshot: SayPassSnapshotStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SayPassWidgetEntry>) -> Void) {
        let entry = SayPassWidgetEntry(date: .now, snapshot: SayPassSnapshotStore.load())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: .now) ?? .now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct SayPassStatusWidget: Widget {
    let kind = "SayPassStatusWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SayPassTimelineProvider()) { entry in
            SayPassWidgetView(entry: entry)
        }
        .configurationDisplayName("SayPass")
        .description("Track your morning speak-to-unlock status, streak, and 4-week consistency.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
    }
}

struct SayPassWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SayPassWidgetEntry

    private let canvas = Color(red: 0.039, green: 0.039, blue: 0.047)
    private let surface = Color(red: 0.118, green: 0.118, blue: 0.133)
    private let amber = Color(red: 0.878, green: 0.643, blue: 0.345)
    private let sage = Color(red: 0.341, green: 0.655, blue: 0.498)
    private let slate = Color(red: 0.518, green: 0.635, blue: 0.761)
    private let terracotta = Color(red: 0.875, green: 0.416, blue: 0.384)
    private let ink = Color(red: 0.961, green: 0.949, blue: 0.925)
    private let secondary = Color(red: 0.643, green: 0.627, blue: 0.600)

    private var statusColor: Color {
        switch entry.snapshot.status {
        case .unlocked: sage
        case .locked: slate
        case .bypassed: terracotta
        }
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallHomeView
            case .systemMedium:
                mediumHomeView
            case .accessoryCircular:
                circularLockView
            case .accessoryRectangular:
                rectangularLockView
            case .accessoryInline:
                inlineLockView
            default:
                smallHomeView
            }
        }
        .widgetURL(AppConstants.DeepLink.speakStudioURL)
    }

    private var smallHomeView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: entry.snapshot.status == .unlocked ? "checkmark.circle.fill" : "waveform")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(entry.snapshot.status == .unlocked ? sage : amber)
                Spacer()
                Text(entry.snapshot.language.shortCode)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(secondary)
            }

            Spacer(minLength: 0)

            Text("\(entry.snapshot.currentStreak)")
                .font(.system(.largeTitle, design: .default, weight: .semibold).monospacedDigit())
                .foregroundStyle(ink)

            Text(entry.snapshot.status == .locked
                 ? "Speak \(entry.snapshot.tier.targetSpeakingSeconds)s to unlock"
                 : (entry.snapshot.status == .unlocked ? "Unlocked · Day streak" : "Bypassed today"))
                .font(.caption)
                .foregroundStyle(entry.snapshot.status == .locked ? amber : secondary)
                .lineLimit(2)
        }
        .padding(14)
        .containerBackground(canvas, for: .widget)
    }

    private var mediumHomeView: some View {
        let intensities = Array(entry.snapshot.recentIntensities.suffix(28))
        let weeks = stride(from: 0, to: intensities.count, by: 7).map { idx in
            Array(intensities[idx..<min(idx + 7, intensities.count)])
        }

        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: entry.snapshot.status == .unlocked ? "checkmark.circle.fill" : "lock.shield")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(statusColor)
                    Text(entry.snapshot.status == .locked ? "Morning Lock" : entry.snapshot.status.label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(statusColor)
                }

                Text(entry.snapshot.promptTitle)
                    .font(.system(.headline, design: .serif, weight: .semibold))
                    .foregroundStyle(ink)
                    .lineLimit(2)

                Spacer(minLength: 0)

                HStack(spacing: 12) {
                    Text("\(entry.snapshot.currentStreak)d streak")
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(ink)

                    if entry.snapshot.circleMemberCount > 0 {
                        Text("Circle \(entry.snapshot.circleUnlockedCount)/\(entry.snapshot.circleMemberCount)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(secondary)
                    }
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 4) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { _, col in
                    VStack(spacing: 4) {
                        ForEach(Array(col.enumerated()), id: \.offset) { _, intensity in
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .fill(heatFill(for: intensity))
                                .frame(width: 11, height: 11)
                        }
                    }
                }
            }
        }
        .padding(16)
        .containerBackground(canvas, for: .widget)
    }

    private var circularLockView: some View {
        VStack(spacing: 2) {
            Image(systemName: entry.snapshot.status == .unlocked ? "checkmark" : "waveform")
                .font(.caption.weight(.bold))
            Text("\(entry.snapshot.currentStreak)")
                .font(.headline.monospacedDigit())
        }
        .containerBackground(.clear, for: .widget)
    }

    private var rectangularLockView: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: entry.snapshot.status == .unlocked ? "checkmark.circle.fill" : "waveform")
                    .font(.caption2)
                Text("SayPass · \(entry.snapshot.language.shortCode)")
                    .font(.caption.weight(.semibold))
            }
            Text(entry.snapshot.status == .locked
                 ? "Speak \(entry.snapshot.tier.targetSpeakingSeconds)s to unlock"
                 : "Unlocked · \(entry.snapshot.currentStreak)d streak")
                .font(.caption)
                .lineLimit(1)
        }
        .containerBackground(.clear, for: .widget)
    }

    private var inlineLockView: some View {
        Text(entry.snapshot.status == .locked
             ? "SayPass: Speak \(entry.snapshot.language.shortCode) to unlock"
             : "SayPass: \(entry.snapshot.currentStreak)d streak")
    }

    private func heatFill(for intensity: Int) -> Color {
        switch intensity {
        case -1: terracotta.opacity(0.75)
        case 1: sage.opacity(0.32)
        case 2: sage.opacity(0.55)
        case 3: sage.opacity(0.78)
        case 4...: sage
        default: surface
        }
    }
}
