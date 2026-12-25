import Accessibility
import AppState
import Charts
import HealthCore
import SwiftUI

private extension Day { var x: Double { Double(ordinal) } }

/// The main chart: guideline shading, readings, gaps and the usual level.
struct MetricChart: View {
    let plot: MetricPlot
    let format: ValueFormat
    let tint: Color
    var look = MetricStyle.ChartLook.line
    var guideline: Guideline?
    var notes: [Note] = []
    var height: CGFloat = 270
    var background = Theme.background
    /// Off for the small charts on cards.
    var isFull = true
    var name: String
    @Binding var selected: Day?
    @ScaledMetric(relativeTo: .footnote) private var labelSize: CGFloat = 12

    /// A published typical range is drawn dashed, so it is not mistaken for a target.
    private var isTypical: Bool { guideline?.band == nil && guideline?.typical != nil }
    private var low: Double { plot.axis.low }
    private var high: Double { plot.axis.high }
    private var from: Double { plot.days.lowerBound.x - 0.5 }
    private var to: Double { plot.days.upperBound.x + 0.5 }
    private var bandLow: Double { max(plot.band?.low ?? low, low) }
    private var bandHigh: Double { min(plot.band?.high ?? high, high) }
    /// Grows with the reader's text size until labels would run into each other. The value itself has no limit.
    private var axisSize: CGFloat { max(12, min(labelSize, height / 10, 20)) }
    private var showsDots: Bool { plot.points.count <= 31 }
    private var barWidth: CGFloat { plot.points.count <= 7 ? 22 : plot.points.count <= 14 ? 12 : plot.points.count <= 31 ? 6.5 : 2.5 }

    var body: some View {
        Chart {
            band
            gaps
            if look != .bars { earlier }
            readings
            if isFull, let usual = plot.usual { usualLine(usual) }
            noteMarks
            selection
        }
        .chartXScale(domain: from...to)
        .chartYScale(domain: low...high)
        .chartYAxis {
            AxisMarks(position: .trailing, values: plot.axis.marks) { mark in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(Theme.line)
                AxisValueLabel { if let value = mark.as(Double.self) { Text(format.axis(value)).font(.system(size: axisSize)).foregroundStyle(Theme.faint) } }
            }
        }
        .chartXAxis {
            AxisMarks(values: plot.labels.map(\.day.x)) { mark in
                AxisValueLabel(anchor: mark.index == 0 ? .topLeading : mark.index == mark.count - 1 ? .topTrailing : .top, collisionResolution: .greedy) {
                    if let x = mark.as(Double.self), let label = plot.labels.first(where: { $0.day.x == x }) {
                        Text(label.text).font(.system(size: axisSize)).foregroundStyle(Theme.faint)
                    }
                }
            }
        }
        .chartXSelection(value: isFull ? chosen : .constant(nil))
        .frame(height: height)
        .accessibilityElement(children: isFull ? .contain : .ignore)
        .accessibilityLabel(spoken)
        .accessibilityChartDescriptor(self)
    }

    private var spoken: String { plot.spoken(name: name, format: format, guideline: guideline.map { isTypical ? "is not available. Typical is \($0.shown)" : $0.shown }) }

    private var chosen: Binding<Double?> {
        Binding(get: { selected?.x }, set: { x in
            guard let x else { return }
            // Nearest point with a reading, so a finger between two days still lands on one.
            selected = plot.points.filter { $0.value != nil }.min { abs($0.day.x - x) < abs($1.day.x - x) }?.day
        })
    }

