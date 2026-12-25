import Foundation
import HealthCore
import Testing
@testable import AppState

let sydney = TimeZone(identifier: "Australia/Sydney")!
let today = Day(2026, 6, 30)
let morning = today.start(in: sydney).addingTimeInterval(9 * 3600)

/// Made-up data that can also be written to, refused or broken.
actor FakeHealth: HealthSource {
    nonisolated let name = "Fake"
    let sample = SampleSource(today: today, zone: sydney, years: 1)
    var saved: [Reading] = []
    var broken = false
    var asked: [Set<MetricID>] = []
    struct Locked: Error {}
    func breakIt(_ value: Bool) { broken = value }

    var refuses = false
    func refuse() { refuses = true; broken = true }
    func requestAccess(to metrics: [Metric]) throws {
        if refuses { throw Locked() }
        asked.append(Set(metrics.map(\.id)))
    }
    func firstRecord(of metric: Metric) async throws -> Date? { try await sample.firstRecord(of: metric) }
    func changes(to metric: Metric, since anchor: Data?) async throws -> Changes {
        if broken { throw Locked() }
        return try await sample.changes(to: metric, since: anchor)
    }
    func readings(of metric: Metric, in span: DateInterval) async throws -> [Reading] {
        try await sample.readings(of: metric, in: span) + saved.filter { $0.metric == metric.id && $0.start >= span.start && $0.start <= span.end }
    }
    func sleep(in span: DateInterval) async throws -> [SleepSegment] { try await sample.sleep(in: span) }
    func records(_ kind: RecordKind, in span: DateInterval) async throws -> [HealthRecord] { try await sample.records(kind, in: span) }
    func profile() async throws -> Profile { Profile(born: Day(1984, 1, 1), sex: .female) }
    nonisolated func canSave(_ metric: Metric) -> Bool { !metric.readOnly && metric.apple != nil }
    func save(_ readings: [Reading]) { saved += readings }
    func delete(_ reading: Reading) { saved.removeAll { $0.id == reading.id } }
    var nights: [DateInterval] = []
    func saveSleep(_ span: DateInterval) { nights.append(span) }
}

@MainActor struct Bench {
    let health = FakeHealth(), store = MemoryStore()
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    func model(at now: Date = morning) -> AppModel {
        AppModel(AppModel.Setup(folder: folder, health: { [health, store] in (health, store) }, now: { now }, zone: { sydney }))
    }
    func ready(_ metrics: [Metric]? = nil) async -> AppModel {
        let model = model()
        await model.open()
        await model.begin(with: .appleHealth)
        await model.refresh(only: metrics)
        return model
    }
}

@MainActor @Suite struct AppModelTests {
    @Test func firstOpenShowsTheWelcomeAndTheNextDoesNot() async {
        let bench = Bench(), model = bench.model()
        await model.open()
        #expect(model.phase == .welcome)
        await model.begin(with: .sample)
        #expect(model.phase == .ready && model.isSample)
        let again = bench.model()
        await again.open()
        #expect(again.phase == .ready && again.isSample)
    }

    @Test func asksAtFirstForTheMainCategoriesOnly() async {
        let bench = Bench(), model = bench.model()
        await model.open()
        await model.begin(with: .appleHealth)
        let first = await bench.health.asked[0]
        #expect(first.contains(Metric.sleep.id) && first.contains(Metric.steps.id) && first.contains(Metric.bloodOxygen.id))
        #expect(!first.contains(Metric.water.id))
        #expect(model.hasAsked(.nutrition) == false)
        await model.ask(for: .nutrition)
        #expect(await bench.health.asked.last!.contains(Metric.water.id))
        #expect(model.hasAsked(.nutrition))
    }

    @Test func readsMetricsAndRemembersThem() async throws {
        let bench = Bench(), model = await bench.ready([.steps, .sleep])
        #expect(model.summaries(Metric.steps.id).count > 300)
        #expect(model.profile.sex == .female)
        let again = bench.model()
        await bench.health.breakIt(true)
        await again.open()
        #expect(again.summaries(Metric.steps.id).count > 300)
        await again.refresh()
        #expect(again.problem != nil)
        await bench.health.breakIt(false)
        await again.refresh(only: [.steps])
        #expect(again.problem == nil)
    }

