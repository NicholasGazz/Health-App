import Foundation
import HealthCore
import Observation

/// Everything the screens show. All of it is worked out by HealthCore.
@MainActor @Observable public final class AppModel {
    public struct Setup: Sendable {
        public var folder: URL
        public var health: @Sendable () throws -> (any HealthSource, any SummaryStore)
        public var now: @Sendable () -> Date
        public var zone: @Sendable () -> TimeZone
        public init(folder: URL, health: @escaping @Sendable () throws -> (any HealthSource, any SummaryStore),
                    now: @escaping @Sendable () -> Date = { Date() }, zone: @escaping @Sendable () -> TimeZone = { .current }) {
            self.folder = folder; self.health = health; self.now = now; self.zone = zone
        }
    }
    public enum Phase: Equatable, Sendable { case opening, welcome, ready }
    public struct Loading: Equatable, Sendable {
        /// From 0 to 1.
        public var fraction: Double
        public var category: Metric.Category?
        public var finished: Set<Metric.Category> = []
    }

    @ObservationIgnored let setup: Setup
    @ObservationIgnored let files: Files
    @ObservationIgnored private(set) var repository: HealthRepository?
    @ObservationIgnored private(set) var source: (any HealthSource)?
    @ObservationIgnored private(set) var store: (any SummaryStore)?
    @ObservationIgnored let local = LocalReadings()
    @ObservationIgnored private var running: Task<Void, Never>?
    /// Cleared whenever readings or settings change.
    @ObservationIgnored var cache: [String: any Sendable] = [:]

    public private(set) var phase = Phase.opening
    private var history = History(UserDocument())
    public internal(set) var device: DeviceState { didSet { files.write(device, "device.json") } }
    public private(set) var profile = Profile()
    /// By metric, in day order.
    private(set) var stored: [MetricID: [DailySummary]] = [:]
    public private(set) var workouts: [HealthRecord] = []
    public private(set) var heartNotices: [HealthRecord] = []
    /// Nil when nothing is being read.
    public private(set) var loading: Loading?
    /// Set when Apple Health could not be read.
    public private(set) var problem: String?
    /// Asking for access failed, which usually means the app was signed without Apple Health.
    public private(set) var isHealthBlocked = false
    public private(set) var today: Day

    public init(_ setup: Setup) {
        self.setup = setup
        files = Files(setup.folder)
        let zone = setup.zone()
        today = Day(setup.now(), in: zone)
        device = files.read("device.json") ?? DeviceState(zone: zone)
    }

    // MARK: Opening

    public func open() async {
        guard phase == .opening else { return }
        if let saved: UserDocument = files.read("document.json") { history = History(saved) }
        await local.replaceAll(files.read("readings.json") ?? [])
        guard device.dataFrom != nil else { phase = .welcome; return }
        await connect()
        phase = .ready
    }

    /// Finishes the welcome, or changes where data comes from later. Call `refresh` next.
    public func begin(with choice: DataFrom) async {
        running?.cancel()
        device.dataFrom = choice
        stored = [:]; cache = [:]; workouts = []; heartNotices = []; problem = nil; isHealthBlocked = false; profile = Profile()
        await connect()
        if choice == .appleHealth {
            await access(Self.firstMetrics)
            device.asked.formUnion(Self.firstCategories)
        }
        phase = .ready
    }

    public var isSample: Bool { device.dataFrom == .sample }
    var archive: URL { setup.folder.appending(path: "export") }
    public var hasExportFile: Bool { FileManager.default.fileExists(atPath: archive.appending(path: "index.json").path) }
    public var sourceName: String { source?.name ?? "" }

    private func connect() async {
        let now = setup.now()
        device.zones.record(setup.zone(), at: now)
        today = Day(now, in: setup.zone())
        do {
            let base: any HealthSource
            switch device.dataFrom ?? .sample {
            case .sample: (base, store) = (SampleSource(today: today, zone: setup.zone(), years: 4), MemoryStore())
            case .exportFile: (base, store) = (try ArchiveSource(folder: archive), try setup.health().1)
            case .appleHealth: (base, store) = try setup.health()
            }
            // Typed readings belong to the real record, so sample data is kept apart from them.
            source = isSample ? CombinedSource(base: base, local: LocalReadings()) : CombinedSource(base: base, local: local)
            rebuildRepository()
        } catch {
            problem = "Could not open the saved readings. Your tabs, notes and corrections are safe."
        }
        guard let store else { return }
        let everything = Day(1900, 1, 1)...(today + 1)
        for id in shownMetrics.map(\.id) {
            if let days = try? await store.summaries(of: id, in: everything), !days.isEmpty { stored[id] = days }
        }
        if let known = try? await source?.profile() { profile = known }
        cache = [:]
    }