    @ChartContentBuilder private var band: some ChartContent {
        if plot.band != nil, bandLow < bandHigh {
            RectangleMark(xStart: .value("From", from), xEnd: .value("To", to), yStart: .value("Lowest", bandLow), yEnd: .value("Highest", bandHigh))
                .foregroundStyle((isTypical ? Theme.sub : tint).opacity(isTypical ? 0.10 : 0.15)).cornerRadius(6)
            if isTypical {
                RuleMark(y: .value("Lowest", bandLow)).foregroundStyle(Theme.sub.opacity(0.7)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                RuleMark(y: .value("Highest", bandHigh)).foregroundStyle(Theme.sub.opacity(0.7)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
        }
    }

    @ChartContentBuilder private var gaps: some ChartContent {
        if isFull, showsDots {
            let widest = plot.gaps.max { $0.count < $1.count }
            ForEach(plot.gaps, id: \.lowerBound) { gap in
                RectangleMark(xStart: .value("From", gap.lowerBound.x - 0.4), xEnd: .value("To", gap.upperBound.x + 0.4), yStart: .value("Lowest", low), yEnd: .value("Highest", high))
                    .foregroundStyle(Theme.text.opacity(0.05))
                    .annotation(position: .overlay, alignment: .bottom) {
                        if gap == widest, gap.count > 1 { Text("No data").font(.system(size: 11)).foregroundStyle(Theme.sub).fixedSize().padding(.bottom, 4) }
                    }
            }
        }
    }

    @ChartContentBuilder private var earlier: some ChartContent {
        ForEach(Array(MetricPlot.runs(plot.before).enumerated()), id: \.offset) { run in
            ForEach(run.element) { point in
                LineMark(x: .value("Day", point.day.x), y: .value("Year before", point.value ?? 0), series: .value("Line", "before \(run.offset)"))
                    .foregroundStyle(Theme.faint).lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, dash: [1, 5]))
            }
        }
    }

    @ChartContentBuilder private var readings: some ChartContent {
        switch look {
        case .bars:
            ForEach(plot.points) { point in
                if let value = point.value {
                    BarMark(x: .value("Day", point.day.x), yStart: .value("Start", low), yEnd: .value(name, value), width: .fixed(barWidth)).foregroundStyle(tint).cornerRadius(3)
                    // Hollow when outside the guideline, so it does not rely on colour.
                    if isOutside(value), barWidth > 4 {
                        BarMark(x: .value("Day", point.day.x), yStart: .value("Start", low), yEnd: .value(name, max(low, value - 1.6 * (high - low) / Double(height - 24))), width: .fixed(barWidth - 3.2))
                            .foregroundStyle(background).cornerRadius(2)
                    }
                }
            }
        case .line:
            ForEach(Array(plot.runs.enumerated()), id: \.offset) { run in
                ForEach(run.element) { point in
                    LineMark(x: .value("Day", point.day.x), y: .value(name, point.value ?? 0), series: .value("Line", "\(run.offset)"))
                        .foregroundStyle(tint).lineStyle(StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                }
            }
            if showsDots { dots } else { loneDots }
        case .dots:
            dots
        }
    }
    @ChartContentBuilder private var dots: some ChartContent {
        ForEach(plot.points.filter { $0.value != nil }) { point in
            PointMark(x: .value("Day", point.day.x), y: .value(name, point.value ?? 0))
                .symbol { Circle().fill(background).overlay { Circle().strokeBorder(tint, lineWidth: 2) }.frame(width: 7, height: 7) }
        }
    }
    /// A single day between two gaps has no line, so it would disappear.
    @ChartContentBuilder private var loneDots: some ChartContent {
        ForEach(plot.runs.filter { $0.count == 1 }.map { $0[0] }) { point in
            PointMark(x: .value("Day", point.day.x), y: .value(name, point.value ?? 0)).foregroundStyle(tint).symbolSize(16)
        }
    }

    @ChartContentBuilder private func usualLine(_ usual: Double) -> some ChartContent {
        RuleMark(y: .value("Usual", usual)).foregroundStyle(Theme.text).lineStyle(StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [2, 5]))
            .annotation(position: (usual - low) > (high - low) * 0.75 ? .bottom : .top, alignment: .leading, spacing: 4) {
                Text("Your usual \(format.text(usual))").font(.system(size: labelSize, weight: .semibold)).foregroundStyle(Theme.background)
                    .padding(.horizontal, 9).padding(.vertical, 3).background(Theme.text, in: .capsule)
            }
    }

    @ChartContentBuilder private var noteMarks: some ChartContent {
        ForEach(notes) { note in
            PointMark(x: .value("Day", max(from, note.from.x)), y: .value("Lowest", low))
                .symbol { Image(systemName: "tag.fill").font(.system(size: 11)).foregroundStyle(Theme.sub).padding(.bottom, 14) }
        }
    }

    @ChartContentBuilder private var selection: some ChartContent {
        if let selected, isFull {
            RuleMark(x: .value("Day", selected.x)).foregroundStyle(Theme.text).lineStyle(StrokeStyle(lineWidth: 1.6))
        }
        if look != .bars, let point = plot.points.last(where: { selected == nil ? $0.value != nil : $0.day == selected }), let value = point.value {
            PointMark(x: .value("Day", point.day.x), y: .value(name, value))
                .symbol { Circle().fill(tint).frame(width: 10, height: 10).padding(4).background(tint.opacity(0.28), in: .circle) }
        }
    }

    private func isOutside(_ value: Double) -> Bool {
        guard !isTypical, let band = plot.band else { return false }
        return value < band.low ?? -.infinity || value > band.high ?? .infinity
    }
}

/// Lets VoiceOver play the chart as sound and read each point.
extension MetricChart: AXChartDescriptorRepresentable {
    func makeChartDescriptor() -> AXChartDescriptor {
        let days = AXNumericDataAxisDescriptor(title: "Day", range: from...to, gridlinePositions: []) { Day(ordinal: Int($0.rounded())).long }
        let values = AXNumericDataAxisDescriptor(title: name, range: low...high, gridlinePositions: plot.axis.marks) { [format] in format.text($0) }
        let points = plot.points.compactMap { p in p.value.map { AXDataPoint(x: p.day.x, y: $0) } }
        return AXChartDescriptor(title: name, summary: spoken, xAxis: days, yAxis: values, additionalAxes: [],
                                 series: [AXDataSeriesDescriptor(name: name, isContinuous: look == .line, dataPoints: points)])
    }
}

/// One day: readings by the hour, or a night's stages.
struct DayChart: View {
    enum Content { case readings([Reading]), stages([SleepSegment]) }
    let content: Content
    let metric: Metric
    let format: ValueFormat
    let tint: Color
    let day: DateInterval

