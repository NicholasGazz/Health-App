import AppState
import HealthCore
import SwiftUI

/// One metric: its value, chart, trends and what it means.
struct DetailScreen: View {
    let start: MetricID
    let tab: UUID?
    @Environment(AppModel.self) private var model
    @State private var current: MetricID?
    @State private var timeframe: Timeframe?
    @State private var end: Day?
    /// The first day, when the owner chose both dates.
    @State private var from: Day?
    @State private var selected: Day?
    @State private var sheet: DetailSheet?

    private enum DetailSheet: Identifiable {
        case source, date, add, note(Note?)
        var id: String { switch self { case .source: "source"; case .date: "date"; case .add: "add"; case .note(let n): "note \(n?.id.uuidString ?? "")" } }
    }

    private var id: MetricID { current ?? start }
    private var period: Timeframe { timeframe ?? model.document.style(id).timeframe ?? .month }
    private var last: Day { end ?? model.today }
    private var length: Int { from.map { last.ordinal - $0.ordinal + 1 } ?? period.days ?? 365 }

    var body: some View {
        if let metric = model.metric(id) {
            Screen {
                if let latest = model.latest(id) {
                    top(metric, latest)
                    chips
                    chart(metric)
                    changed(metric)
                    trends(metric)
                    MeaningSection(metric: metric)
                } else {
                    chips
                    NoData(metric: metric) { sheet = .add }
                    MeaningSection(metric: metric)
                }
                related(metric)
                ListCard("Readings") {
                    LinkRow("Show all readings", "Where each came from, and any corrections", symbol: "list.bullet", tint: Tint.teal.colour, to: .readings(id))
                    if canAdd(metric) { ButtonRow("Add a reading", symbol: "plus") { sheet = .add } }
                }
            }
            .navigationTitle(model.document.name(metric)).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        NavigationLink(value: Route.customise(id)) { Label("Customise this metric", systemImage: "slider.horizontal.3") }
                        if canAdd(metric) { Button("Add a reading", systemImage: "plus") { sheet = .add } }
                        Button("Add a note", systemImage: "tag") { sheet = .note(nil) }
                    } label: { Label("Options", systemImage: "ellipsis") }
                }
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .source: GuidelineSheet(metric: metric)
                case .date: DatesSheet(from: from ?? model.plot(id, period, end: last)?.days.lowerBound ?? last, to: last, isRange: from != nil, today: model.today, choose: choose)
                case .add: if metric.apple == .sleep { AddSleepSheet() } else { AddReadingSheet(metric: metric) }
                case .note(let note): NoteSheet(note: note, day: selected ?? last, metric: id)
                }
            }
        }
    }

    private func choose(_ first: Day?, _ final: Day) {
        from = first; selected = nil
        if first != nil, period == .day { timeframe = .month }
        if period == .day { selected = final } else { end = final == model.today ? nil : final }
    }

    private func canAdd(_ metric: Metric) -> Bool {
        if metric.apple == .sleep { return model.canAddSleep }
        if let custom = model.document.custom.first(where: { $0.id == metric.id }) { return custom.canBeTyped }
        return metric.canBeTyped
    }

    // MARK: Top

    @ViewBuilder private func top(_ metric: Metric, _ latest: Latest) -> some View {
        let shown = selected.flatMap { day in model.summaries(id).last { $0.day == day } }.map { model.shown(metric, $0) } ?? latest
        let guide = model.guideline(id)
        VStack(alignment: .leading, spacing: 10) {
            SampleLabel()
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom) { value(shown); Spacer(minLength: 8); status(shown, guide, .trailing) }
                VStack(alignment: .leading, spacing: 8) { value(shown); status(shown, guide, .leading) }
            }
            if metric == .allDayHRV {
                Paragraph("Average of Apple Health HRV readings across the calendar day, including sleep. Measured as SDNN in milliseconds.", 14, Theme.sub)
            } else if metric == .overnightHRV {
                Paragraph("Average HRV during your recorded sleep window, shown on the day you woke up.", 14, Theme.sub)
            }
            goal(metric, shown)
            if let range = model.document.custom.first(where: { $0.id == id })?.printedRange {
                Label("Range printed by your lab: \(range)", systemImage: "doc.text").type(14, .semibold, Theme.sub)
            }
            if let guide {
                Button { sheet = .source } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "book").accessibilityHidden(true)
                        Text(sourceText(guide)).multilineTextAlignment(.leading)
                        Image(systemName: "chevron.right").accessibilityHidden(true)
                    }
                    .type(13, .regular, Theme.sub).frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityIdentifier("guidelines").accessibilityHint("Opens every guideline for this metric, and where each comes from")
            }
        }
    }
    private func sourceText(_ guide: Guideline) -> String {
        let more = model.guidelines(id).count - 1, rest = more > 0 ? ", and \(more) more" : ""
        return switch guide.kind {
        case .none: "No published range. See why" + (more > 0 ? ", and what is known" : "")
        case .guideline: "\(guide.sourceName), \(guide.date)" + rest
        default: "\(guide.kind.name). \(guide.sourceName), \(guide.date)" + rest
        }
    }
    private func value(_ latest: Latest) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            BigValue(parts: latest.parts, size: 50)
            Text(selected == nil ? latest.when + (latest.when.contains(latest.day.short) ? "" : ", \(latest.day.long)") : "\(latest.day.withWeekday), selected").type(15, .regular, Theme.sub)
        }
        .accessibilityElement(children: .combine)
    }
    private func status(_ latest: Latest, _ guide: Guideline?, _ side: HorizontalAlignment) -> some View {
        VStack(alignment: side, spacing: 4) {
            if let found = latest.assessment { StatusLabel(status: found.status, text: found.label, size: 15) }
            if let guide, guide.kind == .guideline || guide.kind == .typical { Text(guide.band == nil ? guide.shown : "Guideline \(guide.shown)").type(15, .semibold) }
        }
        .multilineTextAlignment(side == .trailing ? .trailing : .leading).accessibilityElement(children: .combine)
    }
    @ViewBuilder private func goal(_ metric: Metric, _ latest: Latest) -> some View {
        if let goal = model.document.style(id).goal {
            Label("Your goal: \(goal.direction.rawValue.lowercased()) \(model.format(metric).text(goal.value)), \(goal.isMet(latest.value) ? "met" : latest.soFar ? "not yet" : "not met")", systemImage: goal.isMet(latest.value) ? "flag.fill" : "flag").type(14, .semibold, Theme.sub)
        }
    }

    private var chipIDs: [MetricID] {
        var ids = tab.flatMap(model.document.tab)?.metrics ?? []
        if id == Metric.allDayHRV.id || id == Metric.overnightHRV.id {
            let pair = [Metric.allDayHRV.id, Metric.overnightHRV.id]
            if !ids.contains(where: pair.contains) { return pair }
            if let missing = pair.first(where: { !ids.contains($0) }), let index = ids.firstIndex(where: pair.contains) {
                ids.insert(missing, at: missing == Metric.allDayHRV.id ? index : index + 1)
            }
        }
        return ids
    }

    @ViewBuilder private var chips: some View {
        let ids = chipIDs
        if ids.count > 1, ids.contains(id) {
            Chips(options: ids.map { ($0, model.shortName($0)) }, selected: id) { current = $0; selected = nil }
        }
    }

    // MARK: Chart

    @ViewBuilder private func chart(_ metric: Metric) -> some View {
        let tint = model.tint(id), notes = model.document.notes
        VStack(alignment: .leading, spacing: 14) {
            if period == .day {
                DayView(metric: metric, day: selected ?? last, tint: tint)
            } else if let plot = model.plot(id, period, end: last, from: from) {
                key(metric, plot, tint)
                MetricChart(plot: plot, format: model.format(metric), tint: tint, look: model.look(metric), guideline: model.guideline(id),
                            notes: notes.filter { $0.shows(on: id, in: plot.days) }, name: model.name(id), selected: $selected)
                    .sensoryFeedback(.selection, trigger: selected)
            }
            Segments("Timeframe", Timeframe.allCases, selection: Binding(get: { period }, set: { timeframe = $0; from = nil; if $0 != .day { selected = nil } }), spoken: \.name, isOff: from != nil)
            steps(metric)
            let shown = model.plot(id, period, end: last, from: from).map(\.days).map { days in notes.filter { $0.shows(on: id, in: days) } } ?? []
            if !shown.isEmpty {
                ListCard("Notes on this chart") {
                    ForEach(shown) { note in
                        ButtonRow(note.text.isEmpty ? note.tags.joined(separator: ", ") : note.text, noteDetail(note), symbol: "tag", tint: Theme.sub, opens: true) { sheet = .note(note) }
                    }
                }
            }
        }
    }
    private func noteDetail(_ note: Note) -> String {
        note.from.withWeekday + (note.to == note.from ? "" : " to \(note.to.withWeekday)") + (note.text.isEmpty || note.tags.isEmpty ? "" : ", \(note.tags.joined(separator: ", "))")
    }

    @ViewBuilder private func key(_ metric: Metric, _ plot: MetricPlot, _ tint: Color) -> some View {
        let guide = model.guideline(id)
        Flow(spacing: 14) {
            if plot.band != nil, let guide {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3).fill(guide.band == nil ? Theme.raised : tint.opacity(0.2))
                        .overlay { if guide.band == nil { RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.sub, style: StrokeStyle(lineWidth: 1, dash: [3, 2])) } }.frame(width: 22, height: 13)
                    Text(guide.band == nil ? "Typical, not a target" : "Guideline")
                }
            }
            if plot.daysEach > 1 { line(tint, dash: [], plot.daysEach == 7 ? "Weekly average" : "30-day average") }
            if !plot.before.isEmpty { line(Theme.faint, dash: [1, 5], "Year before") }
        }
        .type(13, .semibold, Theme.sub).accessibilityHidden(true)
    }
    private func line(_ colour: Color, dash: [CGFloat], _ text: String) -> some View {
        HStack(spacing: 6) {
            Path { $0.move(to: CGPoint(x: 1, y: 4)); $0.addLine(to: CGPoint(x: 25, y: 4)) }.stroke(colour, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, dash: dash)).frame(width: 26, height: 8)
            Text(text)
        }
    }

    private func steps(_ metric: Metric) -> some View {
        let first = model.series(id)?.first ?? model.today, day = period == .day ? selected ?? last : last
        func move(_ by: Int) {
            if let from {
                // Steps by its own length, stopping at today.
                let days = min(by * length, model.today.ordinal - last.ordinal)
                self.from = from + days; end = last + days == model.today ? nil : last + days; selected = nil
                return
            }
            let next = period.moved(day, by: by, today: model.today, first: first)
            if period == .day { selected = next } else { end = next == model.today ? nil : next; selected = nil }
        }
        return HStack {
            RoundButton(symbol: "chevron.left", label: "Earlier", isOn: from.map { $0 > first } ?? period.canMove(day, by: -1, today: model.today, first: first)) { move(-1) }
            Spacer()
            Button { sheet = .date } label: {
                Label(period == .day ? day.withWeekday : model.plot(id, period, end: last, from: from)?.title ?? "", systemImage: "calendar").type(15, .semibold).frame(minWidth: 88, minHeight: 44).contentShape(.rect)
            }
            .buttonStyle(.plain).accessibilityHint("Choose a date, or your own start and end")
            Spacer()
            RoundButton(symbol: "chevron.right", label: "Later", isOn: from == nil ? period.canMove(day, by: 1, today: model.today, first: first) : last < model.today) { move(1) }
        }
    }

    // MARK: Trends

    private var isTooSoon: Bool { model.trendRows(id).allSatisfy { $0.direction == .tooFew } }

    @ViewBuilder private func changed(_ metric: Metric) -> some View {
        if isTooSoon {
            VStack(alignment: .leading, spacing: 6) {
                Heading("What changed")
                Paragraph("Too soon to say. Trends compare two equal periods, so they need a little more history.").card()
            }
        } else {
            let view = TrendEngine.view(fitting: max(length, 7))
            VStack(alignment: .leading, spacing: 4) { MetricChanges(id: id, view: view, title: model.name(id), end: period == .day ? selected ?? last : last) }
        }
    }

    @ViewBuilder private func trends(_ metric: Metric) -> some View {
        let rows = model.trendRows(id)
        VStack(alignment: .leading, spacing: 6) {
            if isTooSoon {
                Heading("What is still needed")
                ListCard {
                    ForEach(rows.prefix(4)) { row in
                        VStack(spacing: 8) {
                            HStack { Text("\(row.period) day trend").type(16, .medium); Spacer(); Text("\(row.recorded) of \(row.needed) \(metric.isNightly ? "nights" : "days")").type(14, .semibold, Theme.sub) }
                            Meter(value: Double(row.recorded) / Double(max(row.needed, 1)), tint: model.tint(id), height: 6)
                        }
                        .padding(.vertical, 12).accessibilityElement(children: .combine)
                    }
                }
            } else {
                Heading("Trend table")
                Text("Each period against the same length of time before it.").type(14, .regular, Theme.sub)
                TrendTable(rows: rows, tint: model.tint(id), unit: metric.isNightly ? "nights" : "days")
            }
        }
    }

    @ViewBuilder private func related(_ metric: Metric) -> some View {
        let ids = (tab.flatMap(model.document.tab)?.metrics ?? []) + Metric.all.filter { $0.category == metric.category }.map(\.id)
        let shown = ids.reduce(into: [MetricID]()) { if $1 != id, !$0.contains($1), model.latest($1) != nil { $0.append($1) } }.prefix(4)
        if !shown.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Heading("Related metrics")
                ListCard {
                    ForEach(Array(shown), id: \.self) { other in
                        LinkRow(model.name(other), symbol: model.metric(other)?.symbol, tint: model.tint(other), value: model.latest(other)?.parts.text, to: .metric(other, tab: tab))
                    }
                }
            }
        }
    }
}