    private func rebuildRepository() {
        guard let source, let store else { return }
        repository = HealthRepository(source: source, store: store, zones: device.zones,
                                      summariser: Summariser(resolver: OverlapResolver(preferred: document.settings.preferredSources)))
    }

    /// Reads an Apple Health export, for when this app cannot be given access.
    public func importExport(_ file: URL, progress: @escaping @Sendable (Double) async -> Void) async throws {
        _ = try await ExportImporter().run(file, into: archive, progress: progress)
        await forgetSummaries()
        await begin(with: .exportFile)
        await refresh()
    }

    // MARK: Access

    static let firstCategories: Set<Metric.Category> = [.sleep, .heart, .body, .activity]
    /// The main categories, plus anything on a starting tab.
    static let firstMetrics: [Metric] = {
        let onTabs = Set(TabPage.templates.flatMap { $0.tab.metrics })
        return Metric.all.filter { firstCategories.contains($0.category) || onTabs.contains($0.id) }
    }()

    /// Apple's sheet appears only for things it has not asked about before.
    public func hasAsked(_ category: Metric.Category) -> Bool { device.dataFrom != .appleHealth || device.asked.contains(category) }
    public func ask(for category: Metric.Category) async {
        await access(Metric.all.filter { $0.category == category })
        device.asked.insert(category)
        await refresh(only: Metric.all.filter { $0.category == category })
    }
    public func askAgain() async {
        await access(Self.firstMetrics + Metric.all.filter { device.asked.contains($0.category) })
        await refresh()
    }
    private func access(_ metrics: [Metric]) async {
        do {
            try await source?.requestAccess(to: metrics.filter(isAvailable))
            isHealthBlocked = false
        } catch {
            isHealthBlocked = true
            problem = Self.blocked
        }
    }
    static let blocked = "iOS would not let this app ask for access. The tool that signed it may have left Apple Health out. You can read an export file instead."
    /// Some types only exist on newer versions of iOS.
    func isAvailable(_ metric: Metric) -> Bool {
        metric.needsOS.map { Double(ProcessInfo.processInfo.operatingSystemVersion.majorVersion) + Double(ProcessInfo.processInfo.operatingSystemVersion.minorVersion) / 10 >= $0 } ?? true
    }

    // MARK: Reading

    /// In reading order: tabs first, then what the scores need, then the rest. Formulas are worked out from these.
    private var shownMetrics: [Metric] {
        let formulas = Set(document.custom.filter { $0.formula != nil }.map(\.id))
        var ids: [MetricID] = allTabMetrics + Self.scoreInputs
        for custom in document.custom { ids += custom.formula?.metrics ?? [custom.id] }
        for metric in Metric.all where hasAsked(metric.category) || Self.firstMetrics.contains(metric) { ids.append(metric.id) }
        var seen = formulas
        return ids.filter { seen.insert($0).inserted }.compactMap(document.metric).filter(isAvailable)
    }
    static let scoreInputs = [Metric.sleep, .timeAwake, .bedtime, .wakeTime, .restingHeartRate, .overnightHRV, .activeEnergy, .allDayHRV, .cardioFitness, .weight, .height, .diastolic].map(\.id)

    /// Only one refresh runs at a time. A second call waits for the first.
    public func refresh(only metrics: [Metric]? = nil) async {
        if let running, metrics == nil { await running.value; return }
        await running?.value
        let task = Task { await read(metrics ?? shownMetrics) }
        running = task
        await task.value
        if running == task { running = nil }
    }

