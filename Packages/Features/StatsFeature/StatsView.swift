import Charts
import Core
import Data
import DesignSystem
import Navigation
import SwiftUI

public struct StatsView: View {
    @State private var viewModel: StatsViewModel

    public init(library: any LibraryRepository) {
        _viewModel = State(initialValue: StatsViewModel(library: library))
    }

    public var body: some View {
        content
            .navigationTitle("Stats")
            .task { await viewModel.load() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .failed(let error):
            ContentUnavailableView {
                Label("Couldn't load your stats", systemImage: "exclamationmark.triangle")
            } description: {
                Text(error.userMessage)
            } actions: {
                Button("Try Again") {
                    Task { await viewModel.load() }
                }
            }

        case .loaded(let stats) where stats.totalItems == 0:
            ContentUnavailableView(
                "No stats yet",
                systemImage: "chart.bar",
                description: Text("Add books, films and shows to your library, and your habits show up here.")
            )

        case .loaded(let stats):
            StatsContent(stats: stats)
        }
    }
}

/// The loaded layout: summary numbers, then one chart per question.
private struct StatsContent: View {
    let stats: LibraryStats

    var body: some View {
        List {
            Section {
                SummaryRow(value: Text(stats.finishedThisYear, format: .number), label: "Finished this year")
                SummaryRow(value: Text(stats.inProgress, format: .number), label: "In progress")
                if let average = stats.averageRating {
                    SummaryRow(value: Text(average, format: .number.precision(.fractionLength(1))), label: "Average rating")
                }
                SummaryRow(value: Text("^[\(stats.currentStreak) month](inflect: true)"), label: "Current streak")
                SummaryRow(value: Text("^[\(stats.longestStreak) month](inflect: true)"), label: "Longest streak")
            } footer: {
                SectionFooter {
                    Text("A streak is months in a row with something finished.")
                }
            }

            Section(heading: "Finished per month") {
                if stats.hasFinished {
                    FinishedPerMonthChart(months: stats.finishedPerMonth)
                } else {
                    Text("Nothing finished yet. Move something to Finished to start the chart.")
                        .foregroundStyle(.secondaryText)
                }
            }

            if stats.hasRatings {
                Section(heading: "Ratings") {
                    RatingsChart(ratings: stats.ratings)
                }
            }

            Section(heading: "Library by kind") {
                KindsChart(kinds: stats.kinds)
            }
        }
    }
}

/// "12  Finished this year": a big number with its label, read as one phrase.
private struct SummaryRow: View {
    let value: Text
    let label: LocalizedStringKey

    var body: some View {
        LabeledContent {
            value.font(.title3.bold().monospacedDigit())
        } label: {
            Text(label)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct FinishedPerMonthChart: View {
    let months: [LibraryStats.MonthCount]

    var body: some View {
        Chart(months) { month in
            BarMark(
                x: .value("Month", month.month, unit: .month),
                y: .value("Finished", month.count)
            )
            // VoiceOver reads each bar, and Charts builds an audio graph from these.
            .accessibilityLabel(Text(month.month, format: .dateTime.month(.wide).year()))
            .accessibilityValue(Text("^[\(month.count) finished](inflect: true)"))
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .month, count: 2)) {
                AxisValueLabel(format: .dateTime.month(.narrow), centered: true)
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 4, roundLowerBound: true)) { _ in
                AxisGridLine()
                AxisValueLabel()
            }
        }
        .frame(minHeight: 180)
        .padding(.vertical, 8)
    }
}

private struct RatingsChart: View {
    let ratings: [LibraryStats.RatingCount]

    var body: some View {
        Chart(ratings) { rating in
            BarMark(
                x: .value("Stars", rating.rating.stars.formatted()),
                y: .value("Items", rating.count)
            )
            .foregroundStyle(.orange)
            .accessibilityLabel(Text("\(rating.rating.stars.formatted()) stars"))
            .accessibilityValue(Text("^[\(rating.count) item](inflect: true)"))
        }
        .frame(minHeight: 160)
        .padding(.vertical, 8)
    }
}

private struct KindsChart: View {
    let kinds: [LibraryStats.KindCount]

    var body: some View {
        HStack(spacing: 16) {
            Chart(kinds) { kind in
                SectorMark(angle: .value("Items", kind.count), innerRadius: .ratio(0.6), angularInset: 2)
                    .foregroundStyle(Self.color(for: kind.kind))
                    .accessibilityLabel(Text(kind.kind.pluralName))
                    .accessibilityValue(Text(kind.count, format: .number))
            }
            .frame(minHeight: 160)

            // Our own legend: Charts draws its legend in the system secondary
            // gray, which the accessibility audit flags as too low contrast.
            // VoiceOver already reads each sector, so the legend is hidden from it.
            VStack(alignment: .leading, spacing: 8) {
                ForEach(kinds) { kind in
                    Label {
                        Text(kind.kind.pluralName)
                    } icon: {
                        Circle().fill(Self.color(for: kind.kind)).frame(width: 10, height: 10)
                    }
                }
            }
            .font(.subheadline)
            .fixedSize()
            .accessibilityHidden(true)
        }
        .padding(.vertical, 8)
    }

    /// Fixed per kind, so a kind keeps its color whichever kinds are present.
    static func color(for kind: MediaKind) -> Color {
        switch kind {
        case .book: .teal
        case .film: .orange
        case .show: .purple
        }
    }
}

#Preview {
    NavigationStack {
        StatsView(library: InMemoryLibraryRepository.preview())
    }
}

#Preview("Empty") {
    NavigationStack {
        StatsView(library: InMemoryLibraryRepository())
    }
}
