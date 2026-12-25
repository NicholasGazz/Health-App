import AppState
import HealthCore
import SwiftUI

/// One of the owner's tabs.
struct TabScreen: View {
    let id: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: TabSheet?
    @State private var asksToDelete = false

    var body: some View {
        if let page = model.document.tab(id) {
            let cards = model.document.visibleCards(page), density = model.document.settings.density
            Screen(gap: density.gap) {
                header(page)
                if let problem = model.problem {
                    ProblemCard(text: problem)
                }
                AlertCards()
                if cards.isEmpty {
                    EmptyNote(symbol: "square.grid.2x2", title: "Nothing in this tab yet", text: "Add the metrics you want to see together. You can rearrange them later.")
                    WideButton(title: "Add metrics") { sheet = .pick }
                    WideButton(title: "Use a template", kind: .soft) { sheet = .template }
                } else if let loading = model.loading, cards.flatMap(\.metrics).allSatisfy({ model.latest($0) == nil }) {
                    FirstLoad(loading: loading)
                } else {
                    ForEach(Card.rows(cards, single: typeSize.isAccessibilitySize), id: \.first?.id) { row in
                        HStack(alignment: .top, spacing: density.tileGap) {
                            ForEach(row) { CardView(card: $0, page: page).frame(maxHeight: .infinity) }
                            if row.count == 1, row[0].size == .half, !typeSize.isAccessibilitySize { Color.clear.frame(maxWidth: .infinity) }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .refreshable { await model.refresh() }
            .navigationTitle(page.name).navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { menu(page) }
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .arrange: ArrangeSheet(id: id)
                case .pick: PickMetricsSheet(tab: id)
                case .rename: TabDetailsSheet(id: id)
                case .template: TemplateSheet(id: id)
                }
            }
            .confirmationDialog("Delete \(page.name)?", isPresented: $asksToDelete, titleVisibility: .visible) {
                Button("Delete tab", role: .destructive) { model.change("Delete \(page.name)") { $0.delete(id) }; dismiss() }
            } message: { Text("Your readings are not affected.") }
        }
    }

    private func header(_ page: TabPage) -> some View {
        HStack(spacing: 10) {
            Text("\(model.today.weekdayName) \(model.today.long)").type(15, .semibold, Theme.sub)
            SampleLabel()
            Spacer()
            if let loading = model.loading { ProgressView(value: loading.fraction).frame(width: 60).accessibilityLabel("Reading history") }
        }
    }

    private enum TabSheet: Identifiable { case arrange, pick, rename, template; var id: Self { self } }

    private func menu(_ page: TabPage) -> some View {
        Menu {
            Button("Edit cards", systemImage: "square.and.pencil") { sheet = .arrange }
            Button("Add metrics", systemImage: "plus") { sheet = .pick }
            Button("Rename, icon and colour", systemImage: "pencil") { sheet = .rename }
            Button("Duplicate", systemImage: "plus.square.on.square") { model.change("Duplicate \(page.name)") { $0.duplicate(id) } }
            if model.canUndo { Button("Undo \(model.undoName ?? "")", systemImage: "arrow.uturn.backward") { model.undo() } }
            Button("Delete", systemImage: "trash", role: .destructive) { asksToDelete = true }
        } label: { Label("Edit this tab", systemImage: "ellipsis") }
    }
}

struct ProblemCard: View {
    let text: String
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Could not read Apple Health", systemImage: "exclamationmark.triangle").type(16, .semibold, Theme.caution)
            Paragraph(text, 15, Theme.sub)
            HStack(spacing: 24) {
                Button("Try again") { Task { if model.isHealthBlocked { await model.askAgain() } else { await model.refresh() } } }
                if model.isHealthBlocked { NavigationLink("Use an export file", value: Route.data) }
            }
            .type(16, .semibold, Tint.teal.colour).frame(minHeight: 44)
        }
        .card()
    }
}

