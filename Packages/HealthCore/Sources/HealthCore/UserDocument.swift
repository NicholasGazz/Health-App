import Foundation

public enum Tint: String, Codable, Sendable, CaseIterable, Identifiable {
    case teal, violet, coral, amber, lime
    public var id: String { rawValue }
    public var name: String { rawValue.capitalized }
}

extension Metric.Category {
    /// The colour its metrics start with.
    public var tint: Tint {
        switch self {
        case .sleep, .hearing, .wellbeing: .violet
        case .heart, .symptoms, .cycle: .coral
        case .body, .nutrition: .amber
        case .activity, .mobility, .wheelchair: .lime
        case .respiratory, .vitals, .lab, .other: .teal
        }
    }
}

public enum Score: String, Codable, Sendable, CaseIterable, Identifiable {
    case healthAge, sleep, readiness
    public var id: String { rawValue }
    public var name: String { switch self { case .healthAge: "Health Age"; case .sleep: "Sleep score"; case .readiness: "Readiness" } }
    public var symbol: String { switch self { case .healthAge: "heart.text.square"; case .sleep: "moon"; case .readiness: "waveform.path.ecg" } }
    public var tint: Tint { self == .sleep ? .violet : .teal }
}

public struct Card: Hashable, Codable, Sendable, Identifiable {
    public enum Content: Hashable, Codable, Sendable {
        case metric(MetricID), score(Score), sleepStages, compare(MetricID, MetricID), workouts, strength, heartNotices, whatChanged
    }
    public enum Look: String, Codable, Sendable, CaseIterable {
        case number = "Number", sparkline = "Sparkline", chart = "Chart", rangeBar = "Range bar", goalRing = "Goal ring", comparison = "Comparison"
    }
    public enum Size: String, Codable, Sendable, CaseIterable { case half = "Half", full = "Full", tall = "Tall" }

    public var id: UUID
    public var content: Content
    public var look: Look
    public var size: Size
    public var showsStatus: Bool
    /// Overrides the metric's own colour on this card only.
    public var tint: Tint?

    public init(_ content: Content, _ look: Look = .sparkline, _ size: Size = .half, showsStatus: Bool = true, tint: Tint? = nil) {
        id = UUID(); self.content = content; self.look = look; self.size = size; self.showsStatus = showsStatus; self.tint = tint
    }

    public var metrics: [MetricID] {
        switch content {
        case .metric(let id): [id]
        case .compare(let a, let b): [a, b]
        case .sleepStages: [Metric.deepSleep.id, Metric.coreSleep.id, Metric.remSleep.id, Metric.timeAwake.id]
        case .score, .workouts, .strength, .heartNotices, .whatChanged: []
        }
    }
    /// Two half cards share a row. Order is kept, so a half card before a wide one stands alone.
    public static func rows(_ cards: [Card], single: Bool = false) -> [[Card]] {
        cards.reduce(into: []) { rows, card in
            if !single, card.size == .half, let last = rows.last, last.count == 1, last[0].size == .half { rows[rows.count - 1].append(card) } else { rows.append([card]) }
        }
    }
    public func isKnown(in document: UserDocument) -> Bool { metrics.allSatisfy { document.metric($0) != nil } }
}