struct MetricChanges: View {
    let id: MetricID, view: Int, title: String, end: Day
    @Environment(AppModel.self) private var model
    @State private var found: [ShownFinding]?
    var body: some View {
        Heading("What changed", link: nil)
            .overlay(alignment: .trailing) {
                NavigationLink((found?.count ?? 0) > 3 ? "All \(found!.count)" : "All", value: Route.changes([id], title: title)).type(15, .semibold, Tint.teal.colour).frame(minWidth: 44, minHeight: 44, alignment: .trailing).contentShape(.rect)
            }
        FindingList(found: found.map { Array($0.prefix(3)) }, quiet: "Nothing stands out. \(title) moved within its normal spread.", when: end < model.today ? "The \(view) days to \(end.long)" : "Last \(view) days")
            .task(id: FindingKey(ids: [id], view: view, newest: [model.latest(id)?.value], sensitivity: model.document.sensitivity(id), end: end)) { found = await model.findings([id], view: view, through: end) }
    }
}

struct TrendTable: View {
    let rows: [TrendRow]
    let tint: Color
    let unit: String
    @Environment(\.dynamicTypeSize) private var typeSize

    static func symbol(_ direction: TrendRow.Direction) -> String {
        switch direction { case .up: "arrow.up"; case .down: "arrow.down"; case .steady: "arrow.right"; case .tooFew: "minus" }
    }
    var body: some View {
        if typeSize.isAccessibilitySize {
            // A table does not fit at the largest sizes, so each period becomes its own row.
            ListCard {
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.name).type(15, .semibold)
                        Text(row.change.isEmpty ? "Needs \(row.needed - row.recorded) more \(unit)" : row.change).type(15)
                        direction(row)
                    }
                    .padding(.vertical, 10).accessibilityElement(children: .combine)
                }
            }
        } else {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 0) {
                GridRow {
                    Text("Period"); Text("Change"); Text("Direction"); Text("Pattern").gridColumnAlignment(.trailing)
                }
                .type(13, .semibold, Theme.sub).padding(.vertical, 9).accessibilityHidden(true)
                ForEach(rows) { row in
                    Rectangle().fill(Theme.line).frame(height: 1).gridCellUnsizedAxes(.horizontal).accessibilityHidden(true)
                    GridRow {
                        Text(row.name).type(15, .semibold)
                        Text(row.change.isEmpty ? "Needs \(row.needed - row.recorded) more" : row.change).frame(maxWidth: .infinity, alignment: .leading).type(row.change.isEmpty ? 13 : 15, .regular, row.change.isEmpty ? Theme.sub : Theme.text)
                        direction(row)
                        Sparkline(values: row.pattern, tint: tint, height: 28).frame(width: 72)
                    }
                    .frame(minHeight: 48)
                    .accessibilityElement(children: .ignore).accessibilityLabel(spoken(row))
                }
            }
            .frame(maxWidth: .infinity).padding(.horizontal, 16).padding(.vertical, 4).background(Theme.card, in: .rect(cornerRadius: Theme.radius))
        }
    }
    private func direction(_ row: TrendRow) -> some View {
        HStack(spacing: 5) { Image(systemName: Self.symbol(row.direction)).accessibilityHidden(true); Text(row.direction.rawValue) }.type(14, .semibold, Theme.sub)
    }
    private func spoken(_ row: TrendRow) -> String {
        row.direction == .tooFew ? "\(row.name). Too few readings. Needs \(row.needed - row.recorded) more \(unit)."
            : "\(row.name). \(row.direction.rawValue). \(row.change)." + (row.label.map { " \(TrendTag.name($0))." } ?? "")
    }
}

