import SwiftUI

/// The collection at a glance: four counts in one card, with how much of it has been read.
struct CollectionStatsView: View {
    let summary: CollectionSummary
    let goal: GoalProgress
    let progressText: String

    var body: some View {
        let stats = [
            (summary.totalBooks, "Owned"),
            (summary.currentlyReading, "Reading"),
            (summary.wantToRead, "To Read"),
            (goal.booksFinished, "Read in \(goal.year.formatted(.number.grouping(.never)))"),
        ]

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 0) {
                ForEach(Array(stats.enumerated()), id: \.offset) { index, stat in
                    if index > 0 {
                        Divider().frame(height: 34)
                    }
                    VStack(spacing: 2) {
                        Text("\(stat.0)")
                            .font(.system(.title2, design: .serif, weight: .semibold).monospacedDigit())
                            .foregroundStyle(Theme.ink)
                            .contentTransition(.numericText())
                        Text(stat.1)
                            .font(.caption)
                            .foregroundStyle(Theme.inkFaint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                ProgressBar(value: summary.finishedFraction, tint: ReadingStatus.finished.tone, height: 8)
                Text(progressText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Theme.inkFaint)
            }
        }
        .card()
        .animation(.default, value: summary.totalBooks)
    }
}