struct Placeholders: View {
    var body: some View {
        VStack(spacing: 14) {
            Label("Getting the latest readings", systemImage: "clock").type(15, .semibold, Theme.sub).frame(maxWidth: .infinity, alignment: .leading)
            block(220)
            HStack(spacing: 10) { block(150); block(150) }
            HStack(spacing: 10) { block(150); block(150) }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Getting the latest readings")
    }
    private func block(_ height: CGFloat) -> some View { RoundedRectangle(cornerRadius: Theme.radius).fill(Theme.card).frame(height: height) }
}

struct LoadingScreen: View { var body: some View { Screen { Placeholders() } } }

// MARK: Cards

struct CardView: View {
    let card: Card
    let page: TabPage
    @Environment(AppModel.self) private var model

    var body: some View {
        switch card.content {
        case .metric(let id): MetricCard(card: card, id: id, tab: page.id)
        case .score(let score): ScoreCard(card: card, score: score)
        case .sleepStages: StagesCard(tab: page.id)
        case .compare(let a, let b): CompareCard(a: a, b: b, tab: page.id)
        case .workouts: WorkoutsCard()
        case .strength: StrengthCard()
        case .heartNotices: NoticesCard()
        case .whatChanged: ChangedCard(ids: page.metrics, title: page.name)
        }
    }
}

/// The shared top line of a small card.
struct CardTitle: View {
    let symbol: String, name: String, tint: Color
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).type(15, .medium, tint).accessibilityHidden(true)
            Text(name).type(14, .semibold, Theme.sub).fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension AppModel {
    func tint(_ id: MetricID, card: Card? = nil) -> Color { (card?.tint ?? document.style(id).tint ?? metric(id)?.category.tint ?? .teal).colour }
}

struct MetricCard: View {
    let card: Card
    let id: MetricID
    let tab: UUID
    @Environment(AppModel.self) private var model
    @State private var none: Day?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let metric = model.metric(id) {
            NavigationLink(value: Route.metric(id, tab: tab)) {
                VStack(alignment: .leading, spacing: 9) { inside(metric) }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .card(model.document.settings.density.padding)
            }
            .buttonStyle(Pressed()).accessibilityElement(children: .combine)
            .accessibilityIdentifier("metric-card.\(id.rawValue)")
        }
    }

