import AppState
import HealthCore
import SwiftUI

struct CheckMark: View {
    let isOn: Bool
    var body: some View {
        Image(systemName: isOn ? "checkmark.circle.fill" : "circle").type(24, .regular, isOn ? Tint.teal.colour : Theme.faint).accessibilityHidden(true)
    }
}

extension View {
    /// A toolbar button that takes back the last change to the layout.
    func undoButton() -> some View { modifier(UndoButton()) }
}
private struct UndoButton: ViewModifier {
    @Environment(AppModel.self) private var model
    func body(content: Content) -> some View {
        content.toolbar { ToolbarItem(placement: .cancellationAction) { Button("Undo") { model.undo() }.disabled(!model.canUndo).accessibilityHint(model.undoName ?? "") } }
    }
}

// MARK: Tabs

struct EditTabsScreen: View {
    @Environment(AppModel.self) private var model
    @State private var editing: EditMode = .active
    @State private var renames: TabPage?
    @State private var deletes: TabPage?
    @State private var isAdding = false

    var body: some View {
        let document = model.document
        List {
            Section {
                ForEach(document.pinned) { page in row(page, isPinned: true) }
                    .onMove { from, to in
                        guard let start = from.first else { return }
                        model.change("Move a tab") { $0.movePinned(from: start, to: to > start ? to - 1 : to) }
                    }
                if document.showsHealthAgeTab { healthAgeRow(isPinned: true).moveDisabled(true) }
                HStack { Image(systemName: "square.grid.2x2").foregroundStyle(Theme.sub).fixedSize().frame(minWidth: 26); Text("Browse"); Spacer(); Image(systemName: "lock").foregroundStyle(Theme.faint).accessibilityLabel("Always last") }.moveDisabled(true)
            } header: { Text("In the tab bar, \(document.pinnedCount) of \(UserDocument.mostPinned)") } footer: {
                Text(document.pinnedCount == UserDocument.mostPinned ? "Drag to reorder. Unpin one to make room for another." : "Drag to reorder.")
            }
            Section("Unpinned, opened from Browse") {
                if document.settings.healthAge && !document.showsHealthAgeTab { healthAgeRow(isPinned: false) }
                ForEach(document.unpinned) { row($0, isPinned: false) }
                Button("New tab", systemImage: "plus") { isAdding = true }
            }
            Section { } footer: { Text("Touch and hold a tab to rename, duplicate or delete it. Deleting a tab never deletes readings.") }
        }
        .environment(\.editMode, $editing)
        .scrollContentBackground(.hidden).background(Theme.background.ignoresSafeArea())
        .navigationTitle("Edit tabs").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Undo") { model.undo() }.disabled(!model.canUndo) } }
        .sheet(item: $renames) { TabDetailsSheet(id: $0.id) }
        .sheet(isPresented: $isAdding) { NewTabSheet() }
        .confirmationDialog("Delete \(deletes?.name ?? "")?", isPresented: Binding(get: { deletes != nil }, set: { if !$0 { deletes = nil } }), titleVisibility: .visible, presenting: deletes) { page in
            Button("Delete tab", role: .destructive) { model.change("Delete \(page.name)") { $0.delete(page.id) } }
        } message: { _ in Text("Your readings are not affected.") }
    }

    private func healthAgeRow(isPinned: Bool) -> some View {
        Button {
            model.change(isPinned ? "Unpin Health Age" : "Pin Health Age") { $0.setHealthAgePinned(!isPinned) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isPinned ? "minus.circle.fill" : "plus.circle.fill")
                    .font(.title3).foregroundStyle(isPinned ? Theme.warning : Tint.teal.colour).frame(minWidth: 32, minHeight: 44)
                Image(systemName: Score.healthAge.symbol).foregroundStyle(Tint.teal.colour).fixedSize().frame(minWidth: 26)
                Text("Health Age")
            }
        }
        .buttonStyle(.plain).disabled(!isPinned && model.document.pinnedCount >= UserDocument.mostPinned)
        .accessibilityLabel(isPinned ? "Unpin Health Age" : "Pin Health Age")
    }

    private func row(_ page: TabPage, isPinned: Bool) -> some View {
        HStack(spacing: 12) {
            Button {
                model.change(isPinned ? "Unpin \(page.name)" : "Pin \(page.name)") { if isPinned { $0.unpin(page.id) } else { $0.pin(page.id) } }
            } label: {
                Image(systemName: isPinned ? "minus.circle.fill" : "plus.circle.fill").font(.title3).foregroundStyle(isPinned ? Theme.warning : Tint.teal.colour).frame(minWidth: 32, minHeight: 44)
            }
            .buttonStyle(.plain).disabled(!isPinned && model.document.pinnedCount >= UserDocument.mostPinned).accessibilityLabel(isPinned ? "Unpin \(page.name)" : "Pin \(page.name)")
            Image(systemName: page.symbol).foregroundStyle(page.colour.colour).fixedSize().frame(minWidth: 26).accessibilityHidden(true)
            VStack(alignment: .leading) { Text(page.name); Text(cardCount(page)).font(.footnote).foregroundStyle(Theme.sub) }
        }
        .contextMenu {
            Button("Rename, icon and colour", systemImage: "pencil") { renames = page }
            Button("Duplicate", systemImage: "plus.square.on.square") { model.change("Duplicate \(page.name)") { $0.duplicate(page.id) } }
            Button("Delete", systemImage: "trash", role: .destructive) { deletes = page }
        }
        .accessibilityAction(named: "Rename") { renames = page }
        .accessibilityAction(named: "Duplicate") { model.change("Duplicate \(page.name)") { $0.duplicate(page.id) } }
        .accessibilityAction(named: "Delete") { deletes = page }
    }
}