    @Test func theLatestValueSaysWhenItIsFrom() async throws {
        let model = await Bench().ready([.sleep, .steps, .restingHeartRate])
        let sleep = try #require(model.latest(Metric.sleep.id))
        #expect(sleep.day == today && sleep.when == "Last night" && !sleep.soFar && sleep.assessment != nil)
        let steps = try #require(model.latest(Metric.steps.id))
        #expect(steps.soFar && steps.when == "Today so far")
        #expect(model.latest(Metric.waist.id) == nil)
    }

    @Test func everyGuidelineForAPersonIsOffered() async throws {
        let model = await Bench().ready([.restingHeartRate, .sleep])
        let found = model.guidelines(Metric.sleep.id)
        #expect(found.count > 2 && found.first == model.guideline(Metric.sleep.id))
    }

    @Test func bloodPressureIsShownAsAPair() async throws {
        let model = await Bench().ready([.systolic, .diastolic])
        let text = try #require(model.latest(Metric.systolic.id)).parts.number
        #expect(text.contains("/") && text.split(separator: "/").count == 2)
    }

    @Test func bodyMassIndexIsWorkedOutFromWeightAndHeight() async {
        let model = await Bench().ready([.weight, .height])
        #expect(model.summaries(Metric.bodyMassIndex.id).count == model.summaries(Metric.weight.id).count)
        #expect((22...28).contains(model.latest(Metric.bodyMassIndex.id)!.value))
    }

    @Test func aFormulaMetricFollowsItsInputs() async {
        let model = await Bench().ready([.steps, .activeEnergy])
        let custom = CustomMetric(id: "custom.x", name: "Energy per 100 steps", unit: "kcal", kind: .formula([.metric(Metric.activeEnergy.id), .divide, .metric(Metric.steps.id), .times, .number(100)]))
        model.change("New metric") { $0.custom.append(custom) }
        #expect(!model.summaries(custom.id).isEmpty)
        model.undo()
        #expect(model.summaries(custom.id).isEmpty)
    }

    @Test func scoresAppearAndCanBeTurnedOff() async throws {
        let model = await Bench().ready()
        #expect((0...100).contains(try #require(model.sleepScore()).total))
        #expect(model.readiness() != nil)
        if case .missing(let what) = model.healthAge() { Issue.record("Missing \(what)") }
        #expect(model.scoreHistory(.sleep, days: 30).values.compactMap { $0 }.count > 15)
        model.change("Readiness off") { $0.settings.readiness = false }
        #expect(model.readiness() == nil)
    }

    @Test func aTypedReadingIsSavedWhereItWasAskedToGo() async throws {
        let bench = Bench(), model = await bench.ready([.weight])
        let time = morning.addingTimeInterval(-600), before = model.latest(Metric.weight.id)?.value
        try await model.add(Metric.weight.id, values: [90], at: time, toHealth: true)
        #expect(await bench.health.saved.map(\.value) == [90])
        #expect(model.latest(Metric.weight.id)?.value != before)
        try await model.add(Metric.waist.id, values: [88], at: time, toHealth: false)
        #expect(await bench.health.saved.count == 1 && model.latest(Metric.waist.id)?.value == 88)
        // Kept for the next time the app opens.
        let again = bench.model()
        await again.open()
        #expect(try await again.readings(Metric.waist.id, days: today...today).contains { $0.reading.value == 88 })
    }

    @Test func bloodPressureIsAddedAsTwoReadings() async throws {
        let bench = Bench(), model = await bench.ready([.systolic])
        try await model.add(Metric.systolic.id, values: [121, 77], at: morning, toHealth: true)
        #expect(await bench.health.saved.map(\.metric) == [Metric.systolic.id, Metric.diastolic.id])
        #expect(model.summaries(Metric.diastolic.id).last?.value == 77)
    }

    @Test func refusesValuesThatCannotBeRight() async {
        let model = await Bench().ready([.weight])
        await #expect(throws: AppModel.EntryProblem.self) { try await model.add(Metric.weight.id, values: [0], at: morning, toHealth: false) }
        await #expect(throws: AppModel.EntryProblem.self) { try await model.add(Metric.bloodOxygen.id, values: [120], at: morning, toHealth: false) }
        await #expect(throws: AppModel.EntryProblem.self) { try await model.add(Metric.weight.id, values: [80], at: morning.addingTimeInterval(86_400), toHealth: false) }
    }