struct MeaningSection: View {
    let metric: Metric
    @Environment(AppModel.self) private var model
    var body: some View {
        let series = model.series(metric.id), explained = Explanation.of(metric.id), guides = model.guidelines(metric.id)
        VStack(alignment: .leading, spacing: 6) {
            Heading(series == nil ? "About this metric" : "What this means")
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    if let series {
                        Text("What your value means").type(16, .bold)
                        Paragraph(Meaning.of(series, metric: metric, person: model.person, format: model.format(metric)).text)
                    } else if let explained {
                        Paragraph(explained.what)
                    }
                    if let explained, !explained.act.isEmpty {
                        Text("What to change").type(16, .bold).padding(.top, 6)
                        Bullets(items: explained.act, tint: model.tint(metric.id))
                    }
                }
                .padding(.vertical, 14)
                if let explained {
                    line
                    opening("What it measures and why it matters") { VStack(alignment: .leading, spacing: 8) { Paragraph(explained.what); Paragraph(explained.why) } }
                    line
                    opening("How to read a change") { Paragraph(explained.read) }
                    line
                    opening("What raises or lowers it") { RaisesLowers(explained: explained) }
                    line
                    if !guides.isEmpty {
                        opening(guides.count == 1 ? "Guideline" : "\(guides.count) guidelines and findings") { GuidelineList(guides: guides) }
                        line
                    }
                    opening("How it is measured") { Paragraph(explained.how) }
                    line
                    opening("When to speak to a doctor") { Paragraph(explained.doctor) }
                    line
                    NavigationLink(value: Route.about(metric.id)) { Row("Read it all on one page") { Chevron() } }.buttonStyle(.plain)
                } else if model.document.custom.contains(where: { $0.id == metric.id }) {
                    Paragraph("Metrics you make have trends but never a health status, because no guideline exists for them.", 15, Theme.sub).padding(.bottom, 14)
                }
            }
            .padding(.horizontal, 16).background(Theme.card, in: .rect(cornerRadius: Theme.radius))
        }
    }
    private var line: some View { Rectangle().fill(Theme.line).frame(height: 1).accessibilityHidden(true) }
    private func opening(_ title: String, @ViewBuilder _ content: @escaping () -> some View) -> some View {
        DisclosureGroup { content().padding(.bottom, 14).padding(.top, 2) } label: { Text(title).type(16, .medium).multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 50, alignment: .leading) }
            .tint(Theme.faint)
    }
}