/// Name, icon and colour, shared by a new tab and an existing one.
struct TabLook: View {
    @Binding var name: String
    @Binding var symbol: String
    @Binding var colour: Tint
    static let symbols: [(name: String, spoken: String)] = [("sun.max", "Sun"), ("moon", "Moon"), ("heart", "Heart"), ("scalemass", "Scale"), ("figure.run", "Running"), ("waveform.path.ecg", "Pulse"),
        ("lungs", "Lungs"), ("bolt", "Bolt"), ("drop", "Drop"), ("fork.knife", "Food"), ("figure.walk", "Walking"), ("brain.head.profile", "Mind"),
        ("dumbbell", "Weights"), ("bed.double", "Bed"), ("pills", "Medicine"), ("leaf", "Leaf"), ("flag", "Flag"), ("star", "Star")]
    var body: some View {
        Captioned("Name") { TextBox(prompt: "Name", text: $name) }
        Captioned("Icon") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                ForEach(Self.symbols, id: \.name) { item in
                    let isOn = item.name == symbol
                    Button { symbol = item.name } label: {
                        Image(systemName: item.name).font(.system(size: 22, weight: .medium)).foregroundStyle(isOn ? colour.colour : Theme.text).frame(maxWidth: .infinity, minHeight: 52)
                            .background(isOn ? Theme.raised : Theme.card, in: .rect(cornerRadius: 14)).overlay { if isOn { RoundedRectangle(cornerRadius: 14).strokeBorder(colour.colour, lineWidth: 2) } }
                    }
                    .buttonStyle(Pressed()).accessibilityLabel(item.spoken).accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
        Captioned("Colour") { TintPicker(selection: Binding(get: { colour }, set: { colour = $0 ?? colour })) }
    }
}

struct TintPicker: View {
    @Binding var selection: Tint?
    var allowsDefault = false
    var body: some View {
        HStack(spacing: 14) {
            ForEach(Tint.allCases) { tint in
                let isOn = tint == selection
                Button { selection = isOn && allowsDefault ? nil : tint } label: {
                    Circle().fill(tint.colour).frame(width: 44, height: 44).overlay { if isOn { Circle().strokeBorder(Theme.text, lineWidth: 3); Image(systemName: "checkmark").font(.headline).foregroundStyle(Theme.onAccent) } }
                }
                .buttonStyle(Pressed()).accessibilityLabel(tint.name).accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(.vertical, 2)
    }
}

struct TabDetailsSheet: View {
    let id: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: TabPage?
    var body: some View {
        Stack {
            Screen {
                if let draft {
                    TabLook(name: Binding(get: { draft.name }, set: { self.draft?.name = $0 }), symbol: Binding(get: { draft.symbol }, set: { self.draft?.symbol = $0 }),
                            colour: Binding(get: { draft.colour }, set: { self.draft?.colour = $0 }))
                }
            }
            .navigationTitle("Tab").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if let draft { model.change("Change \(draft.name)") { $0.edit(id) { $0.name = draft.name.trimmingCharacters(in: .whitespaces); $0.symbol = draft.symbol; $0.colour = draft.colour } } }
                        dismiss()
                    }
                    .disabled(draft?.name.trimmingCharacters(in: .whitespaces).isEmpty ?? true)
                }
            }
        }
        .onAppear { draft = model.document.tab(id) }
    }
}

struct NewTabSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var symbol = "sun.max"
    @State private var colour = Tint.teal
    @State private var start: Start = .blank
    @State private var picks = false
    @State private var made: UUID?
    private enum Start: Hashable { case blank, template(Int), copy(UUID) }

    var body: some View {
        Stack {
            Screen(gap: 20) {
                TabLook(name: $name, symbol: $symbol, colour: $colour)
                ListCard("Start from", note: "Templates can be changed completely.") {
                    choice("Blank tab", nil, "plus", Tint.teal, .blank)
                    ForEach(Array(TabPage.templates.enumerated()), id: \.offset) { i, item in choice(item.tab.name, item.about, item.tab.symbol, item.tab.colour, .template(i)) }
                }
                ListCard("Or copy one of yours") { ForEach(model.document.tabs) { choice($0.name, cardCount($0), $0.symbol, $0.colour, .copy($0.id)) } }
            }
            .navigationTitle("New tab").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(start == .blank ? "Next" : "Add") { create() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
            .sheet(isPresented: $picks, onDismiss: { dismiss() }) { if let made { PickMetricsSheet(tab: made) } }
        }
    }
    private func choice(_ title: String, _ detail: String?, _ symbol: String, _ tint: Tint, _ value: Start) -> some View {
        Button {
            start = value
            if name.isEmpty, value != .blank { name = title; self.symbol = symbol; colour = tint }
        } label: { Row(title, detail, symbol: symbol, tint: tint.colour) { CheckMark(isOn: start == value) } }
            .buttonStyle(.plain).accessibilityAddTraits(start == value ? .isSelected : [])
    }
    private func create() {
        guard made == nil else { return }
        let cards: [Card] = switch start {
        case .blank: []
        case .template(let i): TabPage.templates[i].tab.copy(named: name).cards
        case .copy(let id): model.document.tab(id)?.copy(named: name).cards ?? []
        }
        model.change("Add \(name)") { document in
            let id = document.addTab(name: name.trimmingCharacters(in: .whitespaces), symbol: symbol, colour: colour, cards: cards)
            document.pin(id)
            made = id
        }
        if start == .blank { picks = true } else { dismiss() }
    }
}