    @ViewBuilder private func inside(_ metric: Metric) -> some View {
        let tint = model.tint(id, card: card), latest = model.latest(id), wide = card.size != .half
        if wide {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
            layout {
                CardTitle(symbol: metric.symbol, name: model.document.name(metric), tint: tint)
                if !typeSize.isAccessibilitySize { Spacer() }
                if card.showsStatus, let status = latest?.assessment?.status { StatusLabel(status: status) }
            }
        } else {
            CardTitle(symbol: metric.symbol, name: model.shortName(id), tint: tint)
        }
        if let latest {
            if id == Metric.wristTemperature.id, let usual = model.usual(id) {
                let deviation = model.format(metric).wristDeviation(latest.value, from: usual)
                BigValue(parts: deviation, size: wide ? 40 : 28)
                if !deviation.unit.isEmpty { Text("From usual").type(13, .semibold, Theme.sub) }
            } else {
                BigValue(parts: latest.parts, size: wide ? 40 : 28)
            }
            if wide || latest.day < model.today - 1 { Text(latest.when).type(13, .regular, Theme.sub) }
            picture(metric, latest, tint)
            if !wide { Spacer(minLength: 0); foot(metric, latest) } else if let usual = model.usual(id) {
                Text("Your usual this month: \(model.format(metric).text(usual))").type(14, .regular, Theme.sub)
            }
        } else {
            Text("No data available, or access is off").type(14, .regular, Theme.sub).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private func picture(_ metric: Metric, _ latest: Latest, _ tint: Color) -> some View {
        let recent = model.series(id)?.window(endingOn: model.today, days: 14) ?? []
        switch card.look {
        case .number: EmptyView()
        case .sparkline, .comparison: Sparkline(values: recent, tint: tint)
        case .chart:
            if let plot = model.plot(id, card.size == .half ? .week : metric.rule == .total ? .week : .month, end: model.today) {
                MetricChart(plot: plot, format: model.format(metric), tint: tint, look: model.look(metric), guideline: model.guideline(id), height: card.size == .tall ? 260 : card.size == .full ? 150 : 90,
                            background: Theme.card, isFull: false, name: model.name(id), selected: $none).allowsHitTesting(false)
            }
        case .rangeBar:
            if let band = model.plot(id, .month, end: model.today)?.band { RangeBar(value: latest.value, band: band, tint: tint) } else { Sparkline(values: recent, tint: tint) }
        case .goalRing:
            if let goal = model.document.style(id).goal, !metric.isClockTime { Meter(value: goal.progress(latest.value), tint: tint) } else { Sparkline(values: recent, tint: tint) }
        }
    }

    @ViewBuilder private func foot(_ metric: Metric, _ latest: Latest) -> some View {
        if card.look == .goalRing, let goal = model.document.style(id).goal {
            Text("Goal \(goal.direction == .atMost ? "under " : "")\(model.format(metric).text(goal.value))").type(13, .semibold, Theme.sub)
        } else if card.showsStatus, let found = latest.assessment, found.status != .noGuideline {
            StatusLabel(status: found.status)
        } else if latest.soFar {
            Text("So far today").type(13, .semibold, Theme.sub)
        } else if let usual = model.usual(id) {
            Text("Usually \(model.format(metric).text(usual))").type(13, .regular, Theme.sub)
        } else {
            Text(latest.when).type(13, .regular, Theme.sub)
        }
    }
}

extension AppModel {
    func look(_ metric: Metric) -> MetricStyle.ChartLook { document.style(metric.id).chart ?? (metric.rule == .total ? .bars : .line) }
}

struct ScoreCard: View {
    let card: Card
    let score: Score
    @Environment(AppModel.self) private var model
    var body: some View {
        NavigationLink(value: score == .healthAge ? Route.healthAge : .score(score)) {
            VStack(alignment: .leading, spacing: 9) {
                CardTitle(symbol: score.symbol, name: score.name, tint: (card.tint ?? score.tint).colour)
                content
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).card(model.document.settings.density.padding)
        }
        .buttonStyle(Pressed()).accessibilityElement(children: .combine)
    }

    @ViewBuilder private var content: some View {
        let tint = (card.tint ?? score.tint).colour, wide = card.size != .half
        switch score {
        case .sleep:
            if let sleep = model.sleepScore() { numbers(sleep.total, sleep.shortLine, wide ? sleep.parts.map { ($0.name.rawValue, $0.points / $0.most) } : [], tint) } else { waiting }
        case .readiness:
            if let ready = model.readiness() { numbers(ready.total, wide ? ready.line : ready.shortLine, wide ? ready.parts.map { ($0.name.rawValue, $0.points / $0.name.most) } : [], tint) } else { waiting }
        case .healthAge:
            if case .estimate(let age) = model.healthAge() {
                BigValue(parts: .init(number: AgeText.difference(age.years), unit: "years"), size: wide ? 40 : 28)
                Text(AgeText.range(age)).type(13, .semibold, Theme.sub)
            } else { waiting }
        }
    }
    @ViewBuilder private func numbers(_ total: Int, _ line: String, _ parts: [(name: String, share: Double)], _ tint: Color) -> some View {
        BigValue(parts: .init(number: "\(total)", unit: "of 100"), size: parts.isEmpty ? 28 : 40)
        if parts.isEmpty { Meter(value: Double(total) / 100, tint: tint) }
        Text(line).type(parts.isEmpty ? 13 : 15, parts.isEmpty ? .semibold : .regular, Theme.sub)
        ForEach(parts, id: \.name) { part in
            HStack(spacing: 10) {
                Text(part.name).type(14, .semibold, Theme.sub).frame(maxWidth: .infinity, alignment: .leading)
                Meter(value: part.share, tint: tint, height: 6).frame(maxWidth: .infinity)
            }
        }
    }
    private var waiting: some View { Text("Not enough data yet").type(14, .regular, Theme.sub) }
}

enum AgeText {
    static func signed(_ years: Double) -> String {
        let size = (abs(years) * 10).rounded() / 10
        return (size == 0 ? "" : years < 0 ? "−" : "+") + String(format: "%.1f", size)
    }
    static func difference(_ years: Double) -> String { signed(years) }
    static func range(_ age: HealthAge) -> String { "Likely \(signed(age.years - age.margin)) to \(signed(age.years + age.margin))" }
    static func headline(_ age: HealthAge) -> String {
        let size = String(format: "%.1f", (abs(age.years) * 10).rounded() / 10)
        return size == "0.0" ? "About your real age" : "\(size) years \(age.years < 0 ? "younger" : "older")"
    }
}

struct StagesCard: View {
    let tab: UUID
    @Environment(AppModel.self) private var model
    private static let parts: [(metric: Metric, name: String, strength: Double)] = [(.deepSleep, "Deep", 1), (.coreSleep, "Core", 0.62), (.remSleep, "REM", 0.36), (.timeAwake, "Awake", 0)]

    var body: some View {
        let tint = model.tint(Metric.sleep.id)
        let found = Self.parts.compactMap { part in model.latest(part.metric.id).map { (part.name, part.strength, $0) } }
        NavigationLink(value: Route.metric(Metric.deepSleep.id, tab: tab)) {
            VStack(alignment: .leading, spacing: 12) {
                CardTitle(symbol: "moon", name: found.first.map { "Stages, \($0.2.when.lowercased())" } ?? "Sleep stages", tint: tint)
                if found.count > 1 {
                    let total = found.reduce(0) { $0 + $1.2.value }
                    GeometryReader { box in
                        HStack(spacing: 2) {
                            ForEach(found, id: \.0) { part in
                                Rectangle().fill(part.1 > 0 ? tint.opacity(part.1) : Theme.faint).frame(width: max(2, (box.size.width - 6) * part.2.value / max(total, 1)))
                            }
                        }
                    }
                    .frame(height: 22).clipShape(.rect(cornerRadius: 7)).accessibilityHidden(true)
                    Flow(spacing: 14) {
                        ForEach(found, id: \.0) { part in
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 5) {
                                    RoundedRectangle(cornerRadius: 3).fill(part.1 > 0 ? tint.opacity(part.1) : Theme.faint).frame(width: 9, height: 9).accessibilityHidden(true)
                                    Text(part.0).type(13, .semibold, Theme.sub)
                                }
                                Text(part.2.parts.text).type(15, .semibold)
                            }
                        }
                    }
                    StatusLabel(status: .noGuideline, text: "No agreed targets for stages")
                } else {
                    Text("No data available, or access is off").type(14, .regular, Theme.sub)
                }
            }
            .card()
        }
        .buttonStyle(Pressed()).accessibilityElement(children: .combine)
    }
}