    @Test func aCorrectionCanBeUndone() async throws {
        let model = await Bench().ready([.weight])
        let last = try #require(model.summaries(Metric.weight.id).last)
        let shown = try #require(try await model.readings(Metric.weight.id, days: last.day...last.day).first)
        try await model.correct(shown.reading, to: .replace(70), reason: "Typing mistake")
        #expect(model.summaries(Metric.weight.id).last?.value == 70)
        #expect(try await model.readings(Metric.weight.id, days: last.day...last.day).first?.correction?.change == .replace(70))
        #expect(try await model.corrections().count == 1)
        try await model.restore(shown.reading)
        #expect(model.summaries(Metric.weight.id).last == last)
    }

    @Test func findingsAreRankedAndWorded() async {
        let model = await Bench().ready([.sleep, .bedtime, .restingHeartRate])
        let found = await model.findings([Metric.sleep.id, Metric.bedtime.id, Metric.restingHeartRate.id], view: 30)
        #expect(found.allSatisfy { !$0.text.sentence.isEmpty })
        let labels = found.map { $0.finding.label }
        #expect(labels.firstIndex(of: .early) ?? .max >= labels.lastIndex(of: .established) ?? 0)
        let rows = model.trendRows(Metric.sleep.id)
        #expect(rows.map(\.period) == [3, 7, 14, 30, 90, 365])
        #expect(rows[3].direction != .tooFew && !rows[3].change.isEmpty && rows[3].pattern.count > 10)
    }

    @Test func theDocumentSurvivesAndUndoIsNotKept() async {
        let bench = Bench(), model = await bench.ready([])
        model.change("Rename") { $0.tabs[0].name = "Morning" }
        #expect(model.canUndo)
        let again = bench.model()
        await again.open()
        #expect(again.document.tabs[0].name == "Morning" && !again.canUndo)
    }

    @Test func aBackupPutsEverythingBack() async throws {
        let model = await Bench().ready([.weight])
        model.change("Rename") { $0.tabs[0].name = "Morning" }
        try await model.add(Metric.waist.id, values: [88], at: morning, toHealth: false)
        let last = try #require(try await model.readings(Metric.weight.id, days: (today - 7)...today).first)
        try await model.correct(last.reading, to: .leaveOut, reason: "")
        let data = try await model.backup()

        let other = await Bench().ready([.weight, .waist])
        try await other.restore(from: data)
        #expect(other.document.tabs[0].name == "Morning")
        #expect(other.latest(Metric.waist.id)?.value == 88)
        #expect(try await other.corrections().count == 1)
        await #expect(throws: Backup.Problem.notABackup) { try await other.restore(from: Data("{}".utf8)) }
    }

    @Test func alertsAreGivenOnce() async throws {
        let bench = Bench(), model = await bench.ready([.bloodOxygen])
        model.change("Alerts") { $0.settings.alerts = true }
        try await model.add(Metric.systolic.id, values: [190, 100], at: morning, toHealth: false)
        let alerts = model.newAlerts()
        #expect(alerts.contains { $0.urgent?.level == .urgent })
        #expect(model.urgent?.metric == Metric.systolic.id)
        model.acknowledge(alerts)
        #expect(model.newAlerts().isEmpty && model.urgent == nil)
    }

    @Test func searchFindsMetricsTabsAndNotes() async {
        let model = await Bench().ready([])
        model.change("Note") { $0.notes.append(Note(from: today, to: today, text: "Late flight home", tags: ["Travel"], shownOn: nil)) }
        #expect(model.search("pulse").metrics.contains(.restingHeartRate))
        #expect(model.search("heart").tabs.map(\.name) == ["Heart"])
        #expect(model.search("travel").notes.count == 1)
        #expect(model.search("  ").metrics.isEmpty)
    }

    @Test func workoutsAndStrengthDaysAreCounted() async {
        let model = await Bench().ready([.steps])
        #expect(!model.workouts.isEmpty)
        #expect((0...7).contains(model.strengthDaysThisWeek))
    }

    @Test func theWeeklyReportAndSpreadsheetCoverTheTabs() async {
        let model = await Bench().ready([.steps, .sleep])
        #expect(model.weeklyReport().lines.contains { $0.id == Metric.steps.id })
        let csv = model.spreadsheet([Metric.steps.id], days: (today - 6)...today)
        #expect(csv.split(separator: "\r\n").count == 1 + model.summaries(Metric.steps.id).filter { $0.day > today - 7 }.count)
    }

    @Test func aStrongLinkIsListedOnce() async {
        let model = await Bench().ready([.steps, .distance, .weight])
        let links = await model.links([Metric.steps.id, Metric.distance.id, Metric.weight.id])
        #expect(links.count { Set([$0.a, $0.b]) == Set([Metric.steps.id, Metric.distance.id]) } == 1)
    }