struct TemplateSheet: View {
    let id: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Stack {
            Screen {
                ListCard(note: "The cards are added to this tab. You can change them all.") {
                    ForEach(Array(TabPage.templates.enumerated()), id: \.offset) { _, item in
                        ButtonRow(item.tab.name, item.about, symbol: item.tab.symbol, tint: item.tab.colour.colour, opens: true) {
                            model.change("Use a template") { $0.edit(id) { $0.cards += item.tab.copy(named: "").cards } }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Templates").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

struct PickMetricsSheet: View {
    let tab: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var chosen: [Card.Content] = []
    @State private var text = ""
    @State private var category: Metric.Category?

    var body: some View {
        let present = Set(model.document.tab(tab)?.cards.map(\.content) ?? [])
        Stack {
            Screen(gap: 16) {
                TextBox(prompt: "Search all metrics", text: $text, symbol: "magnifyingglass")
                if text.isEmpty {
                    Chips(options: [(nil, "All")] + categories.map { (Optional($0), $0.rawValue) }, selected: Optional(category)) { category = $0 }
                    if category == nil { scores(present); special(present) }
                    ForEach(categories.filter { category == nil || category == $0 }) { group in
                        let all = Metric.all.filter { $0.category == group && $0 != .diastolic }
                        let known = all.filter { model.latest($0.id) != nil }, rest = all.filter { model.latest($0.id) == nil }
                        if !known.isEmpty { ListCard(group.rawValue) { ForEach(known) { row($0, present) } } }
                        if category != nil, !rest.isEmpty { ListCard("No readings yet") { ForEach(rest) { row($0, present) } } }
                    }
                    let own = model.document.custom.map(\.metric)
                    if category == nil, !own.isEmpty { ListCard("Metrics you made") { ForEach(own) { row($0, present) } } }
                } else {
                    let found = model.search(text).metrics
                    if found.isEmpty { Paragraph("No matches", 15, Theme.sub) } else { ListCard { ForEach(found) { row($0, present) } } }
                }
            }
            .navigationTitle("Choose metrics").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(chosen.isEmpty ? "Add" : "Add \(chosen.count)", action: add).disabled(chosen.isEmpty) }
            }
        }
    }
    private var categories: [Metric.Category] { Metric.Category.allCases.filter { !model.document.settings.hiddenCategories.contains($0) } }

    private func scores(_ present: Set<Card.Content>) -> some View {
        ListCard("Scores") { ForEach(Score.allCases.filter(model.document.settings.isOn)) { score in pick(score.name, nil, score.symbol, score.tint.colour, .score(score), present) } }
    }
    private func special(_ present: Set<Card.Content>) -> some View {
        ListCard("Special cards") {
            pick("What changed", "The main changes across this tab", "arrow.up.arrow.down", Tint.teal.colour, .whatChanged, present)
            pick("Sleep stages", "Deep, core, REM and time awake", "moon.zzz", Tint.violet.colour, .sleepStages, present)
            pick("Workouts", "The latest three", "figure.run", Tint.lime.colour, .workouts, present)
            pick("Strength days", "Counted each week", "dumbbell", Tint.lime.colour, .strength, present)
            pick("Rhythm notices", "Heart notices from Apple Health", "bell", Tint.coral.colour, .heartNotices, present)
        }
    }
    private func row(_ metric: Metric, _ present: Set<Card.Content>) -> some View {
        let latest = model.latest(metric.id)
        return pick(model.document.name(metric), latest.map { "\($0.parts.text), \($0.when.lowercased())" } ?? "No data available, or access is off", metric.symbol, latest == nil ? Theme.faint : model.tint(metric.id), .metric(metric.id), present)
    }
    private func pick(_ title: String, _ detail: String?, _ symbol: String, _ tint: Color, _ content: Card.Content, _ present: Set<Card.Content>) -> some View {
        let isThere = present.contains(content), isOn = isThere || chosen.contains(content)
        return Button { if let i = chosen.firstIndex(of: content) { chosen.remove(at: i) } else { chosen.append(content) } } label: {
            Row(title, isThere ? "Already in this tab" : detail, symbol: symbol, tint: tint) { CheckMark(isOn: isOn) }.opacity(isThere ? 0.6 : 1)
        }
        .buttonStyle(.plain).disabled(isThere).accessibilityAddTraits(isOn ? .isSelected : [])
    }
    private func add() {
        model.change(chosen.count == 1 ? "Add a card" : "Add \(chosen.count) cards") { document in
            document.edit(tab) { page in
                for content in chosen {
                    switch content {
                    case .whatChanged, .workouts, .sleepStages: page.cards.append(Card(content, .number, .full))
                    case .score, .strength, .heartNotices: page.cards.append(Card(content, .number))
                    default: page.cards.append(Card(content))
                    }
                }
            }
        }
        dismiss()
    }
}

// MARK: Cards

extension AppModel {
    func title(_ card: Card) -> String {
        switch card.content {
        case .metric(let id): name(id)
        case .score(let score): score.name
        case .sleepStages: "Sleep stages"
        case .compare(let a, let b): "\(shortName(a)) with \(shortName(b))"
        case .workouts: "Workouts"
        case .strength: "Strength days"
        case .heartNotices: "Rhythm notices"
        case .whatChanged: "What changed"
        }
    }
    func symbol(_ card: Card) -> String {
        switch card.content {
        case .metric(let id): metric(id)?.symbol ?? "questionmark"
        case .score(let score): score.symbol
        case .sleepStages: "moon.zzz"
        case .compare: "chart.xyaxis.line"
        case .workouts: "figure.run"
        case .strength: "dumbbell"
        case .heartNotices: "bell"
        case .whatChanged: "arrow.up.arrow.down"
        }
    }
}

/// Drag to move, tap for size and type.
struct ArrangeSheet: View {
    let id: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var options: Card?
    @State private var isAdding = false
    @State private var removed: String?
    @State private var over: UUID?

    var body: some View {
        if let page = model.document.tab(id) {
            Stack {
                Screen(gap: 18) {
                    Text("Drag to move. Tap for size and type.").type(15, .regular, Theme.sub).frame(maxWidth: .infinity)
                    SampleLabel()
                    ForEach(Card.rows(page.cards), id: \.first?.id) { row in
                        HStack(spacing: 10) { ForEach(row) { tile($0, page) }; if row.count == 1, row[0].size == .half { Color.clear.frame(maxWidth: .infinity) } }.fixedSize(horizontal: false, vertical: true)
                    }
                    Button { isAdding = true } label: {
                        Label("Add a card", systemImage: "plus").type(16, .semibold, Tint.teal.colour).frame(maxWidth: .infinity, minHeight: 84)
                            .overlay { RoundedRectangle(cornerRadius: Theme.radius).strokeBorder(Theme.faint, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])) }.contentShape(.rect)
                    }
                    .buttonStyle(Pressed())
                }
                .animation(still ? nil : .spring(response: 0.35, dampingFraction: 1), value: page.cards)
                .safeAreaInset(edge: .bottom) {
                    if let removed {
                        HStack { Text("\(removed) removed").type(15, .medium); Spacer(); Button("Undo") { model.undo(); self.removed = nil }.type(15, .semibold, Tint.teal.colour).frame(minWidth: 60, minHeight: 44) }
                            .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 3).floating(in: .capsule).padding(.horizontal, Theme.margin).padding(.bottom, 6)
                    }
                }
                .navigationTitle("Edit \(page.name)").navigationBarTitleDisplayMode(.inline)
                .undoButton()
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
                .sheet(item: $options) { CardOptionsSheet(tab: id, id: $0.id) }
                .sheet(isPresented: $isAdding) { PickMetricsSheet(tab: id) }
            }
        }
    }

    private func tile(_ card: Card, _ page: TabPage) -> some View {
        let name = model.title(card), i = page.cards.firstIndex { $0.id == card.id } ?? 0
        return Button { options = card } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 6) {
                    Image(systemName: model.symbol(card)).type(15, .medium, tint(card)).accessibilityHidden(true)
                    Text(name).type(14, .semibold, Theme.sub).lineLimit(2).multilineTextAlignment(.leading)
                    Spacer()
                    Image(systemName: "line.3.horizontal").type(16, .medium, Theme.faint).accessibilityHidden(true)
                }
                if case .metric(let id) = card.content, let latest = model.latest(id) { BigValue(parts: latest.parts, size: 24) }
                Spacer(minLength: 0)
                Text("\(card.size.rawValue), \(kind(card))").type(12, .regular, Theme.sub)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).card(15)
            .overlay { if over == card.id { RoundedRectangle(cornerRadius: Theme.radius).strokeBorder(Tint.teal.colour, lineWidth: 2) } }
        }
        .buttonStyle(Pressed())
        .overlay(alignment: .topLeading) {
            Button { remove(card, name) } label: {
                Image(systemName: "minus.circle.fill").font(.system(size: 25)).symbolRenderingMode(.palette).foregroundStyle(.white, Theme.warning).frame(width: 44, height: 44).contentShape(.circle)
            }
            .buttonStyle(.plain).offset(x: -16, y: -18).accessibilityLabel("Remove \(name)")
        }
        .draggable(card.id.uuidString)
        .dropDestination(for: String.self) { items, _ in
            guard let moving = items.first.flatMap(UUID.init(uuidString:)), let from = page.cards.firstIndex(where: { $0.id == moving }) else { return false }
            model.change("Move a card") { $0.moveCard(in: id, from: from, to: i) }
            return true
        } isTargeted: { over = $0 ? card.id : over == card.id ? nil : over }
        .sensoryFeedback(.impact, trigger: page.cards.map(\.id))
        .accessibilityAction(named: "Move earlier") { if i > 0 { model.change("Move a card") { $0.moveCard(in: id, from: i, to: i - 1) } } }
        .accessibilityAction(named: "Move later") { if i + 1 < page.cards.count { model.change("Move a card") { $0.moveCard(in: id, from: i, to: i + 1) } } }
        .accessibilityHint("Opens size and type")
    }
    private func kind(_ card: Card) -> String { if case .metric = card.content { card.look.rawValue.lowercased() } else { "fixed layout" } }
    private func tint(_ card: Card) -> Color {
        switch card.content {
        case .metric(let id): model.tint(id, card: card)
        case .score(let score): (card.tint ?? score.tint).colour
        case .sleepStages: Tint.violet.colour
        case .workouts, .strength: Tint.lime.colour
        case .heartNotices: Tint.coral.colour
        case .compare, .whatChanged: Tint.teal.colour
        }
    }
    private func remove(_ card: Card, _ name: String) {
        model.change("Remove \(name)") { $0.edit(id) { $0.cards.removeAll { $0.id == card.id } } }
        removed = name
        AccessibilityNotification.Announcement("\(name) removed").post()
        Task { try? await Task.sleep(for: .seconds(6)); if removed == name { removed = nil } }
    }
}