public struct TabPage: Hashable, Codable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var symbol: String
    public var colour: Tint
    public var cards: [Card]
    public init(name: String, symbol: String, colour: Tint, cards: [Card]) {
        id = UUID(); self.name = name; self.symbol = symbol; self.colour = colour; self.cards = cards
    }
    /// In the order they appear, for the chips on a metric's own screen.
    public var metrics: [MetricID] {
        var seen = Set<MetricID>()
        return cards.flatMap(\.metrics).filter { seen.insert($0).inserted }
    }

    // MARK: Templates, as drawn on the approved canvas

    public static let templates: [(tab: TabPage, about: String)] = [
        (TabPage(name: "Today", symbol: "sun.max", colour: .teal, cards: [
            Card(.metric(Metric.sleep.id), .chart, .full), Card(.score(.readiness), .number), Card(.metric(Metric.restingHeartRate.id)),
            Card(.metric(Metric.steps.id), .goalRing), Card(.metric(Metric.weight.id)), Card(.metric(Metric.overnightHRV.id)),
            Card(.metric(Metric.respiratoryRate.id), .rangeBar)]), "Sleep, steps, weight and heart"),
        (TabPage(name: "Sleep", symbol: "moon", colour: .violet, cards: [
            Card(.metric(Metric.sleep.id), .chart, .full), Card(.score(.sleep), .number), Card(.metric(Metric.bedtime.id)),
            Card(.metric(Metric.timeAwake.id), .rangeBar), Card(.metric(Metric.overnightHRV.id)), Card(.sleepStages, .chart, .full),
            Card(.metric(Metric.respiratoryRate.id), .rangeBar), Card(.metric(Metric.wristTemperature.id)), Card(.whatChanged, .number, .full)]),
         "Duration, score, bedtime, HRV"),
        (TabPage(name: "Heart", symbol: "heart", colour: .coral, cards: [
            Card(.metric(Metric.restingHeartRate.id), .chart, .full),
            Card(.metric(Metric.allDayHRV.id)), Card(.metric(Metric.overnightHRV.id)), Card(.metric(Metric.walkingHeartRate.id)),
            Card(.metric(Metric.systolic.id), .rangeBar), Card(.metric(Metric.heartRateRecovery.id), .rangeBar),
            Card(.metric(Metric.cardioFitness.id), .rangeBar), Card(.heartNotices, .number, .full), Card(.whatChanged, .number, .full)]), "Pulse, all-day and overnight HRV, blood pressure"),
        (TabPage(name: "Weight", symbol: "scalemass", colour: .amber, cards: [
            Card(.metric(Metric.weight.id), .chart, .full), Card(.metric(Metric.bodyMassIndex.id), .rangeBar), Card(.metric(Metric.waist.id), .rangeBar),
            Card(.metric(Metric.bodyFat.id)), Card(.metric(Metric.activeEnergy.id)),
            Card(.compare(Metric.weight.id, Metric.activeEnergy.id), .comparison, .full), Card(.whatChanged, .number, .full)]), "Weight, waist, active energy"),
        (TabPage(name: "Fitness", symbol: "figure.run", colour: .lime, cards: [
            Card(.metric(Metric.steps.id), .chart, .full), Card(.metric(Metric.exercise.id), .goalRing), Card(.strength, .number),
            Card(.metric(Metric.cardioFitness.id), .rangeBar), Card(.metric(Metric.activeEnergy.id)), Card(.workouts, .number, .full),
            Card(.whatChanged, .number, .full)]), "Steps, workouts, cardio fitness"),
        (TabPage(name: "Recovery", symbol: "waveform.path.ecg", colour: .teal, cards: [
            Card(.score(.readiness), .chart, .full), Card(.score(.sleep), .number), Card(.metric(Metric.restingHeartRate.id)),
            Card(.metric(Metric.overnightHRV.id)), Card(.metric(Metric.respiratoryRate.id), .rangeBar), Card(.metric(Metric.wristTemperature.id)),
            Card(.metric(Metric.bloodOxygen.id), .rangeBar), Card(.whatChanged, .number, .full)]), "Readiness, HRV, breathing"),
    ]

    /// The same cards with their own identities.
    public func copy(named name: String) -> TabPage {
        TabPage(name: name, symbol: symbol, colour: colour, cards: cards.map { var card = $0; card.id = UUID(); return card })
    }
}

public struct Goal: Hashable, Codable, Sendable {
    public enum Direction: String, Codable, Sendable, CaseIterable { case atLeast = "At least", atMost = "At most" }
    /// In the metric's stored unit.
    public var value: Double
    public var direction: Direction
    public init(_ value: Double, _ direction: Direction) { self.value = value; self.direction = direction }
    public func isMet(_ v: Double) -> Bool { direction == .atLeast ? v >= value : v <= value }
    public func progress(_ v: Double) -> Double { value > 0 ? min(max(v / value, 0), 1) : 0 }
}

public enum Timeframe: String, Codable, Sendable, CaseIterable, Identifiable {
    case day = "D", week = "7D", month = "30D", quarter = "3M", half = "6M", year = "1Y", all = "All"
    public var id: String { rawValue }
    /// Nil for everything on record.
    public var days: Int? { switch self { case .day: 1; case .week: 7; case .month: 30; case .quarter: 90; case .half: 180; case .year: 365; case .all: nil } }
    public var name: String {
        switch self { case .day: "Day"; case .week: "7 days"; case .month: "30 days"; case .quarter: "3 months"; case .half: "6 months"; case .year: "1 year"; case .all: "All" }
    }
}