/// Everything that moves a figure: what it is, how soon it shows, and why.
struct RaisesLowers: View {
    let explained: Explanation
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            group("Raises it", "arrow.up", explained.raises)
            group("Lowers it", "arrow.down", explained.lowers)
            group("Can move it either way", "arrow.up.arrow.down", explained.eitherWay)
        }
    }
    @ViewBuilder private func group(_ title: String, _ symbol: String, _ changes: [Explanation.Change]) -> some View {
        if !changes.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Label(title, systemImage: symbol).type(15, .semibold, Theme.sub).accessibilityAddTraits(.isHeader)
                ForEach(changes, id: \.name) { change in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(change.name).type(16, .semibold)
                        Text(change.when).type(13, .semibold, Theme.sub)
                        Paragraph(change.why, 15)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// Each published statement about a metric, with what sort it is, so a study is never read as a target.
struct GuidelineList: View {
    let guides: [Guideline]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(Array(guides.enumerated()), id: \.offset) { _, guide in
                VStack(alignment: .leading, spacing: 3) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(guide.kind.name).type(13, .semibold, Theme.sub)
                        if guide.kind == .none {
                            Paragraph(guide.reason ?? "No published range was found for this measurement.")
                        } else {
                            Text(guide.title).type(16, .semibold)
                            Paragraph(guide.shown)
                            if guide.appliesTo != "Everyone" { Paragraph("Applies to: \(guide.appliesTo.lowercasedFirst)", 14, Theme.sub) }
                            if let reason = guide.reason { Paragraph(reason, 14, Theme.sub) }
                        }
                        if !guide.note.isEmpty { Paragraph(guide.note, 14, Theme.sub) }
                    }
                    .accessibilityElement(children: .combine)
                    SourceLink(name: guide.sourceName, date: guide.date, url: guide.url)
                }
            }
        }
    }
}

