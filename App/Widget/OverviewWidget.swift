import HealthCore
import SwiftUI
import WidgetKit

@main
struct CairnWidgets: WidgetBundle { var body: some Widget { OverviewWidget() } }

struct OverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetLink.kind, provider: Provider()) { OverviewView(entry: $0) }
            .configurationDisplayName("Overview")
            .description("The first cards of your first tab, as they were when you last opened the app.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct Overview: TimelineEntry { let date: Date; let snapshot: WidgetSnapshot? }

struct Provider: TimelineProvider {
    private static let example = WidgetSnapshot(day: Day(.now, in: .current), isSample: true, items: [
        WidgetSnapshot.Item(id: "a", name: "Sleep", value: "7 h 30 min", when: "Last night", symbol: "moon", tint: .violet, recent: [7, 7.4, 6.9, 7.2, 7.8, 7.1, 7.5]),
        WidgetSnapshot.Item(id: "b", name: "Steps", value: "8,200", when: "Today so far", symbol: "figure.walk", tint: .lime, recent: [6, 8, 7, 9, 10, 7, 8]),
        WidgetSnapshot.Item(id: "c", name: "Resting pulse", value: "62 bpm", when: "Today", symbol: "heart", tint: .coral, recent: [62, 63, 61, 62, 64, 62, 62]),
    ])
    func placeholder(in context: Context) -> Overview { Overview(date: .now, snapshot: Self.example) }
    func getSnapshot(in context: Context, completion: @escaping (Overview) -> Void) {
        completion(Overview(date: .now, snapshot: context.isPreview ? Self.example : WidgetLink.read()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Overview>) -> Void) {
        // The second entry changes "Today" to a date at midnight, even if the app is not opened.
        let snapshot = WidgetLink.read(), midnight = Day(.now, in: .current).next.start(in: .current)
        completion(Timeline(entries: [Overview(date: .now, snapshot: snapshot), Overview(date: midnight, snapshot: snapshot)], policy: .atEnd))
    }
}

struct OverviewView: View {
    let entry: Overview
    @Environment(\.widgetFamily) private var family
    private var today: Day { Day(entry.date, in: .current) }

    var body: some View {
        content.containerBackground(for: .widget) { family == .systemSmall || family == .systemMedium ? Theme.card : Color.clear }
    }

    @ViewBuilder private var content: some View {
        if let snapshot = entry.snapshot, let first = snapshot.items.first {
            switch family {
            case .accessoryInline: Label("\(first.name) \(first.value)", systemImage: first.symbol).privacySensitive()
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Label(first.name, systemImage: first.symbol).font(.caption.weight(.semibold))
                    Text(first.value).font(.title3.weight(.semibold)).minimumScaleFactor(0.7).lineLimit(1).privacySensitive()
                    Text(note(snapshot, first)).font(.caption2)
                }
                .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
            case .systemMedium:
                Grid(horizontalSpacing: 16, verticalSpacing: 12) {
                    let four = Array(snapshot.items.prefix(4))
                    ForEach(Array(stride(from: 0, to: four.count, by: 2)), id: \.self) { i in
                        GridRow { tile(snapshot, four[i], line: false); if i + 1 < four.count { tile(snapshot, four[i + 1], line: false) } else { Color.clear } }
                    }
                }
            default: tile(snapshot, first, line: true)
            }
        } else {
            Label("Open Cairn", systemImage: "arrow.up.forward.app").type(15, .semibold, Theme.sub).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func note(_ snapshot: WidgetSnapshot, _ item: WidgetSnapshot.Item) -> String { (snapshot.isSample ? "Sample, " : "") + snapshot.when(item, on: today) }

    private func tile(_ snapshot: WidgetSnapshot, _ item: WidgetSnapshot.Item, line: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Label { Text(item.name).type(13, .semibold, Theme.sub).lineLimit(1) } icon: { Image(systemName: item.symbol).type(13, .medium, item.tint.colour) }
            if line { Spacer(minLength: 0); RecentLine(values: item.recent).stroke(item.tint.colour, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)).frame(maxHeight: 34).privacySensitive().accessibilityHidden(true) }
            Text(item.value).type(line ? 24 : 21, .semibold).minimumScaleFactor(0.6).lineLimit(1).privacySensitive()
            Text(note(snapshot, item)).type(12, .regular, Theme.sub).lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}

/// Two weeks as a plain line, broken where a day is missing.
private struct RecentLine: Shape {
    let values: [Double?]
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let known = values.compactMap { $0 }
        guard values.count > 1, let low = known.min(), let high = known.max() else { return path }
        var isDrawing = false
        for (i, value) in values.enumerated() {
            guard let value else { isDrawing = false; continue }
            let share = high > low ? (value - low) / (high - low) : 0.5
            let point = CGPoint(x: rect.minX + rect.width * CGFloat(i) / CGFloat(values.count - 1), y: rect.maxY - rect.height * CGFloat(share))
            if isDrawing { path.addLine(to: point) } else { path.move(to: point) }
            isDrawing = true
        }
        return path
    }
}