struct CardOptionsSheet: View {
    let tab: UUID
    let id: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var compares = false

    var body: some View {
        if let card = model.document.tab(tab)?.cards.first(where: { $0.id == id }), let page = model.document.tab(tab) {
            Stack {
                Screen {
                    SampleLabel()
                    if case .metric(let metric) = card.content {
                        Captioned("Card type") {
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) { ForEach(Card.Look.allCases, id: \.self) { look($0, card, metric) } }
                        }
                    }
                    if card.content != .whatChanged, card.content != .workouts, card.content != .sleepStages {
                        Captioned("Size") { Segments("Size", Card.Size.allCases, selection: Binding(get: { card.size }, set: { new in edit("Change size") { $0.size = new } })) }
                    }
                    if hasColour(card) { Captioned("Colour on this card") { TintPicker(selection: Binding(get: { card.tint }, set: { new in edit("Change colour") { $0.tint = new } }), allowsDefault: true) } }
                    ListCard {
                        if case .metric(let metric) = card.content {
                            SwitchRow("Show status", symbol: "checkmark.circle", isOn: Binding(get: { card.showsStatus }, set: { new in edit("Show status") { $0.showsStatus = new } }))
                            NavigationLink { CustomiseScreen(id: metric) } label: { Row("Customise this metric", "Changes it in every tab", symbol: "slider.horizontal.3") { Chevron() } }.buttonStyle(.plain)
                        }
                        Menu {
                            ForEach(model.document.tabs.filter { $0.id != tab }) { other in
                                Button(other.name, systemImage: other.symbol) { var copy = card; copy.id = UUID(); model.change("Copy to \(other.name)") { $0.edit(other.id) { $0.cards.append(copy) } }; dismiss() }
                            }
                        } label: { Row("Copy to another tab", symbol: "square.on.square") { Chevron() } }.buttonStyle(.plain)
                    }
                    WideButton(title: "Remove from \(page.name)", symbol: "minus", kind: .bad) { model.change("Remove \(model.title(card))") { $0.edit(tab) { $0.cards.removeAll { $0.id == id } } }; dismiss() }
                }
                .navigationTitle("\(model.title(card)) card").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
                .sheet(isPresented: $compares) {
                    if case .metric(let a) = card.content { ChooseMetricSheet(title: "Compare with", leavingOut: a) { b in edit("Compare two metrics") { $0.content = .compare(a, b); $0.size = .full; $0.look = .comparison } } }
                }
            }
            .presentationDragIndicator(.visible)
        }
    }
    private func hasColour(_ card: Card) -> Bool { switch card.content { case .metric, .score: true; default: false } }
    private func edit(_ name: String, _ change: @escaping (inout Card) -> Void) {
        model.change(name) { $0.edit(tab) { page in if let i = page.cards.firstIndex(where: { $0.id == id }) { change(&page.cards[i]) } } }
    }

    private func look(_ look: Card.Look, _ card: Card, _ metric: MetricID) -> some View {
        let isOn = card.look == look
        return Button { if look == .comparison { compares = true } else { edit("Change card type") { $0.look = look } } } label: {
            VStack(spacing: 8) {
                preview(look, metric, card).frame(maxWidth: .infinity, maxHeight: .infinity)
                Text(look.rawValue).type(13, .semibold)
            }
            .padding(.horizontal, 8).padding(.vertical, 10).frame(minHeight: 104).background(Theme.card, in: .rect(cornerRadius: 18))
            .overlay { if isOn { RoundedRectangle(cornerRadius: 18).strokeBorder(Tint.teal.colour, lineWidth: 2) } }
        }
        .buttonStyle(Pressed()).accessibilityLabel(look.rawValue).accessibilityAddTraits(isOn ? .isSelected : [])
    }
    @ViewBuilder private func preview(_ look: Card.Look, _ id: MetricID, _ card: Card) -> some View {
        let tint = model.tint(id, card: card), values = model.series(id)?.window(endingOn: model.today, days: 14) ?? []
        switch look {
        case .number: Text(model.latest(id)?.parts.number ?? "0").type(24, .bold).lineLimit(1).minimumScaleFactor(0.5)
        case .sparkline: Sparkline(values: values, tint: tint)
        case .chart: Sparkline(values: model.series(id)?.window(endingOn: model.today, days: 30) ?? [], tint: tint, height: 44)
        case .rangeBar: RangeBar(value: 6, band: GuidelineBand(low: 4, high: 8), tint: tint)
        case .goalRing: Meter(value: 0.7, tint: tint)
        case .comparison: VStack(spacing: 2) { Sparkline(values: values, tint: tint, height: 20); Sparkline(values: values.reversed(), tint: Theme.sub, height: 20) }
        }
    }
}

