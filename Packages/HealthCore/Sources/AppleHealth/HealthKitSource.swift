#if canImport(HealthKit)
import Foundation
import HealthCore
import HealthKit

/// Reads Apple Health. Nothing is written unless the owner adds a reading and asks for it to be saved there.
public final class HealthKitSource: HealthSource {
    static let page = 5000
    public let name = "Apple Health"
    let store = HKHealthStore()
    public init() {}

    public static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    // MARK: Types

    /// Nil when this version of iOS does not have the type.
    public static func sampleType(_ metric: Metric) -> HKSampleType? {
        guard let apple = metric.apple else { return nil }
        return switch apple {
        case .quantity: HKObjectType.quantityType(forIdentifier: HKQuantityTypeIdentifier(rawValue: apple.identifier))
        case .category, .sleep: HKObjectType.categoryType(forIdentifier: HKCategoryTypeIdentifier(rawValue: apple.identifier))
        }
    }
    /// An unknown unit would stop the app, so the unit tests check every one on a simulator.
    static func unit(_ metric: Metric) -> (HKUnit, Double)? {
        if case .quantity(_, let unit, let scale)? = metric.apple { (HKUnit(from: unit), scale) } else { nil }
    }

    // MARK: Access

    public func requestAccess(to metrics: [Metric]) async throws {
        guard Self.isAvailable else { throw HKError(.errorHealthDataUnavailable) }
        var types = Set<HKObjectType>(metrics.compactMap(Self.sampleType))
        types.insert(HKCharacteristicType(.dateOfBirth))
        types.insert(HKCharacteristicType(.biologicalSex))
        types.insert(HKObjectType.workoutType())
        for name in Self.heartNotices.keys { HKObjectType.categoryType(forIdentifier: HKCategoryTypeIdentifier(rawValue: name)).map { _ = types.insert($0) } }
        try await store.requestAuthorization(toShare: [], read: types)
    }

    public func profile() async throws -> Profile {
        // Each throws when access is off or nothing is set, which is the same as unknown.
        let born = (try? store.dateOfBirthComponents()).flatMap { c -> Day? in
            guard let y = c.year, let m = c.month, let d = c.day else { return nil }
            return Day(y, m, d)
        }
        let sex: Sex? = switch try? store.biologicalSex().biologicalSex { case .female: .female; case .male: .male; default: nil }
        return Profile(born: born, sex: sex)
    }

    // MARK: Reading

    public func firstRecord(of metric: Metric) async throws -> Date? {
        guard let type = Self.sampleType(metric) else { return nil }
        let query = HKSampleQueryDescriptor(predicates: [.sample(type: type)], sortDescriptors: [SortDescriptor(\.startDate)], limit: 1)
        return try await query.result(for: store).first?.startDate
    }

    public func changes(to metric: Metric, since data: Data?) async throws -> Changes {
        guard let type = Self.sampleType(metric) else { return Changes(scope: .days([]), anchor: data ?? Data()) }
        let now = Date()
        guard let data, var state = SyncState.read(data), let start = try NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: state.anchor) else {
            // The place is marked before history is read, so nothing recorded meanwhile is missed.
            // Asking only about the last day keeps Apple from handing over years of samples to mark it.
            let recent = HKQuery.predicateForSamples(withStart: now.addingTimeInterval(-86_400), end: nil)
            let mark = try await HKAnchoredObjectQueryDescriptor(predicates: [.sample(type: type, predicate: recent)], anchor: nil).result(for: store).newAnchor
            return Changes(scope: .everything, anchor: try SyncState(anchor: Self.data(mark), fullOn: now).data())
        }