    private func read(_ metrics: [Metric]) async {
        guard let source, let store else { return }
        let now = setup.now(), zones = device.zones
        device.zones.record(setup.zone(), at: now)
        if device.zones != zones { await repository?.use(device.zones) }
        let day = Day(now, in: setup.zone())
        if day != today {
            today = day
            if isSample { await connect() }
        }
        if let known = try? await source.profile(), known != profile { profile = known; cache = [:] }

        guard let repository else { return }
        var failures = 0
        var left = Dictionary(grouping: metrics, by: \.category).mapValues(\.count)
        var state = Loading(fraction: 0)
        let everything = Day(1900, 1, 1)...(today + 1)
        for (i, metric) in metrics.enumerated() {
            if Task.isCancelled { break }
            state.category = metric.category
            loading = state
            do {
                try await repository.refresh(metric, today: today)
                let days = try await store.summaries(of: metric.id, in: everything)
                if days != stored[metric.id] ?? [] { stored[metric.id] = days; cache = [:] }
            } catch is CancellationError { break } catch { failures += 1 }
            state.fraction = Double(i + 1) / Double(metrics.count)
            left[metric.category]! -= 1
            if left[metric.category] == 0 { state.finished.insert(metric.category) }
        }
        // One type can fail alone, for example when it was never asked for. All of them failing means Health cannot be read.
        problem = failures == metrics.count && failures > 0 ? isHealthBlocked ? Self.blocked : "Your iPhone may be locked or restarting. Your tabs, notes and corrections are safe." : nil
        let year = DateInterval(start: now.addingTimeInterval(-365 * 86_400), end: now)
        if let found = try? await source.records(.workouts, in: year) { workouts = found }
        if let found = try? await source.records(.heartNotices, in: year) { heartNotices = found }
        loading = nil
    }

    private func reload(_ id: MetricID) async {
        if let days = try? await store?.summaries(of: id, in: Day(1900, 1, 1)...(today + 1)) { stored[id] = days; cache = [:] }
    }

    /// Reads everything from the start again.
    public func readAgain() async {
        await forgetSummaries()
        await refresh()
    }
    private func forgetSummaries() async {
        guard let store else { return }
        for metric in Metric.all { try? await store.setAnchor(nil, for: metric.id) }
    }

    public func records(_ kind: RecordKind) async throws -> [HealthRecord] {
        guard let source else { return [] }
        try? await source.requestRecords(kind)
        return try await source.records(kind, in: DateInterval(start: Day(1970, 1, 1).start(in: .gmt), end: setup.now()))
    }

    // MARK: Changing the layout

    public var document: UserDocument { history.now }
    public var canUndo: Bool { history.canUndo }
    public var canRedo: Bool { history.canRedo }
    public var undoName: String? { history.undoName }
    public var redoName: String? { history.redoName }

    public func change(_ name: String, _ edit: (inout UserDocument) -> Void) { step { $0.change(name, edit) } }
    public func undo() { step { $0.undo() } }
    public func redo() { step { $0.redo() } }
    private func step(_ move: (inout History) -> Void) {
        let before = document
        move(&history)
        guard document != before else { return }
        cache = [:]
        files.write(document, "document.json")
        if document.settings.preferredSources != before.settings.preferredSources {
            rebuildRepository()
            Task { await readAgain() }
        }
    }

    // MARK: Adding and correcting

    public enum EntryProblem: Error, Equatable { case outOfRange, inTheFuture, notANumber }

    static func allowed(_ metric: Metric) -> ClosedRange<Double> {
        if metric.apple == nil { return -1e9...1e9 }
        return switch metric.unit {
        case .percent: 0...100
        case .celsius: 20...45
        case .kilograms: 1...600
        case .centimetres: 1...300
        case .mercury: 20...300
        default: Double.leastNonzeroMagnitude...1e6
        }
    }
    public func canSaveToHealth(_ id: MetricID) -> Bool { document.metric(id).map { source?.canSave($0) ?? false } ?? false }

    /// `values` are in the stored unit. A blood pressure has two.
    public func add(_ id: MetricID, values: [Double], at time: Date, toHealth: Bool) async throws {
        guard let metric = document.metric(id), let repository else { return }
        guard time <= setup.now().addingTimeInterval(60) else { throw EntryProblem.inTheFuture }
        let metrics = [metric] + [metric.pairedWith].compactMap { $0 }.compactMap(document.metric)
        guard values.count == metrics.count else { throw EntryProblem.notANumber }
        for (m, v) in zip(metrics, values) where !Self.allowed(m).contains(v) { throw EntryProblem.outOfRange }
        let readings = zip(metrics, values).map { Reading(metric: $0.id, value: $1, start: time, end: time, source: .typedHere) }
        if toHealth {
            try await source?.save(readings)
        } else {
            for reading in readings { await local.add(reading) }
            files.write(await local.all(), "readings.json")
        }
        for (m, reading) in zip(metrics, readings) {
            try await repository.update(m, touchedBy: reading)
            await reload(m.id)
        }
    }

