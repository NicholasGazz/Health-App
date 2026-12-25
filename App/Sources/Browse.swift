import AppState
import HealthCore
import SwiftUI

struct BrowseScreen: View {
    @Environment(AppModel.self) private var model
    @State private var text = ""
    @State private var sheet: BrowseSheet?
    private enum BrowseSheet: Identifiable { case add, newTab, note(Note); var id: String { switch self { case .add: "add"; case .newTab: "tab"; case .note(let n): n.id.uuidString } } }

    var body: some View {
        Screen {
            SampleLabel()
            if text.trimmingCharacters(in: .whitespaces).isEmpty { sections } else { results }
        }
        .navigationTitle("Browse")
        .searchable(text: $text, prompt: "Metrics, tabs and notes")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Add a reading", systemImage: "plus") { sheet = .add }
                NavigationLink(value: Route.settings) { Label("Settings", systemImage: "gearshape") }
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .add: ChooseToAddSheet()
            case .newTab: NewTabSheet()
            case .note(let note): NoteSheet(note: note, day: note.from, metric: nil)
            }
        }
    }

    @ViewBuilder private var sections: some View {
        let settings = model.document.settings, hidden = settings.hiddenCategories
        if settings.healthAge || settings.sleepScore || settings.readiness {
            ListCard("Scores") {
                if settings.healthAge { LinkRow("Health Age", ageLine, symbol: Score.healthAge.symbol, tint: Score.healthAge.tint.colour, to: .healthAge).accessibilityIdentifier("browse.healthAge") }
                if settings.sleepScore { LinkRow("Sleep score", symbol: Score.sleep.symbol, tint: Score.sleep.tint.colour, value: model.sleepScore().map { "\($0.total)" }, to: .score(.sleep)) }
                if settings.readiness { LinkRow("Readiness", symbol: Score.readiness.symbol, tint: Score.readiness.tint.colour, value: model.readiness().map { "\($0.total)" }, to: .score(.readiness)) }
            }
        }
        ListCard("Unpinned tabs") {
            ForEach(model.document.unpinned) { page in LinkRow(page.name, cardCount(page), symbol: page.symbol, tint: page.colour.colour, to: .tab(page.id)) }
            ButtonRow("New tab", symbol: "plus") { sheet = .newTab }
            LinkRow("Edit tabs", symbol: "square.and.pencil", to: .tabs)
        }
        ListCard("All metrics", note: "Categories with no data stay out of the way until you turn them on.") {
            ForEach(Metric.Category.allCases.filter { !hidden.contains($0) }) { category in
                LinkRow(category.rawValue, category.about, symbol: category.symbol, tint: category.tint.colour, to: .category(category))
            }
            LinkRow("Metrics you made", symbol: "function", value: model.document.custom.isEmpty ? nil : "\(model.document.custom.count)", to: .custom)
            LinkRow("Hidden categories", symbol: "eye.slash", value: "\(hidden.count)", to: .hidden)
        }
    }
    private var ageLine: String? { if case .estimate(let age) = model.healthAge() { AgeText.headline(age) } else { "Not enough data yet" } }

    @ViewBuilder private var results: some View {
        let found = model.search(text)
        if found.metrics.isEmpty, found.tabs.isEmpty, found.notes.isEmpty {
            EmptyNote(symbol: "magnifyingglass", title: "No matches", text: "Try another word, such as pulse, sugar or sleep.")
        }
        if !found.tabs.isEmpty { ListCard("Tabs") { ForEach(found.tabs) { LinkRow($0.name, symbol: $0.symbol, tint: $0.colour.colour, to: .tab($0.id)) } } }
        if !found.metrics.isEmpty { ListCard("Metrics") { ForEach(found.metrics) { MetricRow(metric: $0) } } }
        if !found.notes.isEmpty {
            ListCard("Notes") { ForEach(found.notes) { note in ButtonRow(note.text.isEmpty ? note.tags.joined(separator: ", ") : note.text, note.from.withWeekday, symbol: "tag", opens: true) { sheet = .note(note) } } }
        }
    }
}

func cardCount(_ page: TabPage) -> String { page.cards.count == 1 ? "1 card" : "\(page.cards.count) cards" }

struct MetricRow: View {
    let metric: Metric
    @Environment(AppModel.self) private var model
    var body: some View {
        let latest = model.latest(metric.id)
        LinkRow(model.document.name(metric), latest?.when ?? "No data available, or access is off", symbol: metric.symbol, tint: latest == nil ? Theme.faint : model.tint(metric.id), value: latest?.parts.text, to: .metric(metric.id, tab: nil))
    }
}