struct ChooseMetricSheet: View {
    let title: String
    var leavingOut: MetricID?
    var only: (Metric) -> Bool = { _ in true }
    let choose: (MetricID) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    var body: some View {
        let all = (text.isEmpty ? (Metric.all + model.document.custom.map(\.metric)).filter { model.latest($0.id) != nil } : model.search(text).metrics).filter { $0.id != leavingOut && only($0) }
        Stack {
            Screen {
                TextBox(prompt: "Search all metrics", text: $text, symbol: "magnifyingglass")
                if all.isEmpty { Paragraph("No matches", 15, Theme.sub) } else {
                    ListCard { ForEach(all) { metric in ButtonRow(model.document.name(metric), metric.category.rawValue, symbol: metric.symbol, tint: model.tint(metric.id)) { choose(metric.id); dismiss() } } }
                }
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

// MARK: One metric everywhere

struct CustomiseScreen: View {
    let id: MetricID
    @Environment(AppModel.self) private var model
    @State private var name = ""
    @State private var goal: NumberEntry?
    @State private var setsGoal = false

    var body: some View {
        if let metric = model.metric(id) {
            let style = model.document.style(id), format = model.format(metric)
            Screen {
                ListCard("Look") {
                    HStack { Text("Display name").type(16, .medium); Spacer(); TextField(metric.name, text: $name).multilineTextAlignment(.trailing).type(16, .regular, Theme.sub).submitLabel(.done).onSubmit(saveName) }.frame(minHeight: 50)
                    if format.unitChoices.count > 1 {
                        ChoiceRow(title: "Unit", options: format.unitChoices.map { ($0, $0) }, selection: Binding(get: { format.unitName }, set: { new in edit("Change unit") { $0.unit = new } }))
                    }
                    if format.entryUnit != "min" || format.unitName == "Hours" {
                        ChoiceRow(title: "Rounding", options: [(nil, "Automatic"), (Optional(0), "Whole numbers"), (Optional(1), "One decimal"), (Optional(2), "Two decimals")], selection: Binding(get: { style.decimals }, set: { new in edit("Change rounding") { $0.decimals = new } }))
                    }
                    ChoiceRow(title: "Chart type", options: MetricStyle.ChartLook.allCases.map { ($0, $0.rawValue) }, selection: Binding(get: { model.look(metric) }, set: { new in edit("Change chart type") { $0.chart = new } }))
                    ChoiceRow(title: "Default timeframe", options: Timeframe.allCases.map { ($0, $0.name) }, selection: Binding(get: { style.timeframe ?? .month }, set: { new in edit("Change timeframe") { $0.timeframe = new } }))
                }
                Captioned("Colour") { TintPicker(selection: Binding(get: { style.tint }, set: { new in edit("Change colour") { $0.tint = new } }), allowsDefault: true) }
                ListCard("Goal", note: "Your own aim. It never changes the guideline.") {
                    ButtonRow(style.goal.map { "\($0.direction.rawValue) \(format.text($0.value))" } ?? "Set a goal", symbol: "flag", opens: true) { setsGoal = true }
                    if style.goal != nil { ButtonRow("Remove goal", symbol: "minus.circle") { edit("Remove goal") { $0.goal = nil } } }
                }
                ListCard("Trends", note: "On Standard, a metric that has not changed still gets a false early sign about 6% of the time.") {
                    ChoiceRow(title: "Sensitivity", options: [(nil, "Use the app setting")] + Sensitivity.allCases.map { (Optional($0), $0.name) }, selection: Binding(get: { style.sensitivity }, set: { new in edit("Change sensitivity") { $0.sensitivity = new } }))
                }
                ListCard("Alerts", note: "iOS decides when an app may check in the background. If it does not, alerts appear when you open the app.\(model.document.settings.alerts ? "" : " Alerts are off in Settings.")") {
                    SwitchRow("Likely or established change", isOn: Binding(get: { style.alertOnTrend ?? false }, set: { new in edit("Change alerts") { $0.alertOnTrend = new } }))
                    if model.guideline(id)?.band != nil {
                        SwitchRow("Outside guideline 5 \(metric.isNightly ? "nights" : "days") in a row", isOn: Binding(get: { style.alertOutsideGuideline ?? false }, set: { new in edit("Change alerts") { $0.alertOutsideGuideline = new } }))
                    }
                }
                ListCard { ButtonRow("Reset to defaults", titleColour: Theme.warning) { name = ""; model.change("Reset \(metric.name)") { $0.styles[id] = nil } } }
            }
            .navigationTitle("Customise \(model.name(id).lowercasedFirst)").navigationBarTitleDisplayMode(.inline)
            .onAppear { name = style.name ?? "" }
            .onDisappear(perform: saveName)
            .sheet(isPresented: $setsGoal) { GoalSheet(metric: metric) }
        }
    }
    private func saveName() {
        let new = name.trimmingCharacters(in: .whitespaces)
        if (model.document.style(id).name ?? "") != new { edit("Rename") { $0.name = new.isEmpty ? nil : new } }
    }
    private func edit(_ name: String, _ change: (inout MetricStyle) -> Void) { model.change(name) { document in var style = document.style(id); change(&style); document.styles[id] = style } }
}

struct GoalSheet: View {
    let metric: Metric
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var entry: NumberEntry?
    @State private var direction = Goal.Direction.atLeast
    @State private var clock = Date(timeIntervalSince1970: 22.5 * 3600)
    var body: some View {
        let format = model.format(metric)
        Stack {
            Screen {
                Segments("Direction", Goal.Direction.allCases, selection: $direction)
                if metric.isClockTime {
                    DatePicker("Time", selection: $clock, displayedComponents: .hourAndMinute).datePickerStyle(.wheel).labelsHidden().environment(\.timeZone, .gmt).frame(maxWidth: .infinity)
                    Paragraph(direction == .atMost ? "At most means no later than this." : "At least means no earlier than this.", 14, Theme.sub)
                } else if let entry {
                    EntryDisplay(entry: entry, unit: format.entryUnit)
                    if format.entryUnit == "min", let value = entry.value { Text(format.text(value)).type(15, .regular, Theme.sub).frame(maxWidth: .infinity) }
                    Keypad(entry: Binding(get: { entry }, set: { self.entry = $0 }))
                }
            }
            .navigationTitle("\(model.name(metric.id)) goal").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(!metric.isClockTime && entry?.value == nil) }
            }
        }
        .onAppear {
            if entry == nil { entry = NumberEntry(decimals: format.entryDecimals) }
            if let goal = model.document.style(metric.id).goal {
                direction = goal.direction
                if metric.isClockTime { clock = Date(timeIntervalSince1970: (goal.value < 0 ? goal.value + 1440 : goal.value) * 60) }
            }
        }
    }
    private func save() {
        // Bedtimes before noon belong to the night that began the evening before, as they are stored.
        let minutes = (clock.timeIntervalSince1970 / 60).truncatingRemainder(dividingBy: 1440)
        let value = metric.isClockTime ? (metric == .bedtime && minutes >= 720 ? minutes - 1440 : minutes) : entry?.value.map(model.format(metric).stored)
        if let value { model.change("Set a goal") { document in var style = document.style(metric.id); style.goal = Goal(value, direction); document.styles[metric.id] = style } }
        dismiss()
    }
}

// MARK: Metrics the owner makes

struct CustomMetricsScreen: View {
    @Environment(AppModel.self) private var model
    @State private var editing: CustomMetric?
    @State private var isNew = false
    @State private var deletes: CustomMetric?
    var body: some View {
        Screen {
            if model.document.custom.isEmpty { EmptyNote(symbol: "function", title: "No metrics of your own yet", text: "Track anything Apple Health does not, or combine metrics with a formula.") } else {
                ListCard {
                    ForEach(model.document.custom) { item in
                        NavigationLink(value: Route.metric(item.id, tab: nil)) { Row(item.name, item.formula == nil ? "Typed in" : "Formula", symbol: "function", tint: Tint.teal.colour) { Chevron(value: model.latest(item.id)?.parts.text) } }
                            .buttonStyle(.plain)
                            .contextMenu { Button("Change", systemImage: "pencil") { editing = item }; Button("Delete", systemImage: "trash", role: .destructive) { deletes = item } }
                            .accessibilityAction(named: "Change") { editing = item }.accessibilityAction(named: "Delete") { deletes = item }
                    }
                }
                Paragraph("Touch and hold one to change or delete it.", 13, Theme.sub)
            }
            WideButton(title: "New metric", symbol: "plus", kind: .soft) { isNew = true }
        }
        .navigationTitle("Metrics you made").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { CustomMetricSheet(existing: $0) }
        .sheet(isPresented: $isNew) { CustomMetricSheet(existing: nil) }
        .confirmationDialog("Delete \(deletes?.name ?? "")?", isPresented: Binding(get: { deletes != nil }, set: { if !$0 { deletes = nil } }), titleVisibility: .visible, presenting: deletes) { item in
            Button("Delete metric", role: .destructive) { model.change("Delete \(item.name)") { $0.deleteCustom(item.id) } }
        } message: { _ in Text("Its cards go too. Undo brings them back.") }
    }
}

struct CustomMetricSheet: View {
    let existing: CustomMetric?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    private enum Way: String, CaseIterable { case typed = "Type in values", formula = "Formula" }
    @State private var way = Way.typed
    @State private var name = ""
    @State private var unit = ""
    @State private var decimals = 0
    @State private var adds = true
    @State private var printedRange = ""
    @State private var tokens: [FormulaToken] = []
    @State private var picks = false
    @State private var number = NumberEntry(decimals: 4)
    @State private var typesNumber = false

    private var formula: Formula? { Formula(tokens) }
    private var isReady: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && (way == .typed || (formula != nil && !(formula?.metrics.isEmpty ?? true))) }

    var body: some View {
        Stack {
            Screen {
                if existing == nil { Segments("Kind", Way.allCases, selection: $way) }
                Captioned("Name") { TextBox(prompt: "Such as Coffee", text: $name) }
                if way == .formula { builder }
                ListCard {
                    HStack { Text("Unit").type(16, .medium); Spacer(); TextField("None", text: $unit).multilineTextAlignment(.trailing).type(16, .regular, Theme.sub) }.frame(minHeight: 48)
                    ChoiceRow(title: "Decimals", options: [(0, "None"), (1, "One"), (2, "Two")], selection: $decimals)
                    if way == .typed { ChoiceRow(title: "Several in one day", options: [(true, "Add up"), (false, "Average")], selection: $adds) }
                    else { Row("If a day is missing") { Text("Leave blank").type(16, .regular, Theme.sub) } }
                }
                if way == .typed {
                    ListCard(note: "For a lab result, copy the range printed beside it. It is shown with the value and never used to judge it.") {
                        HStack { Text("Lab’s range").type(16, .medium); Spacer(); TextField("None", text: $printedRange).multilineTextAlignment(.trailing).type(16, .regular, Theme.sub) }.frame(minHeight: 48)
                    }
                }
                if way == .formula, let preview { VStack(alignment: .leading, spacing: 4) { Text("Preview, latest day").type(14, .semibold, Theme.sub); BigValue(parts: preview, size: 30) }.card() }
                Paragraph("Metrics you make have trends but never a health status, because no guideline exists for them.", 14, Theme.sub)
            }
            .navigationTitle(existing == nil ? "New metric" : "Change metric").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(!isReady) }
            }
            .sheet(isPresented: $picks) { ChooseMetricSheet(title: "Insert a metric", leavingOut: existing?.id, only: { m in !model.document.custom.contains { $0.id == m.id && !$0.canBeTyped } }) { tokens.append(.metric($0)) } }
            .sheet(isPresented: $typesNumber) {
                Stack {
                    Screen { EntryDisplay(entry: number, unit: ""); Keypad(entry: $number) }.navigationTitle("Number").navigationBarTitleDisplayMode(.inline)
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Insert") { if let value = number.value { tokens.append(.number(value)) }; number = NumberEntry(decimals: 4); typesNumber = false } } }
                }
                .presentationDetents([.large])
            }
        }
        .onAppear(perform: load)
    }

    private var builder: some View {
        Captioned("Formula") {
            VStack(alignment: .leading, spacing: 10) {
                Flow(spacing: 8) {
                    if tokens.isEmpty { Text("Insert a metric to begin").type(16, .regular, Theme.sub).frame(minHeight: 40) }
                    ForEach(Array(tokens.enumerated()), id: \.offset) { _, token in
                        switch token {
                        case .metric(let id): Text(model.shortName(id)).type(16, .semibold, model.tint(id)).padding(.horizontal, 14).frame(minHeight: 40).background(Theme.raised, in: .rect(cornerRadius: 12))
                        case .number(let n): Text(n.formatted()).type(16, .semibold).padding(.horizontal, 14).frame(minHeight: 40).background(Theme.raised, in: .rect(cornerRadius: 12))
                        default: Text(Self.sign(token)).type(22, .semibold, Theme.sub).frame(minHeight: 40)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).card().accessibilityElement(children: .combine)
                HStack(spacing: 8) {
                    ForEach(Array([FormulaToken.plus, .minus, .times, .divide, .open, .close].enumerated()), id: \.offset) { _, token in
                        Button { tokens.append(token) } label: { Text(Self.sign(token)).type(19, .semibold).frame(maxWidth: .infinity, minHeight: 46).background(Theme.raised, in: .rect(cornerRadius: 12)) }
                            .buttonStyle(Pressed()).accessibilityLabel(Self.spoken(token))
                    }
                }
                HStack(spacing: 8) {
                    WideButton(title: "Metric", symbol: "plus", kind: .soft) { picks = true }
                    WideButton(title: "Number", symbol: "plus", kind: .soft) { typesNumber = true }
                    Button { _ = tokens.popLast() } label: { Image(systemName: "delete.left").type(20, .medium).frame(width: 52, height: 52).background(Theme.raised, in: .circle) }.buttonStyle(Pressed()).disabled(tokens.isEmpty).accessibilityLabel("Delete last")
                }
                if !tokens.isEmpty, formula == nil { Text("Not finished yet. Check the signs and brackets.").type(14, .regular, Theme.caution) }
            }
        }
    }
    static func sign(_ token: FormulaToken) -> String { switch token { case .plus: "+"; case .minus: "−"; case .times: "×"; case .divide: "÷"; case .open: "("; case .close: ")"; default: "" } }
    static func spoken(_ token: FormulaToken) -> String { switch token { case .plus: "Plus"; case .minus: "Minus"; case .times: "Times"; case .divide: "Divided by"; case .open: "Open bracket"; case .close: "Close bracket"; default: "" } }

    private var preview: ValueFormat.Parts? {
        guard let formula else { return nil }
        let made = CustomMetric(id: "preview", name: name, unit: unit, decimals: decimals, kind: .formula(tokens))
        let inputs = Dictionary(uniqueKeysWithValues: formula.metrics.compactMap { id in model.series(id).map { (id, $0) } })
        return formula.series(for: made.id, inputs).last.map { ValueFormat(made.metric).parts($0.value) }
    }
    private func load() {
        guard let existing, name.isEmpty else { return }
        name = existing.name; unit = existing.unit; decimals = existing.decimals; printedRange = existing.printedRange ?? ""
        switch existing.kind { case .typed(let adds): way = .typed; self.adds = adds; case .formula(let found): way = .formula; tokens = found }
    }
    private func save() {
        let range = printedRange.trimmingCharacters(in: .whitespaces)
        let made = CustomMetric(id: existing?.id, name: name.trimmingCharacters(in: .whitespaces), unit: unit.trimmingCharacters(in: .whitespaces), decimals: decimals, kind: way == .typed ? .typed(adds: adds) : .formula(tokens), printedRange: way == .typed && !range.isEmpty ? range : nil)
        model.change(existing == nil ? "Add \(made.name)" : "Change \(made.name)") { document in
            if let i = document.custom.firstIndex(where: { $0.id == made.id }) { document.custom[i] = made } else { document.custom.append(made) }
        }
        dismiss()
    }
}
