#if canImport(HealthKit)
import Foundation
import HealthCore
import HealthKit

extension HealthKitSource {
    static let heartNotices = [
        "HKCategoryTypeIdentifierIrregularHeartRhythmEvent": "Irregular rhythm notice", "HKCategoryTypeIdentifierHighHeartRateEvent": "High heart rate notice",
        "HKCategoryTypeIdentifierLowHeartRateEvent": "Low heart rate notice", "HKCategoryTypeIdentifierLowCardioFitnessEvent": "Low cardio fitness notice",
        "HKCategoryTypeIdentifierHypertensionEvent": "Possible high blood pressure notice",
    ]
    private static let soundNotices = [
        "HKCategoryTypeIdentifierEnvironmentalAudioExposureEvent": "Loud surroundings", "HKCategoryTypeIdentifierHeadphoneAudioExposureEvent": "Loud headphones",
    ]
    private static let mobilityNotices = ["HKCategoryTypeIdentifierAppleWalkingSteadinessEvent": "Walking steadiness notice"]
    private static let cycleEvents = [
        "HKCategoryTypeIdentifierMenstrualFlow": "Period", "HKCategoryTypeIdentifierIntermenstrualBleeding": "Spotting",
        "HKCategoryTypeIdentifierOvulationTestResult": "Ovulation test", "HKCategoryTypeIdentifierCervicalMucusQuality": "Cervical mucus",
        "HKCategoryTypeIdentifierPregnancyTestResult": "Pregnancy test", "HKCategoryTypeIdentifierProgesteroneTestResult": "Progesterone test",
        "HKCategoryTypeIdentifierPregnancy": "Pregnancy", "HKCategoryTypeIdentifierLactation": "Breastfeeding", "HKCategoryTypeIdentifierContraceptive": "Contraceptive",
        "HKCategoryTypeIdentifierIrregularMenstrualCycles": "Irregular cycle notice", "HKCategoryTypeIdentifierInfrequentMenstrualCycles": "Infrequent period notice",
        "HKCategoryTypeIdentifierProlongedMenstrualPeriods": "Long period notice", "HKCategoryTypeIdentifierPersistentIntermenstrualBleeding": "Ongoing spotting notice",
    ]
    private static func categories(_ names: some Sequence<String>) -> [HKCategoryType] {
        names.compactMap { HKObjectType.categoryType(forIdentifier: HKCategoryTypeIdentifier(rawValue: $0)) }
    }

    private static func names(_ kind: RecordKind) -> [String: String]? {
        switch kind {
        case .heartNotices: heartNotices
        case .soundNotices: soundNotices
        case .mobilityNotices: mobilityNotices
        case .cycle: cycleEvents
        default: nil
        }
    }