struct SourceLink: View {
    let name: String, date: String, url: URL?
    var body: some View {
        if !name.isEmpty {
            let text = [name, date].filter { !$0.isEmpty }.joined(separator: ", ")
            if let url { Link(destination: url) { SourceLine(text, tint: Tint.teal.colour).multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(.rect) } } else { SourceLine(text) }
        }
    }
}

struct NoData: View {
    let metric: Metric
    let add: () -> Void
    @Environment(AppModel.self) private var model
    var body: some View {
        let canAdd = metric.apple == .sleep ? model.canAddSleep : metric.canBeTyped && model.metric(metric.id) != nil
        VStack(spacing: 10) {
            EmptyNote(symbol: "lock", title: "No data available, or access is off",
                      text: metric.apple == nil ? "Nothing has been added yet." : "Apple does not tell the app which one it is. Check that \(model.name(metric.id)) is turned on, and that your watch or another app is recording it.")
            if metric.apple != nil, model.device.dataFrom == .appleHealth {
                WideButton(title: "Check Apple Health access") { Task { if !model.hasAsked(metric.category) { await model.ask(for: metric.category) } else { HealthLink.open() } } }
            }
            if canAdd { WideButton(title: "Add by hand", kind: .soft, action: add) }
        }
    }
}

enum HealthLink {
    /// Opens the Health app. Apple gives no supported way to open one permission page.
    @MainActor static func open() { if let url = URL(string: "x-apple-health://") { UIApplication.shared.open(url) } }
}

// MARK: One day

struct DayView: View {
    let metric: Metric
    let day: Day
    let tint: Color
    @Environment(AppModel.self) private var model
    @State private var content: DayChart.Content?
    @State private var problem = false

    var body: some View {
        let span = model.interval(day, night: metric.isNightly)
        Group {
            switch content {
            case .readings(let readings) where readings.isEmpty: quiet("No data available, or access is off")
            case .stages(let segments) where segments.isEmpty: quiet("No data available, or access is off")
            case .stages(let segments):
                DayChart(content: .stages(segments), metric: metric, format: model.format(metric), tint: tint, day: span)
            case .some(let found):
                DayChart(content: found, metric: metric, format: model.format(metric), tint: tint, day: span)
            case nil: if problem { quiet("Could not read this day. Try again once your iPhone is unlocked.") } else { ProgressView().frame(maxWidth: .infinity, minHeight: 240) }
            }
        }
        .task(id: "\(metric.id.rawValue) \(day.ordinal)") { await load() }
    }
    private func quiet(_ text: String) -> some View { Text(text).type(15, .regular, Theme.sub).frame(maxWidth: .infinity, minHeight: 240) }