struct CompareCard: View {
    let a: MetricID, b: MetricID
    let tab: UUID
    @Environment(AppModel.self) private var model
    @State private var links: [ShownLink]?
    var body: some View {
        NavigationLink(value: Route.metric(a, tab: tab)) {
            VStack(alignment: .leading, spacing: 10) {
                Flow(spacing: 8) {
                    CardTitle(symbol: model.metric(a)?.symbol ?? "", name: model.name(a), tint: model.tint(a))
                    Text("with").type(14, .regular, Theme.sub)
                    CardTitle(symbol: model.metric(b)?.symbol ?? "", name: model.name(b), tint: model.tint(b))
                }
                TwoLines(a: values(a), b: values(b), tintA: model.tint(a), tintB: model.tint(b))
                Text(sentence).type(13, .regular, Theme.sub)
            }
            .card()
        }
        .buttonStyle(Pressed()).accessibilityElement(children: .combine)
        .task(id: model.today) { links = await model.links([a, b]) }
    }
    private func values(_ id: MetricID) -> [Double?] { model.series(id)?.window(endingOn: model.today, days: 30) ?? [] }
    private var sentence: String {
        guard let link = links?.first?.link else { return "Last 30 days, each on its own scale. No clear link over the last 6 months." }
        return link.together ? "These often rise and fall together. That does not show one causes the other." : "When one rises the other often falls. That does not show one causes the other."
    }
}

struct WorkoutsCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Workouts").type(20, .bold).accessibilityAddTraits(.isHeader)
                Spacer()
                NavigationLink("All", value: Route.records(.workouts)).type(15, .semibold, Tint.teal.colour).frame(minHeight: 44)
            }
            if model.workouts.isEmpty {
                Text("No data available, or access is off").type(14, .regular, Theme.sub).card()
            } else {
                ListCard { ForEach(model.workouts.prefix(3)) { RecordRow(record: $0) } }
            }
        }
    }
}

