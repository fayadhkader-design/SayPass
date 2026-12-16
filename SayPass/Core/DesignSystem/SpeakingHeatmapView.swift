import SwiftUI

/// Latent-inspired 12-week speaking consistency heatmap.
/// Tap any day square to inspect its exact date, status, and speaking duration.
public struct SpeakingHeatmapView: View {
    public let days: [HeatmapDay]
    @State private var selectedDay: HeatmapDay?

    public init(days: [HeatmapDay]) {
        self.days = days
    }

    private var weekColumns: [[HeatmapDay]] {
        stride(from: 0, to: days.count, by: 7).map { start in
            Array(days[start..<min(start + 7, days.count)])
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("12-Week Consistency")
                    .font(.headline)
                    .foregroundStyle(SayPassTheme.textPrimary)

                Spacer()

                if let selectedDay {
                    Text(detailText(for: selectedDay))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(SayPassTheme.textSecondary)
                        .transition(.opacity)
                } else {
                    Text("\(unlockedDayCount) days spoken")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(SayPassTheme.textSecondary)
                }
            }

            // Month label strip aligned across the 12 week columns
            GeometryReader { geo in
                let colCount = max(1, weekColumns.count)
                let spacing: CGFloat = 5
                let cellSize = max(10, floor((geo.size.width - CGFloat(colCount - 1) * spacing) / CGFloat(colCount)))

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: spacing) {
                        ForEach(Array(weekColumns.enumerated()), id: \.offset) { index, column in
                            Text(monthLabel(for: index, column: column))
                                .font(.caption2)
                                .foregroundStyle(SayPassTheme.textTertiary)
                                .frame(width: cellSize, alignment: .leading)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }

                    HStack(alignment: .top, spacing: spacing) {
                        ForEach(Array(weekColumns.enumerated()), id: \.offset) { _, column in
                            VStack(spacing: spacing) {
                                ForEach(column) { day in
                                    let isSelected = selectedDay?.id == day.id
                                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                        .fill(SayPassTheme.heatmapFill(for: day.intensityLevel))
                                        .frame(width: cellSize, height: cellSize)
                                        .overlay {
                                            if isSelected {
                                                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                                    .stroke(SayPassTheme.textPrimary, lineWidth: 1.25)
                                            }
                                        }
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            SayPassHaptics.tap()
                                            withAnimation(.easeOut(duration: 0.16)) {
                                                selectedDay = (selectedDay?.id == day.id) ? nil : day
                                            }
                                        }
                                        .accessibilityLabel(accessibilityText(for: day))
                                }
                            }
                        }
                    }
                }
            }
            .frame(height: 186)

            // Quiet legend row
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    Text("Less")
                        .font(.caption2)
                        .foregroundStyle(SayPassTheme.textTertiary)
                    ForEach([0, 1, 2, 3, 4], id: \.self) { level in
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(SayPassTheme.heatmapFill(for: level))
                            .frame(width: 10, height: 10)
                    }
                    Text("More")
                        .font(.caption2)
                        .foregroundStyle(SayPassTheme.textTertiary)
                }

                Spacer()

                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(SayPassTheme.heatmapFill(for: -1))
                        .frame(width: 10, height: 10)
                    Text("Bypassed")
                        .font(.caption2)
                        .foregroundStyle(SayPassTheme.textTertiary)
                }
            }
        }
    }

    private var unlockedDayCount: Int {
        days.filter { $0.status == .unlocked }.count
    }

    private func monthLabel(for columnIndex: Int, column: [HeatmapDay]) -> String {
        guard let first = column.first else { return "" }
        let calendar = Calendar.current
        let month = calendar.component(.month, from: first.date)
        if columnIndex == 0 {
            return first.date.formatted(.dateTime.month(.abbreviated))
        }
        if let prevFirst = weekColumns[columnIndex - 1].first {
            let prevMonth = calendar.component(.month, from: prevFirst.date)
            if month != prevMonth {
                return first.date.formatted(.dateTime.month(.abbreviated))
            }
        }
        return ""
    }

    private func detailText(for day: HeatmapDay) -> String {
        let dateText = day.date.formatted(.dateTime.month(.abbreviated).day())
        switch day.status {
        case .unlocked:
            return "\(dateText) · \(day.durationSeconds)s spoken"
        case .bypassed:
            return "\(dateText) · Bypassed"
        case .locked:
            return "\(dateText) · No session"
        }
    }

    private func accessibilityText(for day: HeatmapDay) -> String {
        detailText(for: day)
    }
}