    @Test func sleepCanBeAddedByHand() async throws {
        let bench = Bench(), model = await bench.ready([.sleep])
        #expect(model.canAddSleep)
        let bed = morning.addingTimeInterval(-9 * 3600), up = morning.addingTimeInterval(-3600)
        try await model.addSleep(from: bed, to: up)
        #expect(await bench.health.nights == [DateInterval(start: bed, end: up)])
        await #expect(throws: AppModel.EntryProblem.outOfRange) { try await model.addSleep(from: up, to: bed) }
        await #expect(throws: AppModel.EntryProblem.outOfRange) { try await model.addSleep(from: bed.addingTimeInterval(-86400), to: up) }
        await #expect(throws: AppModel.EntryProblem.inTheFuture) { try await model.addSleep(from: up, to: morning.addingTimeInterval(7200)) }
    }

    @Test func listsTheDevicesThatRecordedLately() async {
        let model = await Bench().ready([.steps])
        let found = await model.recentSources()
        #expect(found.count >= 2 && Set(found.map(\.source.id)).count == found.count)
        #expect(found.allSatisfy { !$0.metrics.isEmpty })
    }

    @Test func widgetsShowTheFirstTabsMetrics() async throws {
        let model = await Bench().ready([.steps, .sleep, .weight])
        let made = model.widgetSnapshot()
        #expect(made.items.map(\.name).contains("Sleep") && made.items.count <= 6)
        let sleep = try #require(made.items.first { $0.name == "Sleep" })
        #expect(sleep.value == model.latest(Metric.sleep.id)?.parts.text && sleep.recent.count == 14 && !sleep.when.isEmpty)
        #expect(try WidgetSnapshot.read(made.data()) == made)
        #expect(WidgetSnapshot.read(Data("x".utf8)) == nil)
    }

    @Test func widgetsAreMarkedWhenTheDataIsMadeUp() async {
        let model = Bench().model()
        await model.open(); await model.begin(with: .sample); await model.refresh(only: [.sleep])
        #expect(model.widgetSnapshot().isSample)
    }

    /// A signing tool can leave Apple Health out, and then asking for access fails.
    @Test func saysWhenAppleHealthCannotBeAskedForAtAll() async throws {
        let bench = Bench()
        await bench.health.refuse()
        let model = await bench.ready([.steps])
        #expect(model.isHealthBlocked)
        #expect(try #require(model.problem).contains("export file"))
        await model.begin(with: .sample)
        await model.refresh(only: [.steps])
        #expect(!model.isHealthBlocked && model.problem == nil)
    }

    @Test func aLockedPhoneIsNotCalledBlocked() async throws {
        let bench = Bench(), model = await bench.ready([.steps])
        await bench.health.breakIt(true)
        await model.refresh(only: [.steps])
        #expect(!model.isHealthBlocked)
        #expect(try #require(model.problem).contains("locked"))
    }

    @Test func showsHowHardAWorkoutWas() async throws {
        let model = await Bench().ready([.steps]), workout = try #require(model.workouts.first)
        let effort = try #require(await model.effort(in: workout))
        #expect(effort.maximum == Double(220 - (try #require(model.person.age))))
        // The sample watch reads all the way through.
        #expect(abs(effort.minutes.values.reduce(0, +) - workout.minutes) < 2)
    }

    @Test func estimatesTheNextPeriodOnlyFromLoggedOnes() async {
        let model = await Bench().ready([.steps])
        #expect(model.cycleEstimate == .needs(3))
    }

    @Test func findingsForEarlierDatesUseOnlyWhatWasKnownThen() async throws {
        let model = await Bench().ready([.sleep]), then = today - 120
        for item in await model.findings([Metric.sleep.id], view: 7, through: then) {
            #expect(item.finding.days.upperBound <= then)
            #expect(!item.text.sentence.contains("Last night") && !item.text.detail.hasPrefix("Last"))
        }
        // Asking about the past must not replace the answer for today.
        let now = await model.findings([Metric.sleep.id], view: 365)
        #expect(now.allSatisfy { !$0.text.detail.contains(" to ") })
        #expect(await !model.findings([Metric.sleep.id], view: 7, through: then - 400).contains { $0.finding.label != nil })
    }

    @Test func theViewForChosenDatesIsTheLongestThatFits() {
        #expect([1, 3, 6, 7, 29, 45, 200, 4000].map(TrendEngine.view(fitting:)) == [3, 3, 3, 7, 14, 30, 180, 365])
    }
}