struct RecordRow: View {
    let record: HealthRecord
    var body: some View {
        let last = record.facts.last { $0.name != "Duration" }?.value ?? record.facts.last?.value
        Row(record.title, Day(record.start, in: .current).withWeekday + (record.kind == .workouts ? ", \(ValueFormat.duration(record.minutes).text)" : ""),
            symbol: record.kind == .workouts && !record.isStrength ? "figure.walk" : record.kind.symbol, tint: record.kind.category.tint.colour) {
            Text(last ?? "").type(15, .regular, Theme.sub)
        }
        .accessibilityElement(children: .combine)
    }
}

struct StrengthCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let days = model.strengthDaysThisWeek
        NavigationLink(value: Route.records(.workouts)) {
            VStack(alignment: .leading, spacing: 9) {
                CardTitle(symbol: "dumbbell", name: "Strength", tint: Tint.lime.colour)
                BigValue(parts: .init(number: "\(days)", unit: days == 1 ? "day this week" : "days this week"))
                Meter(value: Double(days) / 2, tint: Tint.lime.colour)
                Spacer(minLength: 0)
                // The Australian guideline is at least two days a week. The week is not over, so fewer is not yet a miss.
                if days >= 2 { StatusLabel(status: .within) } else { Text("Guideline 2 or more").type(13, .semibold, Theme.sub) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).card(model.document.settings.density.padding)
        }
        .buttonStyle(Pressed()).accessibilityElement(children: .combine)
    }
}

struct NoticesCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        NavigationLink(value: Route.records(.heartNotices)) {
            VStack(alignment: .leading, spacing: 9) {
                CardTitle(symbol: "bell", name: "Rhythm notices", tint: Tint.coral.colour)
                BigValue(parts: .init(number: model.heartNotices.isEmpty ? "None" : "\(model.heartNotices.count)", unit: ""))
                Text(model.heartNotices.first.map { "\($0.title), \(Day($0.start, in: .current).short)" } ?? "Shown here only after Apple Health issues one").type(13, .regular, Theme.sub)
                Spacer(minLength: 0)
                Text("Last 12 months").type(13, .semibold, Theme.sub)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).card(model.document.settings.density.padding)
        }
        .buttonStyle(Pressed()).accessibilityElement(children: .combine)
    }
}

struct ChangedCard: View {
    let ids: [MetricID]
    let title: String
    var view = 14
    @Environment(AppModel.self) private var model
    @State private var found: [ShownFinding]?
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("What changed").type(20, .bold).accessibilityAddTraits(.isHeader)
                Spacer()
                NavigationLink("All", value: Route.changes(ids, title: title)).type(15, .semibold, Tint.teal.colour).frame(minHeight: 44)
            }
            FindingList(found: found.map { Array($0.prefix(3)) }, quiet: "Nothing stands out. These metrics moved within their normal spread.", when: "Last \(view) days")
        }
        .task(id: FindingKey(ids: ids, view: view, newest: ids.map { model.latest($0)?.value })) { found = await model.findings(ids, view: view) }
    }
}

/// Changes whenever findings should be worked out again.
struct FindingKey: Hashable { var ids: [MetricID]; var view: Int; var newest: [Double?]; var sensitivity: Sensitivity?; var end: Day? }

struct FindingList: View {
    /// Nil while they are being worked out.
    let found: [ShownFinding]?
    let quiet: String
    let when: String
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(spacing: 0) {
            Divided {
                if let found {
                    if found.isEmpty { row("checkmark", Theme.sub, quiet, nil, when, steady: true) }
                    ForEach(found) { item in row(item.metric.symbol, model.tint(item.metric.id), item.text.sentence, item.finding.label, item.text.detail) }
                } else {
                    HStack(spacing: 10) { ProgressView(); Text("Looking for changes").type(15, .regular, Theme.sub); Spacer() }.frame(minHeight: 56)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 2).background(Theme.card, in: .rect(cornerRadius: Theme.radius))
    }
    private func row(_ symbol: String, _ tint: Color, _ sentence: String, _ label: Finding.Label?, _ detail: String, steady: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).type(17, .medium, tint).fixedSize().frame(minWidth: 24).padding(.top, 2).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(sentence).type(16, .medium).fixedSize(horizontal: false, vertical: true)
                Flow(spacing: 8) { TrendTag(label: label, isSteady: steady); Text(detail).type(12, .regular, Theme.sub) }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12).accessibilityElement(children: .combine)
    }
}