        var anchor = start, days = Set<Day>(), removed = false
        while true {
            let found = try await HKAnchoredObjectQueryDescriptor(predicates: [.sample(type: type)], anchor: anchor, limit: Self.page).result(for: store)
            for sample in found.addedSamples {
                // The day beside is included too, in case the phone has since changed time zone.
                days.formUnion((Day(sample.startDate, in: .current) - 1)...(Day(sample.endDate, in: .current) + 1))
            }
            removed = removed || !found.deletedObjects.isEmpty
            anchor = found.newAnchor
            if found.addedSamples.count + found.deletedObjects.count < Self.page { break }
        }
        state.anchor = try Self.data(anchor)
        let scope = state.scope(changed: days, removed: removed, now: now, today: Day(now, in: .current))
        return Changes(scope: scope, anchor: try state.data())
    }
    private static func data(_ anchor: HKQueryAnchor) throws -> Data { try NSKeyedArchiver.archivedData(withRootObject: anchor, requiringSecureCoding: true) }

    public func readings(of metric: Metric, in span: DateInterval) async throws -> [Reading] {
        guard let type = Self.sampleType(metric) else { return [] }
        let within = HKQuery.predicateForSamples(withStart: span.start, end: span.end)
        let query = HKSampleQueryDescriptor(predicates: [.sample(type: type, predicate: within)], sortDescriptors: [SortDescriptor(\.startDate)])
        return try await query.result(for: store).compactMap { sample in
            guard let value = Self.value(sample, metric) else { return nil }
            return Reading(id: sample.uuid, metric: metric.id, value: value, start: sample.startDate, end: sample.endDate, source: Self.source(sample))
        }
    }

    private static func value(_ sample: HKSample, _ metric: Metric) -> Double? {
        switch metric.apple {
        case .quantity:
            guard let (unit, scale) = unit(metric), let sample = sample as? HKQuantitySample, sample.quantity.is(compatibleWith: unit) else { return nil }
            return sample.quantity.doubleValue(for: unit) * scale
        case .category(let name, let counting):
            guard let sample = sample as? HKCategorySample, AppleType.happened(name, value: sample.value) else { return nil }
            return counting == .minutes ? sample.endDate.timeIntervalSince(sample.startDate) / 60 : 1
        case .sleep, nil: return nil
        }
    }

    static func source(_ sample: HKObject) -> Source {
        let revision = sample.sourceRevision, id = revision.source.bundleIdentifier
        let typed = sample.metadata?[HKMetadataKeyWasUserEntered] as? Bool == true
        let product = revision.productType ?? "", isApple = id.hasPrefix("com.apple.health")
        let kind: Source.Kind = typed ? .typedIn : isApple && product.hasPrefix("Watch") ? .watch : isApple && product.hasPrefix("iPhone") ? .phone : .app
        return Source(id: id, name: revision.source.name, kind: kind)
    }

    public func sleep(in span: DateInterval) async throws -> [SleepSegment] {
        let within = HKQuery.predicateForSamples(withStart: span.start, end: span.end)
        let query = HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: within)], sortDescriptors: [SortDescriptor(\.startDate)])
        return try await query.result(for: store).compactMap { sample in
            let stage: SleepStage? = switch HKCategoryValueSleepAnalysis(rawValue: sample.value) {
            case .inBed: .inBed
            case .awake: .awake
            case .asleepCore: .core
            case .asleepDeep: .deep
            case .asleepREM: .rem
            case .asleepUnspecified: .asleep
            default: nil
            }
            return stage.map { SleepSegment(stage: $0, start: sample.startDate, end: sample.endDate, source: Self.source(sample)) }
        }
    }

    /// Apple's own daily figures, so they match the Health app. Counting overlapping devices is Apple's work here.
    public func totals(of metric: Metric, days: ClosedRange<Day>, zones: TimeZoneHistory) async throws -> [DailySummary]? {
        // A nightly reading spans midnight, and Apple would file it under the evening before.
        guard !metric.isNightly, let type = Self.sampleType(metric) as? HKQuantityType, let (unit, scale) = Self.unit(metric) else { return nil }
        let adds = type.aggregationStyle == .cumulative
        guard adds == (metric.rule == .total) else { return nil }
        var found: [DailySummary] = []
        for run in zones.runs(days) {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = run.zone
            let start = run.days.lowerBound.start(in: run.zone), end = run.days.upperBound.next.start(in: run.zone)
            let within = HKQuery.predicateForSamples(withStart: start, end: end)
            let query = HKStatisticsCollectionQueryDescriptor(predicate: .quantitySample(type: type, predicate: within),
                                                              options: adds ? .cumulativeSum : [.discreteAverage, .discreteMin, .discreteMax],
                                                              anchorDate: start, intervalComponents: DateComponents(calendar: calendar, timeZone: run.zone, day: 1))
            let collection = try await query.result(for: store)
            func read(_ quantity: HKQuantity?) -> Double? { quantity.map { $0.doubleValue(for: unit) * scale } }
            for item in collection.statistics() {
                // A sample that crosses midnight can bring the day before with it, and only part of that day.
                let day = Day(item.startDate, in: run.zone)
                guard run.days.contains(day), let value = read(adds ? item.sumQuantity() : item.averageQuantity()) else { continue }
                found.append(DailySummary(metric: metric.id, day: day, value: value, low: read(item.minimumQuantity()) ?? value, high: read(item.maximumQuantity()) ?? value, count: 0))
            }
        }
        return found
    }

    // MARK: Adding

    public func canSave(_ metric: Metric) -> Bool {
        if metric == .sleep { return true }
        guard metric.canBeTyped || metric == .diastolic, case .quantity = metric.apple else { return false }
        return Self.sampleType(metric) != nil
    }

    public func save(_ readings: [Reading]) async throws {
        let samples = readings.compactMap { reading -> HKQuantitySample? in
            guard let metric = Metric.byID[reading.metric], let type = Self.sampleType(metric) as? HKQuantityType, let (unit, scale) = Self.unit(metric) else { return nil }
            return HKQuantitySample(type: type, quantity: HKQuantity(unit: unit, doubleValue: reading.value / scale), start: reading.start, end: reading.end,
                                    metadata: [HKMetadataKeyWasUserEntered: true])
        }
        guard samples.count == readings.count, let first = samples.first else { throw SourceProblem.readOnly }
        // Asked only now, the first time something is saved.
        try await store.requestAuthorization(toShare: Set(samples.map(\.quantityType)), read: [])
        if samples.count == 2, readings[0].metric == Metric.systolic.id {
            try await store.save(HKCorrelation(type: HKCorrelationType(.bloodPressure), start: first.startDate, end: first.endDate, objects: Set(samples)))
        } else {
            try await store.save(samples)
        }
    }

    public func saveSleep(_ span: DateInterval) async throws {
        let type = HKCategoryType(.sleepAnalysis)
        try await store.requestAuthorization(toShare: [type], read: [])
        try await store.save(HKCategorySample(type: type, value: HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue, start: span.start, end: span.end,
                                              metadata: [HKMetadataKeyWasUserEntered: true]))
    }

    public func delete(_ reading: Reading) async throws {
        guard let type = Metric.byID[reading.metric].flatMap(Self.sampleType) else { throw SourceProblem.readOnly }
        _ = try await store.deleteObjects(of: type, predicate: HKQuery.predicateForObject(with: reading.id))
    }
}
#endif