/// How the owner wants one metric shown. Nil means the default.
public struct MetricStyle: Hashable, Codable, Sendable {
    public enum ChartLook: String, Codable, Sendable, CaseIterable { case line = "Line", bars = "Bars", dots = "Dots" }
    public var name: String?
    public var unit: String?
    public var decimals: Int?
    public var tint: Tint?
    public var chart: ChartLook?
    public var timeframe: Timeframe?
    public var goal: Goal?
    public var sensitivity: Sensitivity?
    public var alertOnTrend: Bool?
    public var alertOutsideGuideline: Bool?
    public init(name: String? = nil, unit: String? = nil, decimals: Int? = nil, tint: Tint? = nil, chart: ChartLook? = nil, timeframe: Timeframe? = nil,
                goal: Goal? = nil, sensitivity: Sensitivity? = nil, alertOnTrend: Bool? = nil, alertOutsideGuideline: Bool? = nil) {
        self.name = name; self.unit = unit; self.decimals = decimals; self.tint = tint; self.chart = chart; self.timeframe = timeframe
        self.goal = goal; self.sensitivity = sensitivity; self.alertOnTrend = alertOnTrend; self.alertOutsideGuideline = alertOutsideGuideline
    }
}

public struct Note: Hashable, Codable, Sendable, Identifiable {
    public var id: UUID
    public var from: Day
    public var to: Day
    public var text: String
    public var tags: [String]
    /// Nil shows it on every chart.
    public var shownOn: Set<MetricID>?
    public init(from: Day, to: Day, text: String, tags: [String], shownOn: Set<MetricID>?) {
        id = UUID(); self.from = from; self.to = max(from, to); self.text = text; self.tags = tags; self.shownOn = shownOn
    }
    public func shows(on metric: MetricID, in days: ClosedRange<Day>) -> Bool {
        (shownOn?.contains(metric) ?? true) && from <= days.upperBound && to >= days.lowerBound
    }
    public static let firstTags = ["Illness", "Travel", "Alcohol", "Hard session", "Late night", "Stress"]
}

public struct AppSettings: Hashable, Codable, Sendable {
    public enum Density: String, Codable, Sendable, CaseIterable { case comfortable = "Comfortable", compact = "Compact" }
    public enum Rounding: String, Codable, Sendable, CaseIterable { case automatic = "Automatic", whole = "Whole numbers", oneDecimal = "One decimal" }
    public var accent = Tint.teal
    public var density = Density.comfortable
    public var rounding = Rounding.automatic
    /// Monday is 1 and Sunday is 7.
    public var weekStart = 1
    public var defaultTab: UUID?
    public var healthAge = true
    public var sleepScore = true
    public var readiness = true
    public var sensitivity = Sensitivity.standard
    public var hiddenCategories = Metric.Category.hiddenAtFirst
    public var preferredSources: [String] = []
    public var weeklyBackup = false
    public var alerts = false
    public var weeklyReport = false
    public var reminders: [Reminder] = []
    public init() {}

    public func isOn(_ score: Score) -> Bool { switch score { case .healthAge: healthAge; case .sleep: sleepScore; case .readiness: readiness } }

    // Settings added in a later version are missing from older backups, so each falls back to its default.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ value: inout T) { if let found = try? c.decodeIfPresent(T.self, forKey: key) { value = found } }
        read(.accent, &accent); read(.density, &density); read(.rounding, &rounding); read(.weekStart, &weekStart)
        defaultTab = try? c.decodeIfPresent(UUID.self, forKey: .defaultTab)
        read(.healthAge, &healthAge); read(.sleepScore, &sleepScore); read(.readiness, &readiness); read(.sensitivity, &sensitivity)
        read(.hiddenCategories, &hiddenCategories); read(.preferredSources, &preferredSources); read(.weeklyBackup, &weeklyBackup)
        read(.alerts, &alerts); read(.weeklyReport, &weeklyReport); read(.reminders, &reminders)
    }
}

public struct Reminder: Hashable, Codable, Sendable, Identifiable {
    public var id: UUID
    public var text: String
    /// Minutes after midnight.
    public var time: Int
    /// Monday is 1. Empty means every day.
    public var weekdays: Set<Int>
    public init(text: String, time: Int, weekdays: Set<Int> = []) { id = UUID(); self.text = text; self.time = time; self.weekdays = weekdays }
}