    /// Sleep typed in by hand is only kept in Apple Health, where every other app can use it.
    public var canAddSleep: Bool { source?.canSave(.sleep) ?? false }
    public func addSleep(from start: Date, to end: Date) async throws {
        guard end <= setup.now().addingTimeInterval(60) else { throw EntryProblem.inTheFuture }
        let hours = end.timeIntervalSince(start) / 3600
        guard hours > 0, hours <= 24 else { throw EntryProblem.outOfRange }
        try await source?.saveSleep(DateInterval(start: start, end: end))
        await refresh(only: Metric.all.filter { $0.apple == .sleep })
    }

    public func delete(_ reading: Reading) async throws {
        guard let metric = document.metric(reading.metric) else { return }
        try await source?.delete(reading)
        files.write(await local.all(), "readings.json")
        try await repository?.update(metric, touchedBy: reading)
        await reload(metric.id)
    }

    public func correct(_ reading: Reading, to change: Correction.Change, reason: String) async throws {
        guard let metric = document.metric(reading.metric) else { return }
        if case .replace(let value) = change, !Self.allowed(metric).contains(value) { throw EntryProblem.outOfRange }
        try await repository?.correct(reading, of: metric, to: change, reason: reason, now: setup.now())
        await reload(metric.id)
    }
    public func restore(_ reading: Reading) async throws {
        guard let metric = document.metric(reading.metric) else { return }
        try await repository?.undoCorrection(of: reading, of: metric)
        await reload(metric.id)
    }
    public func corrections() async throws -> [Correction] {
        guard let store else { return [] }
        var found: [Correction] = []
        for id in Metric.all.map(\.id) + document.custom.map(\.id) { found += try await store.corrections(for: id) }
        return found.sorted { $0.madeOn > $1.madeOn }
    }

    public func readings(_ id: MetricID, days: ClosedRange<Day>) async throws -> [HealthRepository.Recorded] {
        guard let metric = document.metric(id), let repository else { return [] }
        return try await repository.readings(of: metric, in: days)
    }
    public func nights(_ days: ClosedRange<Day>) async throws -> [Night] { try await repository?.nights(in: days) ?? [] }
    public func stages(_ night: Night) async throws -> [SleepSegment] { try await repository?.stages(of: night) ?? [] }

    public struct RecentSource: Hashable, Sendable, Identifiable {
        public var source: Source
        public var metrics: [Metric]
        public var id: String { source.id }
    }
    /// Devices and apps that recorded any of the main metrics in the last fortnight.
    public func recentSources() async -> [RecentSource] {
        guard let source else { return [] }
        let span = device.zones.interval((today - 13)...today)
        var found: [String: RecentSource] = [:]
        func note(_ from: Source, _ metric: Metric) {
            var item = found[from.id] ?? RecentSource(source: from, metrics: [])
            if !item.metrics.contains(metric) { item.metrics.append(metric) }
            found[from.id] = item
        }
        for segment in (try? await source.sleep(in: span)) ?? [] { note(segment.source, .sleep) }
        for metric in [Metric.steps, .restingHeartRate, .weight, .activeEnergy, .systolic, .respiratoryRate, .bloodGlucose] {
            for reading in (try? await source.readings(of: metric, in: span)) ?? [] { note(reading.source, metric) }
        }
        return found.values.sorted { ($0.source.kind, $0.source.name) < ($1.source.kind, $1.source.name) }
    }

    // MARK: Backup

    public func backup() async throws -> Data {
        try Backup(document: document, corrections: try await corrections(), readings: await local.all(), madeOn: setup.now()).data()
    }
    /// Can be undone, except for corrections and typed readings, which are added to those already here.
    public func restore(from data: Data) async throws {
        let backup = try Backup.read(data)
        change("Restore a backup") { $0 = backup.document }
        for reading in backup.readings { await local.add(reading) }
        files.write(await local.all(), "readings.json")
        for correction in backup.corrections { try await store?.save(correction) }
        let touched = Set(backup.readings.map(\.metric) + backup.corrections.map(\.metric))
        for id in touched { try await store?.setAnchor(nil, for: id) }
        await refresh(only: touched.compactMap(document.metric))
    }
    public func didBackUp() { device.lastBackup = setup.now() }
    public func rememberBackupFolder(_ bookmark: Data?) { device.backupFolder = bookmark }
    /// On the first open of each week.
    public var isBackupDue: Bool {
        document.settings.weeklyBackup && !isSample && (device.lastBackup.map { Day($0, in: setup.zone()) < today.startOfWeek(on: 1) } ?? true)
    }

    public func tell(_ keys: [String]) { device.told = Array((device.told + keys).suffix(500)) }
}
