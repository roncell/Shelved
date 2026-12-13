import SwiftUI
import WidgetKit
import WidgetSupport

/// "Reading & Watching": what's on the In Progress shelf.
struct CurrentItemsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CurrentItems", provider: CurrentItemsProvider()) { entry in
            CurrentItemsView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Reading & Watching")
        .description("What you're in the middle of, and how far along you are.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

struct CurrentItemsView: View {
    let entry: CurrentItemsEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if entry.items.isEmpty {
            EmptyCurrentItemsView()
                .widgetURL(URL(string: "shelved://library"))
        } else {
            switch family {
            case .systemMedium:
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(entry.items.prefix(3)) { item in
                        // Medium widgets can have one tap target per row.
                        Link(destination: item.url ?? fallbackURL) {
                            ItemRow(item: item)
                        }
                    }
                    Spacer(minLength: 0)
                }
            case .accessoryRectangular:
                if let item = entry.items.first {
                    AccessoryItemView(item: item)
                        .widgetURL(item.url)
                }
            default:
                if let item = entry.items.first {
                    SmallItemView(item: item, more: entry.items.count - 1)
                        .widgetURL(item.url)
                }
            }
        }
    }

    private var fallbackURL: URL {
        URL(string: "shelved://home") ?? URL(filePath: "/")
    }
}

private struct ItemRow: View {
    let item: WidgetItem

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: item.symbol)
                .foregroundStyle(.tint)
                .frame(width: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                if let progress = item.progress {
                    Text(progress)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            if let fraction = item.fraction {
                Gauge(value: fraction) { EmptyView() }
                    .gaugeStyle(.accessoryCircularCapacity)
                    .scaleEffect(0.6)
                    .frame(width: 30, height: 30)
                    .accessibilityHidden(true)   // the progress text says it
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SmallItemView: View {
    let item: WidgetItem
    let more: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: item.symbol)
                .font(.title3)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Text(item.title)
                .font(.headline)
                .lineLimit(2)
            if !item.creators.isEmpty {
                Text(item.creators)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if let fraction = item.fraction {
                ProgressView(value: fraction)
                    .accessibilityHidden(true)
            }
            if let progress = item.progress {
                Text(progress)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if more > 0 {
                Text("+\(more) more")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct AccessoryItemView: View {
    let item: WidgetItem

    var body: some View {
        VStack(alignment: .leading) {
            Label(item.title, systemImage: item.symbol)
                .font(.headline)
                .widgetAccentable()
            Text(item.progress ?? item.creators)
                .font(.caption)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct EmptyCurrentItemsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "books.vertical")
                .font(.title3)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Text("Nothing in progress")
                .font(.headline)
            Text("Move something to In Progress in Shelved.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("Small", as: .systemSmall) {
    CurrentItemsWidget()
} timeline: {
    CurrentItemsEntry.sample
    CurrentItemsEntry(date: .now, items: [])
}

#Preview("Medium", as: .systemMedium) {
    CurrentItemsWidget()
} timeline: {
    CurrentItemsEntry.sample
}

#Preview("Lock Screen", as: .accessoryRectangular) {
    CurrentItemsWidget()
} timeline: {
    CurrentItemsEntry.sample
}