    private func load() async {
        content = nil; problem = false
        do {
            if case .night = metric.rule {
                let night = try await model.nights(day...day).first
                content = .stages(try await night.asyncMap(model.stages) ?? [])
            } else if model.document.custom.contains(where: { $0.id == metric.id && $0.formula != nil }) || metric.id == Metric.bodyMassIndex.id {
                // Worked out from other metrics, so there is one value for the day.
                let days = model.summaries(metric.id).filter { $0.day == day }
                content = .readings(days.map { Reading(metric: metric.id, value: $0.value, start: model.interval(day, night: false).start.addingTimeInterval(43200), end: model.interval(day, night: false).start.addingTimeInterval(43200), source: .typedHere) })
            } else {
                content = .readings(try await model.readings(metric.id, days: metric.isNightly ? (day - 1)...day : day...day).filter { $0.counted != nil }.map { found in
                    var reading = found.reading; reading.value = found.counted ?? reading.value; return reading
                })
            }
        } catch { problem = true }
    }
}

extension Optional {
    func asyncMap<T>(_ change: (Wrapped) async throws -> T) async rethrows -> T? { if let self { try await change(self) } else { nil } }
}

extension AppModel {
    /// A night is shown from 6 pm the evening before until noon.
    func interval(_ day: Day, night: Bool) -> DateInterval {
        let start = day.start(in: device.zones.zone(on: day))
        return night ? DateInterval(start: start.addingTimeInterval(-6 * 3600), end: start.addingTimeInterval(12 * 3600))
            : DateInterval(start: start, end: day.next.start(in: device.zones.zone(on: day.next)))
    }
    /// Such as "Mon 14 Dec, 7:02 am", in the time zone of the moment.
    func moment(_ date: Date) -> String {
        let zone = device.zones.zone(at: date), day = Day(date, in: zone)
        return "\(day.withWeekday)\(day.parts.year == today.parts.year ? "" : " \(day.parts.year)"), \(clock(date))"
    }
    func clock(_ date: Date) -> String {
        let zone = device.zones.zone(at: date)
        return ValueFormat(.bedtime).text(date.timeIntervalSince(Day(date, in: zone).start(in: zone)) / 60)
    }
}

// MARK: Changes

struct ChangesScreen: View {
    let ids: [MetricID]
    let title: String
    @Environment(AppModel.self) private var model
    @State private var view = Timeframe.week
    @State private var started = false
    @State private var found: [ShownFinding]?
    @State private var links: [ShownLink]?

    var body: some View {
        Screen(gap: 16) {
            SampleLabel()
            Segments("Period", [.week, .month, .quarter, .half, .year], selection: $view, spoken: \.name)
            ListCard {
                ChoiceRow(title: "Sensitivity", detail: "Applies to every metric you have not changed", symbol: "slider.horizontal.3", options: Sensitivity.allCases.map { ($0, $0.name) },
                          selection: Binding(get: { model.document.settings.sensitivity }, set: { new in model.change("Trend sensitivity") { $0.settings.sensitivity = new } }))
            }
            if let found {
                group("Likely and established", found.filter { ($0.finding.label ?? .early) > .early })
                group("Early signs, may be noise", found.filter { $0.finding.label == .early })
                group("Records", found.filter { $0.finding.label == nil })
                if found.isEmpty { FindingList(found: [], quiet: "Nothing stands out. These metrics moved within their normal spread.", when: "Last \(view.days ?? 0) days") }
            } else {
                FindingList(found: nil, quiet: "", when: "")
            }
            if ids.count > 1 { together }
            waiting
        }
        .navigationTitle("What changed").navigationBarTitleDisplayMode(.inline)
        .task(id: FindingKey(ids: ids, view: view.days ?? 14, newest: [], sensitivity: model.document.settings.sensitivity)) {
            found = nil
            found = await model.findings(ids, view: view.days ?? 14)
        }
        .task { links = await model.links(ids) }
    }