    public func requestRecords(_ kind: RecordKind) async throws {
        let types: Set<HKObjectType>
        switch kind {
        case .workouts: types = [HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.heartRate), HKQuantityType(.distanceWalkingRunning)]
        case .ecg: types = [HKObjectType.electrocardiogramType()]
        case .hearingTests: types = [HKObjectType.audiogramSampleType()]
        case .stateOfMind: types = [HKObjectType.stateOfMindType()]
        case .questionnaires: types = [HKScoredAssessmentType(.GAD7), HKScoredAssessmentType(.PHQ9)]
        case .vision:
            // Apple asks about each prescription and each medicine by itself.
            try await store.requestPerObjectReadAuthorization(for: HKObjectType.visionPrescriptionType(), predicate: nil)
            return
        case .medications:
            if #available(iOS 26.0, macOS 26.0, *) {
                try await store.requestPerObjectReadAuthorization(for: HKObjectType.userAnnotatedMedicationType(), predicate: nil)
            }
            return
        case .heartNotices, .soundNotices, .mobilityNotices, .cycle: types = Set(Self.categories((Self.names(kind) ?? [:]).keys))
        }
        try await store.requestAuthorization(toShare: [], read: types)
    }

    public func records(_ kind: RecordKind, in span: DateInterval) async throws -> [HealthRecord] {
        let within = HKQuery.predicateForSamples(withStart: span.start, end: span.end)
        func read(_ type: HKSampleType) async throws -> [HKSample] {
            try await HKSampleQueryDescriptor(predicates: [.sample(type: type, predicate: within)], sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)]).result(for: store)
        }
        func record(_ sample: HKSample, _ title: String, _ facts: [HealthRecord.Fact] = [], strength: Bool = false) -> HealthRecord {
            HealthRecord(id: sample.uuid, kind: kind, title: title, start: sample.startDate, end: sample.endDate, facts: facts, source: Self.source(sample).name, isStrength: strength)
        }

        switch kind {
        case .workouts:
            return try await read(HKObjectType.workoutType()).compactMap { $0 as? HKWorkout }.map { workout in
                var facts = [HealthRecord.Fact("Duration", ValueFormat.duration(workout.duration / 60).text)]
                func add(_ name: String, _ metric: Metric, _ quantity: HKQuantity?) {
                    guard let quantity, let (unit, scale) = Self.unit(metric) else { return }
                    facts.append(.init(name, ValueFormat(metric).text(quantity.doubleValue(for: unit) * scale)))
                }
                add("Active energy", .activeEnergy, workout.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity())
                add("Distance", .distance, workout.statistics(for: HKQuantityType(.distanceWalkingRunning))?.sumQuantity())
                add("Average heart rate", .heartRate, workout.statistics(for: HKQuantityType(.heartRate))?.averageQuantity())
                let type = workout.workoutActivityType, strength = [.traditionalStrengthTraining, .functionalStrengthTraining, .coreTraining].contains(type)
                return record(workout, Self.name(type), facts, strength: strength)
            }

        case .ecg:
            return try await read(HKObjectType.electrocardiogramType()).compactMap { $0 as? HKElectrocardiogram }.map { ecg in
                let result = switch ecg.classification {
                case .sinusRhythm: "Sinus rhythm"
                case .atrialFibrillation: "Atrial fibrillation"
                case .inconclusiveLowHeartRate: "Inconclusive, low heart rate"
                case .inconclusiveHighHeartRate: "Inconclusive, high heart rate"
                case .inconclusivePoorReading: "Poor recording"
                case .inconclusiveOther: "Inconclusive"
                default: "No result"
                }
                let beats = ecg.averageHeartRate.map { [HealthRecord.Fact("Average heart rate", "\(Int($0.doubleValue(for: HKUnit(from: "count/min")).rounded())) bpm")] } ?? []
                return record(ecg, result, beats)
            }

        case .hearingTests:
            return try await read(HKObjectType.audiogramSampleType()).compactMap { $0 as? HKAudiogramSample }.map { test in
                let unit = HKUnit.decibelHearingLevel()
                let facts = test.sensitivityPoints.map { point in
                    func side(_ quantity: HKQuantity?) -> String { quantity.map { "\(Int($0.doubleValue(for: unit).rounded()))" } ?? "none" }
                    return HealthRecord.Fact("\(Int(point.frequency.doubleValue(for: .hertz()))) Hz", "Left \(side(point.leftEarSensitivity)), right \(side(point.rightEarSensitivity)) dBHL")
                }
                return record(test, "Hearing test", facts)
            }

        case .stateOfMind:
            return try await read(HKObjectType.stateOfMindType()).compactMap { $0 as? HKStateOfMind }.map { mood in
                let feeling = switch mood.valenceClassification {
                case .veryUnpleasant: "Very unpleasant"
                case .unpleasant: "Unpleasant"
                case .slightlyUnpleasant: "Slightly unpleasant"
                case .neutral: "Neutral"
                case .slightlyPleasant: "Slightly pleasant"
                case .pleasant: "Pleasant"
                case .veryPleasant: "Very pleasant"
                @unknown default: "Logged"
                }
                return record(mood, feeling, [.init("Kind", mood.kind == .dailyMood ? "Mood for the day" : "How you felt then")])
            }

        case .questionnaires:
            let anxiety = try await read(HKScoredAssessmentType(.GAD7)).compactMap { $0 as? HKGAD7Assessment }.map { test in
                let risk = switch test.risk { case .noneToMinimal: "None to minimal"; case .mild: "Mild"; case .moderate: "Moderate"; case .severe: "Severe"; @unknown default: "" }
                return record(test, "Anxiety questionnaire (GAD-7)", [.init("Score", "\(test.score) of 21"), .init("Apple’s result", risk)])
            }
            let mood = try await read(HKScoredAssessmentType(.PHQ9)).compactMap { $0 as? HKPHQ9Assessment }.map { test in
                let risk = switch test.risk {
                case .noneToMinimal: "None to minimal"; case .mild: "Mild"; case .moderate: "Moderate"; case .moderatelySevere: "Moderately severe"; case .severe: "Severe"
                @unknown default: ""
                }
                return record(test, "Depression questionnaire (PHQ-9)", [.init("Score", "\(test.score) of 27"), .init("Apple’s result", risk)])
            }
            return (anxiety + mood).sorted { $0.start > $1.start }

        case .vision:
            return try await read(HKObjectType.visionPrescriptionType()).compactMap { $0 as? HKVisionPrescription }.map { sheet in
                let ends = sheet.expirationDate.map { [HealthRecord.Fact("Expires", $0.formatted(date: .abbreviated, time: .omitted))] } ?? []
                return record(sheet, sheet.prescriptionType == .contacts ? "Contact lenses" : "Glasses", ends)
            }

        case .medications:
            guard #available(iOS 26.0, macOS 26.0, *) else { return [] }
            let list = try await HKUserAnnotatedMedicationQueryDescriptor(predicate: nil, limit: nil).result(for: store)
            let names = Dictionary(list.map { ($0.medication.identifier, $0.nickname ?? $0.medication.displayText) }, uniquingKeysWith: { a, _ in a })
            return try await read(HKObjectType.medicationDoseEventType()).compactMap { $0 as? HKMedicationDoseEvent }.compactMap { dose in
                guard let name = names[dose.medicationConceptIdentifier] else { return nil }
                let what: String? = switch dose.logStatus { case .taken: "Taken"; case .skipped: "Skipped"; default: nil }
                return what.map { record(dose, name, [.init("Logged as", $0)]) }
            }

        case .heartNotices, .soundNotices, .mobilityNotices, .cycle:
            var found: [HealthRecord] = []
            for (identifier, title) in Self.names(kind) ?? [:] {
                guard let type = Self.categories([identifier]).first else { continue }
                // A type never asked for cannot be read. The others still can.
                let samples = (try? await read(type)) ?? []
                found += samples.compactMap { $0 as? HKCategorySample }.map { record($0, title, Self.detail(identifier, $0.value)) }
            }
            return found.sorted { $0.start > $1.start }
        }
    }

    /// Values from Apple's HKCategoryValue lists.
    private static func detail(_ identifier: String, _ value: Int) -> [HealthRecord.Fact] {
        let names: [Int: String]
        switch identifier.replacingOccurrences(of: "HKCategoryTypeIdentifier", with: "") {
        case "MenstrualFlow": names = [1: "Unspecified", 2: "Light", 3: "Medium", 4: "Heavy", 5: "None"]
        case "OvulationTestResult": names = [1: "Negative", 2: "LH surge", 3: "Indeterminate", 4: "Oestrogen surge"]
        case "PregnancyTestResult", "ProgesteroneTestResult": names = [1: "Negative", 2: "Positive", 3: "Indeterminate"]
        case "CervicalMucusQuality": names = [1: "Dry", 2: "Sticky", 3: "Creamy", 4: "Watery", 5: "Egg white"]
        default: names = [:]
        }
        return names[value].map { [.init("Result", $0)] } ?? []
    }

    private static func name(_ type: HKWorkoutActivityType) -> String {
        switch type {
        case .walking: "Walk"
        case .running: "Run"
        case .cycling: "Ride"
        case .hiking: "Hike"
        case .swimming: "Swim"
        case .traditionalStrengthTraining: "Strength training"
        case .functionalStrengthTraining: "Functional strength"
        case .coreTraining: "Core training"
        case .highIntensityIntervalTraining: "High intensity intervals"
        case .elliptical: "Elliptical"
        case .rowing: "Rowing"
        case .stairClimbing: "Stair climber"
        case .stairs: "Stairs"
        case .yoga: "Yoga"
        case .pilates: "Pilates"
        case .mindAndBody: "Mind and body"
        case .flexibility: "Stretching"
        case .cooldown: "Cool down"
        case .mixedCardio: "Mixed cardio"
        case .crossTraining: "Cross training"
        case .jumpRope: "Skipping"
        case .kickboxing: "Kickboxing"
        case .boxing: "Boxing"
        case .martialArts: "Martial arts"
        case .cardioDance, .socialDance: "Dance"
        case .golf: "Golf"
        case .tennis: "Tennis"
        case .tableTennis: "Table tennis"
        case .badminton: "Badminton"
        case .squash: "Squash"
        case .pickleball: "Pickleball"
        case .basketball: "Basketball"
        case .soccer: "Football"
        case .australianFootball: "Australian football"
        case .rugby: "Rugby"
        case .cricket: "Cricket"
        case .volleyball: "Volleyball"
        case .climbing: "Climbing"
        case .surfingSports: "Surfing"
        case .paddleSports: "Paddling"
        case .sailing: "Sailing"
        case .waterFitness: "Water fitness"
        case .underwaterDiving: "Diving"
        case .downhillSkiing: "Skiing"
        case .crossCountrySkiing: "Cross-country skiing"
        case .snowboarding: "Snowboarding"
        case .skatingSports: "Skating"
        case .equestrianSports: "Horse riding"
        case .bowling: "Bowling"
        case .taiChi: "Tai chi"
        case .barre: "Barre"
        case .swimBikeRun: "Multisport"
        case .wheelchairWalkPace: "Wheelchair, walk pace"
        case .wheelchairRunPace: "Wheelchair, run pace"
        default: "Workout"
        }
    }
}
#endif