/// Everything the owner has arranged. Readings are kept elsewhere.
public struct UserDocument: Hashable, Codable, Sendable {
    public static let mostPinned = 4
    public var tabs: [TabPage]
    /// In tab bar order.
    public var pinnedIDs: [UUID]
    /// The score page has no editable cards. It sits just before Browse.
    private var healthAgePinned = true
    public var showsHealthAgeTab: Bool { healthAgePinned && settings.healthAge && pinned.count < Self.mostPinned }
    public var pinnedCount: Int { pinned.count + (showsHealthAgeTab ? 1 : 0) }

    public mutating func setHealthAgePinned(_ on: Bool) {
        if !on || (settings.healthAge && pinned.count < Self.mostPinned) { healthAgePinned = on }
    }
    public var styles: [MetricID: MetricStyle] = [:]
    public var notes: [Note] = []
    public var custom: [CustomMetric] = []
    public var settings = AppSettings()

    public init() {
        tabs = TabPage.templates.map { $0.tab.copy(named: $0.tab.name) }
        pinnedIDs = tabs.prefix(Self.mostPinned - 1).map(\.id)
    }

    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let found = try c.decodeIfPresent([TabPage].self, forKey: .tabs) {
            tabs = found
            pinnedIDs = try c.decodeIfPresent([UUID].self, forKey: .pinnedIDs) ?? []
        }
        styles = try c.decodeIfPresent([MetricID: MetricStyle].self, forKey: .styles) ?? [:]
        notes = try c.decodeIfPresent([Note].self, forKey: .notes) ?? []
        custom = try c.decodeIfPresent([CustomMetric].self, forKey: .custom) ?? []
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
        if let saved = try c.decodeIfPresent(Bool.self, forKey: .healthAgePinned) {
            healthAgePinned = saved
        } else if c.contains(.tabs) {
            upgradeOriginalLayout()
        }
    }

    /// Match the shipped layout without comparing the per-installation UUIDs.
    /// Run once for old documents, so subsequent edits and unpins survive reloads.
    private mutating func upgradeOriginalLayout() {
        func matches(_ page: TabPage, _ original: TabPage) -> Bool {
            guard page.name == original.name, page.symbol == original.symbol, page.colour == original.colour,
                  page.cards.count == original.cards.count else { return false }
            return zip(page.cards, original.cards).allSatisfy { saved, template in
                var card = template
                card.id = saved.id
                return card == saved
            }
        }

        var originals = TabPage.templates.prefix(4).map(\.tab)
        originals[2].cards.removeAll { $0.content == .metric(Metric.allDayHRV.id) }
        for i in originals[2].cards.indices where originals[2].cards[i].content == .heartNotices {
            originals[2].cards[i].size = .half
        }
        let standard = pinned.count == originals.count && zip(pinned, originals).allSatisfy(matches)
        healthAgePinned = settings.healthAge && standard && settings.defaultTab != pinnedIDs.last
        if healthAgePinned { pinnedIDs.removeLast() }

        if let index = tabs.firstIndex(where: { matches($0, originals[2]) }) {
            tabs[index].cards.insert(Card(.metric(Metric.allDayHRV.id)), at: 1)
            for i in tabs[index].cards.indices where tabs[index].cards[i].content == .heartNotices {
                tabs[index].cards[i].size = .full
            }
        }
    }

    // MARK: Metrics

    public func metric(_ id: MetricID) -> Metric? { Metric.byID[id] ?? custom.first { $0.id == id }?.metric }
    public func style(_ id: MetricID) -> MetricStyle { styles[id] ?? MetricStyle() }
    public func name(_ metric: Metric) -> String { styles[metric.id]?.name ?? metric.name }
    public func shortName(_ metric: Metric) -> String { styles[metric.id]?.name ?? metric.shortName }
    public func sensitivity(_ id: MetricID) -> Sensitivity { styles[id]?.sensitivity ?? settings.sensitivity }
    public func format(_ metric: Metric) -> ValueFormat {
        let style = styles[metric.id]
        let decimals = style?.decimals ?? (settings.rounding == .whole ? 0 : settings.rounding == .oneDecimal ? 1 : nil)
        return ValueFormat(metric, unit: style?.unit, decimals: decimals)
    }

    // MARK: Tabs

    public var pinned: [TabPage] { pinnedIDs.compactMap(tab) }
    public var unpinned: [TabPage] { tabs.filter { !pinnedIDs.contains($0.id) } }
    public func tab(_ id: UUID) -> TabPage? { tabs.first { $0.id == id } }
    public func visibleCards(_ tab: TabPage) -> [Card] {
        tab.cards.filter { card in
            if case .score(let score) = card.content { return settings.isOn(score) }
            return card.isKnown(in: self)
        }
    }

    public mutating func edit(_ id: UUID, _ change: (inout TabPage) -> Void) {
        if let i = tabs.firstIndex(where: { $0.id == id }) { change(&tabs[i]) }
    }
    @discardableResult public mutating func addTab(name: String, symbol: String, colour: Tint, cards: [Card]) -> UUID {
        let tab = TabPage(name: name, symbol: symbol, colour: colour, cards: cards)
        tabs.append(tab)
        return tab.id
    }
    @discardableResult public mutating func duplicate(_ id: UUID) -> UUID? {
        guard let tab = tab(id) else { return nil }
        let copy = tab.copy(named: tab.name + " copy")
        tabs.append(copy)
        return copy.id
    }
    /// False when the tab bar is full.
    @discardableResult public mutating func pin(_ id: UUID) -> Bool {
        guard pinnedCount < Self.mostPinned, tab(id) != nil, !pinnedIDs.contains(id) else { return false }
        pinnedIDs.append(id)
        return true
    }
    public mutating func unpin(_ id: UUID) { pinnedIDs.removeAll { $0 == id } }
    public mutating func delete(_ id: UUID) {
        tabs.removeAll { $0.id == id }
        unpin(id)
        if settings.defaultTab == id { settings.defaultTab = nil }
    }
    /// `to` is where it ends up.
    public mutating func movePinned(from: Int, to: Int) { pinnedIDs.shift(from, to) }
    public mutating func moveCard(in id: UUID, from: Int, to: Int) { edit(id) { $0.cards.shift(from, to) } }

    /// Removes a custom metric and everything that used it.
    public mutating func deleteCustom(_ id: MetricID) {
        custom.removeAll { $0.id == id }
        styles[id] = nil
        for i in tabs.indices { tabs[i].cards.removeAll { $0.metrics.contains(id) } }
    }
}