    @ViewBuilder private func group(_ name: String, _ items: [ShownFinding]) -> some View {
        if !items.isEmpty { Captioned(name) { FindingList(found: items, quiet: "", when: "") } }
    }
    private var together: some View {
        ListCard("Often move together", note: "A link never shows that one causes the other.") {
            if let links, !links.isEmpty {
                ForEach(links) { item in
                    Row("\(model.name(item.a)) and \(model.name(item.b))", "\(item.link.together ? "Rise and fall together" : "One rises when the other falls"), \(item.link.sharedDays) shared days", symbol: "link")
                }
            } else {
                Row(links == nil ? "Looking for pairs" : "No pairs yet", links == nil ? nil : "Two metrics need 60 shared days and a clear link before they appear here.")
            }
        }
    }
    @ViewBuilder private var waiting: some View {
        let few = ids.filter { id in model.trendRows(id).first { $0.period == (view.days ?? 14) }?.direction == .tooFew }
        if !few.isEmpty {
            ListCard("Not enough data yet") {
                ForEach(few, id: \.self) { id in
                    if let row = model.trendRows(id).first(where: { $0.period == (view.days ?? 14) }) {
                        LinkRow(model.name(id), "Needs \(max(row.needed - row.recorded, 1)) more \(model.metric(id)?.isNightly == true ? "nights" : "days") recorded", symbol: "circle.dashed", to: .metric(id, tab: nil))
                    }
                }
            }
        }
    }
}

// MARK: About

struct AboutMetricScreen: View {
    let id: MetricID
    @Environment(AppModel.self) private var model
    var body: some View {
        Screen(gap: 20) {
            if let metric = model.metric(id) {
                SampleLabel()
                if let series = model.series(id), let latest = model.latest(id) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack { Text(latest.when).type(14, .semibold, Theme.sub); Spacer(); if let found = latest.assessment { StatusLabel(status: found.status, text: found.label, size: 14) } }
                        Paragraph(Meaning.of(series, metric: metric, person: model.person, format: model.format(metric)).text)
                    }
                    .card()
                }
                let guides = model.guidelines(id)
                if let explained = Explanation.of(id) {
                    section("What it measures") { Paragraph(explained.what) }
                    section("Why it matters") { Paragraph(explained.why) }
                    if !explained.act.isEmpty { section("What to change") { Bullets(items: explained.act, tint: model.tint(id)) } }
                    section("How to read a change") { Paragraph(explained.read) }
                    section("What raises or lowers it") { RaisesLowers(explained: explained) }
                    if !guides.isEmpty { section("Guidelines and findings") { GuidelineList(guides: guides) } }
                    section("How it is measured") { Paragraph(explained.how) }
                    section("When to speak to a doctor") { Paragraph(explained.doctor) }
                    let beside = explained.see.compactMap(model.metric)
                    if !beside.isEmpty {
                        ListCard("Read it beside") {
                            ForEach(beside) { other in LinkRow(model.name(other.id), symbol: other.symbol, tint: model.tint(other.id), value: model.latest(other.id)?.parts.text, to: .metric(other.id, tab: nil)) }
                        }
                    }
                }
                Paragraph("General information. It was written for this app and has not been reviewed by a health professional.", 13, Theme.sub)
            }
        }
        .navigationTitle("About \(model.name(id).lowercasedFirst)").navigationBarTitleDisplayMode(.inline)
    }
    private func section(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 7) { Text(title).type(20, .bold).accessibilityAddTraits(.isHeader); content() }
    }
}

extension Sensitivity { var name: String { rawValue.capitalized } }

extension String {
    /// Keeps names such as HRV as they are.
    var lowercasedFirst: String { dropFirst().first?.isUppercase == true ? self : prefix(1).lowercased() + dropFirst() }
}

struct GuidelineSheet: View {
    let metric: Metric
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Stack {
            Screen {
                let guides = model.guidelines(metric.id)
                if let guide = guides.first {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(guide.kind.name).type(14, .semibold, Theme.sub)
                        Text(guide.kind == .none ? model.name(metric.id) : guide.title).type(24, .bold)
                        if guide.kind == .none { Paragraph(guide.reason ?? "No published range was found for this measurement.") } else { Text(guide.shown).type(18, .semibold) }
                    }
                    if guide.kind != .none {
                        ListCard(note: "Your age and sex come from Apple Health when the app runs. This app never saves them.") {
                            fact("Applies to", guide.appliesTo)
                            fact("Published by", guide.sourceName)
                            fact("Date", guide.date)
                            fact("How it was checked", guide.checked)
                        }
                        if !guide.steps.isEmpty, !guide.limits.isEmpty { ListCard("How the status is set") { ForEach(guide.limits, id: \.name) { fact($0.name, $0.text) } } }
                        if let reason = guide.reason { Paragraph(reason, 15, Theme.sub) }
                    }
                    if !guide.note.isEmpty { Paragraph(guide.note, 15, Theme.sub) }
                    if let url = guide.url { ListCard { Link(destination: url) { Row("Open the source", url.host(), symbol: "book", tint: Tint.teal.colour) { Chevron() } } } }
                    if guides.count > 1 {
                        VStack(alignment: .leading, spacing: 6) {
                            Heading("Also published")
                            Paragraph("These add context. They never change the status above.", 14, Theme.sub)
                            GuidelineList(guides: Array(guides.dropFirst())).card()
                        }
                    }
                }
                ListCard {
                    NavigationLink { SourcesList() } label: { Row("All sources", "\(GuidelineBook.standard.rows.count) entries, checked \(checkedOn)", symbol: "list.bullet", tint: Tint.teal.colour) { Chevron() } }.buttonStyle(.plain)
                }
                Paragraph("Published figures describe the general population. None of them is based on your past readings.", 14, Theme.sub)
            }
            .navigationTitle("Guidelines").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDragIndicator(.visible)
    }
    private func fact(_ name: String, _ value: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) { Text(name).type(16, .medium); Spacer(minLength: 16); Text(value).type(16, .regular, Theme.sub).lineLimit(1) }
            VStack(alignment: .leading, spacing: 2) { Text(name).type(16, .medium); Text(value).type(15, .regular, Theme.sub) }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 12).accessibilityElement(children: .combine)
    }
}
private var checkedOn: String { let p = GuidelineBook.standard.compiled.split(separator: "-").compactMap { Int($0) }; return p.count == 3 ? "\(Day(p[0], p[1], p[2]).monthName) \(p[0])" : "" }