    static let levels: [SleepStage] = [.awake, .rem, .core, .deep]
    static func name(_ stage: SleepStage) -> String {
        switch stage { case .awake: "Awake"; case .rem: "REM"; case .core: "Core"; case .deep: "Deep"; case .asleep: "Asleep"; case .inBed: "In bed" }
    }

    var body: some View {
        switch content {
        case .readings(let readings) where metric.rule == .total: hours(readings)
        case .readings(let readings): points(readings)
        case .stages(let segments): stages(segments)
        }
    }

    private func hours(_ readings: [Reading]) -> some View {
        let totals = Dictionary(grouping: readings) { Calendar.current.dateInterval(of: .hour, for: $0.start)?.start ?? $0.start }.mapValues { $0.reduce(0) { $0 + format.shown($1.value) } }
        return Chart(totals.sorted { $0.key < $1.key }, id: \.key) { hour in
            BarMark(x: .value("Hour", hour.key, unit: .hour), y: .value(metric.name, hour.value)).foregroundStyle(tint).cornerRadius(3)
        }
        .chartXScale(domain: day.start...day.end).frame(height: 240)
    }
    private func points(_ readings: [Reading]) -> some View {
        Chart(readings) { reading in
            PointMark(x: .value("Time", reading.start), y: .value(metric.name, format.shown(reading.value))).foregroundStyle(tint).symbolSize(28)
        }
        .chartXScale(domain: day.start...day.end).chartYScale(domain: .automatic(includesZero: false)).frame(height: 240)
    }
    private func stages(_ segments: [SleepSegment]) -> some View {
        Chart(Array(segments.enumerated()), id: \.offset) { item in
            let segment = item.element
            BarMark(xStart: .value("From", segment.start), xEnd: .value("To", segment.end), y: .value("Stage", Self.name(segment.stage)), height: .fixed(22))
                .foregroundStyle(segment.stage == .awake ? Theme.faint : tint.opacity(segment.stage == .deep ? 1 : segment.stage == .rem ? 0.45 : 0.7)).cornerRadius(4)
        }
        .chartYScale(domain: segments.contains { $0.stage == .asleep } ? ["Awake", "Asleep"] : Self.levels.map(Self.name))
        .frame(height: 220)
    }
}

/// The last two weeks in a few points, for a card.
struct Sparkline: View {
    let values: [Double?]
    let tint: Color
    var height: CGFloat = 34
    var body: some View {
        let known = values.enumerated().compactMap { i, v in v.map { (i, $0) } }
        let low = known.map(\.1).min() ?? 0, high = known.map(\.1).max() ?? 1
        Canvas { context, size in
            guard let last = known.last else { return }
            func place(_ point: (Int, Double)) -> CGPoint {
                CGPoint(x: 4 + (size.width - 10) * CGFloat(point.0) / CGFloat(max(values.count - 1, 1)),
                        y: high > low ? 5 + (size.height - 10) * CGFloat((high - point.1) / (high - low)) : size.height / 2)
            }
            var line = Path()
            line.addLines(known.map(place))
            context.stroke(line, with: .color(tint), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            let end = place(last)
            context.fill(Path(ellipseIn: CGRect(x: end.x - 3.2, y: end.y - 3.2, width: 6.4, height: 6.4)), with: .color(tint))
        }
        .frame(height: height).accessibilityHidden(true)
    }
}

struct Meter: View {
    /// From 0 to 1.
    let value: Double
    let tint: Color
    var height: CGFloat = 8
    var body: some View {
        GeometryReader { box in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.line)
                Capsule().fill(tint).frame(width: max(height, box.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: height).accessibilityHidden(true)
    }
}

struct Ring: View {
    let value: Double
    let tint: Color
    var size: CGFloat = 44
    var body: some View {
        ZStack {
            Circle().stroke(Theme.line, lineWidth: size * 0.11)
            Circle().trim(from: 0, to: min(max(value, 0), 1)).stroke(tint, style: StrokeStyle(lineWidth: size * 0.11, lineCap: .round)).rotationEffect(.degrees(-90))
        }
        .padding(size * 0.055).frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// Where a value sits against the guideline.
struct RangeBar: View {
    let value: Double
    let band: GuidelineBand
    let tint: Color

    private var limits: ClosedRange<Double> {
        let edges = [band.low, band.high].compactMap { $0 }, first = edges.first ?? value, last = edges.last ?? value
        let room = max(abs(last - first), abs(last) * 0.4, abs(value - first), abs(value - last), 1e-6) * 0.7
        return min(first, value) - room...max(last, value) + room
    }
    var body: some View {
        GeometryReader { box in
            let span = limits.upperBound - limits.lowerBound, wide = box.size.width - 14
            let place = { (v: Double) in 7 + wide * CGFloat((min(max(v, limits.lowerBound), limits.upperBound) - limits.lowerBound) / span) }
            let from = band.low.map(place) ?? 0, to = band.high.map(place) ?? box.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.line).frame(height: 4)
                Capsule().fill(tint.opacity(0.5)).frame(width: max(to - from, 4), height: 8).offset(x: from)
                Circle().fill(Theme.text).overlay { Circle().strokeBorder(Theme.card, lineWidth: 2.5) }.frame(width: 15, height: 15).offset(x: place(value) - 7.5)
            }
            .frame(height: box.size.height)
        }
        .frame(height: 16).accessibilityHidden(true)
    }
}

/// Two metrics, one above the other, each on its own scale.
struct TwoLines: View {
    let a: [Double?], b: [Double?]
    let tintA: Color, tintB: Color
    var body: some View {
        VStack(spacing: 6) {
            Sparkline(values: a, tint: tintA, height: 40)
            Rectangle().fill(Theme.line).frame(height: 1)
            Sparkline(values: b, tint: tintB, height: 40)
        }
    }
}

/// A score over time.
struct ScoreChart: View {
    let points: [(day: Day, value: Double)]
    let tint: Color
    let domain: ClosedRange<Double>
    let marks: [Double]
    var text: (Double) -> String = { "\(Int($0))" }
    let spoken: String
    var body: some View {
        Chart {
            ForEach(points, id: \.day) { point in
                LineMark(x: .value("Day", point.day.x), y: .value("Score", point.value)).foregroundStyle(tint).lineStyle(StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
            }
            if let last = points.last {
                PointMark(x: .value("Day", last.day.x), y: .value("Score", last.value)).foregroundStyle(tint).symbolSize(60)
            }
        }
        .chartYScale(domain: domain)
        .chartXScale(domain: (points.first?.day.x ?? 0)...max(points.last?.day.x ?? 1, (points.first?.day.x ?? 0) + 1))
        .chartYAxis {
            AxisMarks(position: .trailing, values: marks) { mark in
                AxisGridLine().foregroundStyle(Theme.line)
                AxisValueLabel { if let value = mark.as(Double.self) { Text(text(value)).font(.caption).foregroundStyle(Theme.faint) } }
            }
        }
        .chartXAxis {
            AxisMarks(values: [points.first?.day.x, points.last?.day.x].compactMap { $0 }) { mark in
                AxisValueLabel(anchor: mark.index == 0 ? .topLeading : .topTrailing) {
                    if let x = mark.as(Double.self) { Text(Day(ordinal: Int(x)).short).font(.caption).foregroundStyle(Theme.faint) }
                }
            }
        }
        .frame(height: 140).accessibilityElement(children: .ignore).accessibilityLabel(spoken)
    }
}