struct CategoryScreen: View {
    let category: Metric.Category
    @Environment(AppModel.self) private var model
    @State private var isBusy = false
    var body: some View {
        let all = Metric.all.filter { $0.category == category }, known = all.filter { model.latest($0.id) != nil }, rest = all.filter { model.latest($0.id) == nil }
        let kinds = RecordKind.allCases.filter { $0.category == category }
        Screen {
            SampleLabel()
            if !model.hasAsked(category) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Allow access to \(category.rawValue.lowercased())").type(17, .semibold)
                    Paragraph("This app has not asked Apple Health for these yet. Apple shows its own list next, and you choose what to turn on.", 15, Theme.sub)
                    WideButton(title: "Ask Apple Health") { isBusy = true; Task { await model.ask(for: category); isBusy = false } }.disabled(isBusy)
                }
                .card()
            }
            if !known.isEmpty { ListCard { ForEach(known) { MetricRow(metric: $0) } } }
            if !kinds.isEmpty { ListCard("Records") { ForEach(kinds) { LinkRow($0.rawValue, symbol: $0.symbol, tint: category.tint.colour, to: .records($0)) } } }
            if !rest.isEmpty { ListCard("No readings", note: "Apple does not say whether a reading is missing or access is off.") { ForEach(rest) { MetricRow(metric: $0) } } }
        }
        .navigationTitle(category.rawValue).navigationBarTitleDisplayMode(.inline)
        .refreshable { await model.refresh(only: all) }
        .task { if model.hasAsked(category) { await model.refresh(only: all) } }
    }
}

struct HiddenScreen: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Screen {
            ListCard(note: "Hiding a category takes it out of Browse and search. Its readings, and any cards you have made, stay.") {
                ForEach(Metric.Category.allCases) { category in
                    SwitchRow(category.rawValue, category.about, symbol: category.symbol, tint: category.tint.colour, isOn: Binding(
                        get: { !model.document.settings.hiddenCategories.contains(category) },
                        set: { shown in model.change(shown ? "Show \(category.rawValue)" : "Hide \(category.rawValue)") { if shown { $0.settings.hiddenCategories.remove(category) } else { $0.settings.hiddenCategories.insert(category) } } }))
                }
            }
        }
        .navigationTitle("Categories").navigationBarTitleDisplayMode(.inline)
    }
}

struct RecordsScreen: View {
    let kind: RecordKind
    @Environment(AppModel.self) private var model
    @State private var found: [HealthRecord]?
    @State private var problem = false
    @State private var shown = 60
    private var isTooNew: Bool { kind.needsOS.map { UIDevice.current.systemVersion.compare("\(Int($0))", options: .numeric) == .orderedAscending } ?? false }
    var body: some View {
        Screen {
            SampleLabel()
            if let caution = kind.caution { Label { Paragraph(caution, 15) } icon: { Image(systemName: "info.circle").foregroundStyle(Theme.caution) }.card() }
            if kind == .cycle { CycleCard() }
            if isTooNew {
                Paragraph("Needs iOS \(Int(kind.needsOS ?? 0)) or later.", 16, Theme.sub).card()
            } else if problem {
                Paragraph("Could not read these. Try again once your iPhone is unlocked.", 16, Theme.sub).card()
            } else if let found {
                if found.isEmpty { EmptyNote(symbol: kind.symbol, title: "No data available, or access is off", text: "Anything Apple Health holds, and lets this app read, appears here.") }
                let months = Dictionary(grouping: found.prefix(shown)) { record in let p = Day(record.start, in: .current).parts; return p.year * 12 + p.month - 1 }
                ForEach(months.keys.sorted(by: >), id: \.self) { month in
                    ListCard("\(Day(month / 12, month % 12 + 1, 1).monthName) \(month / 12)") {
                        ForEach(months[month] ?? []) { record in
                            DisclosureGroup {
                                VStack(spacing: 6) {
                                    ForEach(record.facts + [HealthRecord.Fact("Recorded by", record.source)], id: \.self) { fact in
                                        HStack(alignment: .firstTextBaseline) { Text(fact.name).type(15, .regular, Theme.sub); Spacer(); Text(fact.value).type(15, .medium).multilineTextAlignment(.trailing) }.accessibilityElement(children: .combine)
                                    }
                                    if kind == .workouts { EffortRows(workout: record) }
                                }
                                .padding(.bottom, 12)
                            } label: { RecordRow(record: record) }.tint(Theme.faint)
                        }
                    }
                }
                if found.count > shown { WideButton(title: "Show more", kind: .soft) { shown += 120 } }
            } else { ProgressView().frame(maxWidth: .infinity).padding(40) }
        }
        .navigationTitle(kind.rawValue).navigationBarTitleDisplayMode(.inline)
        .task { if !isTooNew { do { found = try await model.records(kind) } catch { problem = true } } }
    }
}

