import Foundation
import Testing
@testable import HealthCore

private let year = DateInterval(start: at("2026-01-01 00:00"), end: at("2026-12-31 00:00"))

@Suite struct ExportFileTests {
    static let xml = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE HealthData [
    <!ELEMENT Record ((MetadataEntry|HeartRateVariabilityMetadataList)*)>
    ]>
    <HealthData locale="en_AU">
     <ExportDate value="2026-06-10 08:00:00 +1000"/>
     <Me HKCharacteristicTypeIdentifierDateOfBirth="1980-02-03" HKCharacteristicTypeIdentifierBiologicalSex="HKBiologicalSexFemale" HKCharacteristicTypeIdentifierBloodType="HKBloodTypeNotSet"/>
     <Record type="HKQuantityTypeIdentifierStepCount" sourceName="Made-up &amp; phone" sourceVersion="1" device="&lt;&lt;HKDevice: 0x1&gt;, name:iPhone, model:iPhone&gt;" unit="count" creationDate="2026-06-01 09:00:00 +1000" startDate="2026-06-01 08:00:00 +1000" endDate="2026-06-01 09:00:00 +1000" value="500"/>
     <Record type="HKQuantityTypeIdentifierBodyMass" sourceName="Scale" unit="lb" startDate="2026-06-02 07:00:00 +1000" endDate="2026-06-02 07:00:00 +1000" value="176.37">
      <MetadataEntry key="HKWasUserEntered" value="1"/>
     </Record>
     <Record type="HKQuantityTypeIdentifierOxygenSaturation" sourceName="Watch" unit="%" startDate="2026-06-02 03:00:00 +1000" endDate="2026-06-02 03:00:00 +1000" value="0.97"/>
     <Record type="HKQuantityTypeIdentifierActiveEnergyBurned" sourceName="Watch" unit="kJ" startDate="2026-06-02 10:00:00 +1000" endDate="2026-06-02 10:10:00 +1000" value="418.4"/>
     <Record type="HKCategoryTypeIdentifierSleepAnalysis" sourceName="Watch" startDate="2026-06-01 23:00:00 +1000" endDate="2026-06-02 02:00:00 +1000" value="HKCategoryValueSleepAnalysisAsleepCore"/>
     <Record type="HKCategoryTypeIdentifierSleepAnalysis" sourceName="Watch" startDate="2026-06-02 02:00:00 +1000" endDate="2026-06-02 06:00:00 +1000" value="HKCategoryValueSleepAnalysisAsleepREM"/>
     <Record type="HKCategoryTypeIdentifierHeadache" sourceName="Health" startDate="2026-06-03 12:00:00 +1000" endDate="2026-06-03 12:00:00 +1000" value="HKCategoryValueSeverityMild"/>
     <Record type="HKQuantityTypeIdentifierSomethingNew" sourceName="Watch" unit="count" startDate="2026-06-03 12:00:00 +1000" endDate="2026-06-03 12:00:00 +1000" value="4"/>
     <Workout workoutActivityType="HKWorkoutActivityTypeTraditionalStrengthTraining" duration="52.5" durationUnit="min" sourceName="Gym app" startDate="2026-06-02 17:00:00 +1000" endDate="2026-06-02 17:52:30 +1000">
      <WorkoutStatistics type="HKQuantityTypeIdentifierActiveEnergyBurned" sum="318" unit="kcal"/>
     </Workout>
    </HealthData>
    """

    /// Small pieces, so that records are split across reads.
    private func imported(_ xml: String = xml, piece: Int = 97) async throws -> ArchiveSource {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "export.xml")
        try Data(xml.utf8).write(to: file)
        return try await ExportImporter(piece: piece).run(file, into: folder.appending(path: "archive")) { _ in }
    }

    @Test func readsReadingsInOurUnits() async throws {
        let source = try await imported()
        #expect(try await source.readings(of: .steps, in: year).map(\.value) == [500])
        #expect(abs(try await source.readings(of: .weight, in: year)[0].value - 80) < 0.01)
        #expect(try await source.readings(of: .bloodOxygen, in: year)[0].value == 97)
        #expect(abs(try await source.readings(of: .activeEnergy, in: year)[0].value - 100) < 1e-9)
        #expect(try await source.readings(of: Metric.byID["headache"]!, in: year).map(\.value) == [1])
        let steps = try await source.readings(of: .steps, in: year)[0]
        #expect(steps.source.name == "Made-up & phone" && steps.source.kind == .phone)
        #expect(steps.start == at("2026-06-01 08:00") && steps.end == at("2026-06-01 09:00"))
        #expect(try await source.readings(of: .weight, in: year)[0].source.kind == .app)
    }

    @Test func readsSleepWorkoutsAndProfile() async throws {
        let source = try await imported()
        #expect(try await source.sleep(in: year).map(\.stage) == [.core, .rem])
        let workout = try #require(try await source.records(.workouts, in: year).first)
        #expect(workout.title == "Traditional strength training" && workout.facts.contains(.init("Active energy", "318 kcal")) && workout.isStrength)
        #expect(source.person.born == Day(1980, 2, 3) && source.person.sex == .female)
        #expect(source.exportedOn == at("2026-06-10 08:00"))
    }

    @Test func findsReadingsThatStartBeforeTheTimeAsked() async throws {
        let source = try await imported()
        #expect(try await source.readings(of: .steps, in: DateInterval(start: at("2026-06-01 08:30"), duration: 60)).count == 1)
        #expect(try await source.readings(of: .steps, in: DateInterval(start: at("2026-06-01 09:30"), duration: 60)).isEmpty)
        #expect(try await source.firstRecord(of: .steps) == at("2026-06-01 08:00"))
        #expect(try await source.firstRecord(of: .waist) == nil)
    }

    @Test func aReadingKeepsItsIdentityAcrossImports() async throws {
        let a = try await imported(), b = try await imported(piece: 4096)
        #expect(try await a.readings(of: .steps, in: year).map(\.id) == b.readings(of: .steps, in: year).map(\.id))
    }

    @Test func aNewImportIsReadAgainAndAnOldOneIsNot() async throws {
        let a = try await imported(), first = try await a.changes(to: .steps, since: nil)
        #expect(first.scope == .everything)
        #expect(try await a.changes(to: .steps, since: first.anchor).scope == .days([]))
        let b = try await imported(Self.xml.replacingOccurrences(of: "2026-06-10", with: "2026-06-11"))
        #expect(try await b.changes(to: .steps, since: first.anchor).scope == .everything)
    }

    @Test func opensAgainFromDisk() async throws {
        let a = try await imported(), again = try ArchiveSource(folder: a.folder)
        #expect(try await again.readings(of: .steps, in: year) == a.readings(of: .steps, in: year))
    }

    @Test func refusesAnotherKindOfFile() async throws {
        await #expect(throws: ExportImporter.Problem.notAnExport) { _ = try await imported("<html><body>Hello</body></html>") }
    }
}

@Suite struct CombinedSourceTests {
    private let base = SampleSource(today: Day(2026, 6, 30), zone: sydney, years: 1)
    private func typed(_ metric: Metric, _ value: Double) -> Reading {
        Reading(metric: metric.id, value: value, start: at("2026-06-20 12:00"), end: at("2026-06-20 12:00"), source: .typedHere)
    }

    @Test func typedReadingsJoinTheOthers() async throws {
        let local = LocalReadings([typed(.waist, 91)]), source = CombinedSource(base: base, local: local)
        let span = DateInterval(start: at("2026-06-20 00:00"), end: at("2026-06-21 00:00"))
        #expect(try await source.readings(of: .waist, in: span).contains { $0.value == 91 })
        await local.remove(await local.all()[0].id)
        #expect(try await source.readings(of: .waist, in: span).contains { $0.value == 91 } == false)
    }

    @Test func aCustomMetricOnlyUsesTypedReadings() async throws {
        let custom = CustomMetric(id: "custom.1", name: "Coffee", unit: "cups", kind: .typed(adds: true)).metric
        let local = LocalReadings([typed(custom, 2)]), source = CombinedSource(base: base, local: local), store = MemoryStore()
        let repository = HealthRepository(source: source, store: store, zones: TimeZoneHistory(sydney))
        try await repository.refresh(custom, today: Day(2026, 6, 30))
        #expect(await store.summaries(of: custom.id, in: Day(2026, 1, 1)...Day(2026, 6, 30)).map(\.value) == [2])
        let more = typed(custom, 3)
        await local.add(more)
        try await repository.update(custom, touchedBy: more)
        #expect(await store.summaries(of: custom.id, in: Day(2026, 1, 1)...Day(2026, 6, 30)).map(\.value) == [5])
    }
}

@Suite struct DerivedTests {
    @Test func bodyMassIndexUsesTheLatestHeightAtThatTime() {
        let d = Day(2026, 5, 1)
        func s(_ m: Metric, _ day: Day, _ v: Double) -> DailySummary { DailySummary(metric: m.id, day: day, value: v, low: v, high: v, count: 1) }
        let r = Derived.bodyMassIndex(weights: [s(.weight, d, 80), s(.weight, d + 10, 81)], heights: [s(.height, d + 5, 180)])
        // The first height also covers earlier days.
        #expect(r.map(\.day) == [d, d + 10] && abs(r[0].value - 24.691) < 0.001 && r[0].metric == Metric.bodyMassIndex.id)
        #expect(Derived.bodyMassIndex(weights: [s(.weight, d, 80)], heights: []).isEmpty)
    }
}

@Suite struct SampleCoverageTests {
    private let today = Day(2026, 6, 30)
    private var month: DateInterval { DateInterval(start: at("2026-05-15 00:00"), end: at("2026-07-01 00:00")) }

    @Test func fillsEveryCardInEveryTemplate() async throws {
        let source = SampleSource(today: today, zone: sydney, years: 2)
        let wanted = Set(UserDocument().tabs.flatMap(\.metrics)).subtracting([Metric.bodyMassIndex.id])
        for id in wanted {
            let metric = try #require(Metric.byID[id])
            if case .night = metric.rule { continue }
            #expect(try await !source.readings(of: metric, in: month).isEmpty, "\(metric.name)")
        }
        #expect(try await !source.records(.workouts, in: month).isEmpty)
        #expect(try await source.profile().sex != nil)
        #expect(try await !source.readings(of: .height, in: DateInterval(start: at("2024-06-01 00:00"), end: at("2026-07-01 00:00"))).isEmpty)
    }
}