struct SourcesList: View {
    /// One group, or an index of them all.
    var group: String?
    @State private var text = ""
    var body: some View {
        let all = GuidelineBook.standard.rows.filter { group == nil || $0.group == group }
        let rows = all.filter { text.isEmpty || "\($0.group) \($0.metric) \($0.source)".localizedCaseInsensitiveContains(text) }
        let groups = Array(Set(rows.map(\.group))).sorted()
        Screen {
            TextBox(prompt: "Search guidelines", text: $text, symbol: "magnifyingglass")
            if group == nil, text.isEmpty {
                ListCard(note: GuidelineBook.standard.status) {
                    ForEach(groups, id: \.self) { name in
                        let count = rows.filter { $0.group == name }.count
                        NavigationLink { SourcesList(group: name) } label: { Row(name) { Chevron(value: "\(count)") } }.buttonStyle(.plain).accessibilityIdentifier("sources.\(name)")
                    }
                }
            } else if rows.isEmpty {
                EmptyNote(symbol: "magnifyingglass", title: "Nothing found", text: "Try the name of a metric, or of the group that published the guideline.")
            } else {
                ForEach(groups, id: \.self) { name in ListCard(group == nil ? name : nil) { ForEach(rows.filter { $0.group == name }) { entry($0) } } }
            }
        }
        .navigationTitle(group ?? "Guidelines and sources").navigationBarTitleDisplayMode(.inline)
    }
    private func entry(_ row: GuidelineBook.SourceRow) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(row.metric).type(16, .semibold)
            if row.kind != .none { Text(row.kind.name).type(13, .semibold, Theme.sub) }
            // "Within" only means something when there is an outside.
            if !row.within.isEmpty { Text(row.slightly.isEmpty && row.well.isEmpty ? row.within : "Within: \(row.within)").type(14) }
            if !row.slightly.isEmpty { Text("Slightly outside: \(row.slightly)").type(14) }
            if !row.well.isEmpty { Text("Well outside: \(row.well)").type(14) }
            if !row.note.isEmpty { Text(row.note).type(13, .regular, Theme.sub) }
            SourceLink(name: row.source, date: row.date, url: row.url)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
    }
}

/// Goes to one date, or shows the days between two.
struct DatesSheet: View {
    @State private var isRange: Bool
    @State private var from: Date
    @State private var to: Date
    let latest: Date
    let choose: (Day?, Day) -> Void
    @Environment(\.dismiss) private var dismiss
    init(from: Day, to: Day, isRange: Bool, today: Day, choose: @escaping (Day?, Day) -> Void) {
        // Handled in one fixed time zone, so the day picked is the day returned.
        _from = State(initialValue: from.start(in: .gmt)); _to = State(initialValue: to.start(in: .gmt)); _isRange = State(initialValue: isRange)
        latest = today.start(in: .gmt); self.choose = choose
    }
    var body: some View {
        Stack {
            Screen {
                Segments(options: [(false, "One date", "One date"), (true, "Start and end", "Start and end")], selection: $isRange, label: "Dates")
                if isRange {
                    ListCard {
                        DatePicker("From", selection: $from, in: ...to, displayedComponents: .date).frame(minHeight: 52)
                        DatePicker("To", selection: $to, in: from...latest, displayedComponents: .date).frame(minHeight: 52)
                    }
                    .datePickerStyle(.compact)
                } else {
                    DatePicker("Date", selection: $to, in: ...latest, displayedComponents: .date).datePickerStyle(.graphical).labelsHidden()
                }
            }
            .environment(\.timeZone, .gmt)
            .navigationTitle("Choose dates").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { choose(isRange ? Day(min(from, to), in: .gmt) : nil, Day(isRange ? max(from, to) : to, in: .gmt)); dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