extension Array {
    mutating func shift(_ from: Int, _ to: Int) {
        guard indices.contains(from), indices.contains(to) else { return }
        insert(remove(at: from), at: to)
    }
}

/// Steps back and forward through changes to the document.
public struct History: Sendable {
    private struct Step: Sendable { var name: String; var document: UserDocument }
    static let most = 50
    public private(set) var now: UserDocument
    private var back: [Step] = [], forward: [Step] = []

    public init(_ document: UserDocument) { now = document }
    public var canUndo: Bool { !back.isEmpty }
    public var canRedo: Bool { !forward.isEmpty }
    public var undoName: String? { back.last?.name }
    public var redoName: String? { forward.last?.name }

    public mutating func change(_ name: String, _ edit: (inout UserDocument) -> Void) {
        var next = now
        edit(&next)
        guard next != now else { return }
        back.append(Step(name: name, document: now))
        if back.count > Self.most { back.removeFirst() }
        forward = []
        now = next
    }
    public mutating func undo() {
        guard let step = back.popLast() else { return }
        forward.append(Step(name: step.name, document: now))
        now = step.document
    }
    public mutating func redo() {
        guard let step = forward.popLast() else { return }
        back.append(Step(name: step.name, document: now))
        now = step.document
    }
}

public struct Backup: Codable, Sendable {
    public enum Problem: Error, Equatable { case notABackup, tooNew }
    static let newest = 1
    public var format = Backup.newest
    public var madeOn: Date
    public var document: UserDocument
    public var corrections: [Correction]
    /// Typed into this app and not saved to Apple Health.
    public var readings: [Reading]
    public init(document: UserDocument, corrections: [Correction], readings: [Reading], madeOn: Date) {
        self.document = document; self.corrections = corrections; self.readings = readings; self.madeOn = madeOn
    }
    public func data() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
    public static func read(_ data: Data) throws -> Backup {
        struct Header: Decodable { var format: Int }
        guard let header = try? JSONDecoder().decode(Header.self, from: data) else { throw Problem.notABackup }
        guard header.format <= newest else { throw Problem.tooNew }
        do { return try JSONDecoder().decode(Backup.self, from: data) } catch { throw Problem.notABackup }
    }
}

extension Source {
    /// Readings typed into this app that Apple Health does not hold.
    public static let typedHere = Source(id: "this.app", name: "Typed in", kind: .typedIn)
}