/// Read only when a workout is opened, because one can hold hundreds of readings.
struct EffortRows: View {
    let workout: HealthRecord
    @Environment(AppModel.self) private var model
    @State private var effort: WorkoutEffort?
    @State private var isDone = false
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let effort {
                Text("Heart rate effort").type(15, .semibold).padding(.top, 8).accessibilityAddTraits(.isHeader)
                ForEach(WorkoutEffort.Band.allCases, id: \.self) { band in
                    HStack { Text(band.rawValue).type(15, .regular, Theme.sub); Spacer(); Text(ValueFormat.duration(effort.minutes[band] ?? 0).text).type(15, .medium) }.accessibilityElement(children: .combine)
                }
                Paragraph("Moderate is \(Int(effort.moderate.lowerBound)) to \(Int(effort.moderate.upperBound)) bpm for you: 50 to 70% of an estimated maximum of \(Int(effort.maximum)), which is 220 minus your age. It is a rough guide. \(WorkoutEffort.source).", 13, Theme.sub)
            } else if isDone {
                Paragraph("Effort needs heart rate readings during the workout, and your date of birth in Apple Health.", 13, Theme.sub)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task { effort = await model.effort(in: workout); isDone = true }
    }
}

struct CycleCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Next period, estimated").type(15, .semibold, Theme.sub).accessibilityAddTraits(.isHeader)
            switch model.cycleEstimate {
            case .next(let days, let typical, let cycles):
                Text("\(days.lowerBound.short) to \(days.upperBound.short)").type(24, .bold)
                Paragraph("Your last \(cycles) cycles were usually \(typical) days. This only repeats that pattern.", 15, Theme.sub)
            case .needs(let more):
                Paragraph("Needs \(more) more complete \(more == 1 ? "cycle" : "cycles") in your log.", 16)
            case .tooVaried:
                Paragraph("Your logged cycles vary too much for a useful guess. If they are often shorter than 21 days, longer than 35, or have changed, talk to a doctor.", 16)
            }
            Paragraph("Do not use this to avoid or plan a pregnancy. Fertile days are left out on purpose. \(CycleEstimate.source).", 13, Theme.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading).card()
    }
}

struct ChooseToAddSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var chosen: Metric?
    @State private var addsSleep = false
    private static let first: [Metric] = [.weight, .systolic, .waist, .bodyTemperature, .bloodGlucose, .bloodOxygen, .water]
    var body: some View {
        let hidden = model.document.settings.hiddenCategories
        let all = Metric.all.filter { $0.canBeTyped && !hidden.contains($0.category) }
        let matches = text.isEmpty ? [] : model.search(text).metrics.filter { m in all.contains(m) || model.document.custom.contains { $0.id == m.id && $0.canBeTyped } }
        Stack {
            Screen {
                TextBox(prompt: "Search", text: $text, symbol: "magnifyingglass")
                if text.isEmpty {
                    let own = model.document.custom.filter(\.canBeTyped).map(\.metric)
                    if !own.isEmpty { list("Metrics you made", own) }
                    ListCard("Often added") {
                        if model.canAddSleep { ButtonRow("Sleep", symbol: "moon", tint: Tint.violet.colour, opens: true) { addsSleep = true } }
                        ForEach(Self.first) { row($0) }
                    }
                    ForEach(Metric.Category.allCases) { category in
                        let rest = all.filter { $0.category == category && !Self.first.contains($0) }
                        if !rest.isEmpty { list(category.rawValue, rest) }
                    }
                } else if matches.isEmpty { Paragraph("Nothing you can add by hand matches that.", 15, Theme.sub) } else { list("Matches", matches) }
            }
            .navigationTitle("Add a reading").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .sheet(item: $chosen) { AddReadingSheet(metric: $0) }
            .sheet(isPresented: $addsSleep) { AddSleepSheet() }
        }
    }
    private func list(_ title: String, _ metrics: [Metric]) -> some View { ListCard(title) { ForEach(metrics) { row($0) } } }
    private func row(_ metric: Metric) -> some View { ButtonRow(model.document.name(metric), symbol: metric.symbol, tint: model.tint(metric.id), opens: true) { chosen = metric } }
}
