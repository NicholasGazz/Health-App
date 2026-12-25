import Foundation
import HealthKit
import Observation

/// Runs the three Phase 0 checks: did the entitlement survive signing, did the
/// permission sheet appear, and what is the latest sample.
@MainActor @Observable
final class HealthProbe {
    enum SignatureResult: Equatable {
        case present
        case missing
        case unreadable(String)
    }

    enum SheetResult: Equatable {
        case notAsked
        case shown
        case answeredEarlier
        case failed(String)
    }

    enum SampleResult: Equatable {
        case notRead
        case found(steps: Double, ended: Date, source: String)
        case none
        case failed(String)
    }

    enum Verdict {
        case ready, works, blocked, unclear
    }

    private(set) var signature: SignatureResult = .unreadable("Not checked yet.")
    private(set) var profile: SignatureReader.Profile?
    private(set) var sheet: SheetResult = .notAsked
    private(set) var sample: SampleResult = .notRead
    private(set) var isWorking = false

    private let store = HKHealthStore()
    private let steps = HKQuantityType(.stepCount)

    init() {
        readSignature()
    }

    var verdict: Verdict {
        if case .found = sample { return .works }
        if signature == .missing { return .blocked }
        if case .failed = sheet { return .blocked }
        return sheet == .notAsked ? .ready : .unclear
    }

    private func readSignature() {
        do {
            guard let url = Bundle.main.executableURL else { throw SignatureReader.Failure.noSignature }
            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            #if targetEnvironment(simulator)
            let found = try SignatureReader.simulatorEntitlements(inExecutable: data)
            #else
            let found = try SignatureReader.entitlements(inExecutable: data)
            #endif
            signature = found.hasHealthKit ? .present : .missing
        } catch {
            signature = .unreadable(error.localizedDescription)
        }

        if let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
           let data = try? Data(contentsOf: url) {
            profile = SignatureReader.profile(data)
        }
    }

    func run() async {
        isWorking = true
        defer { isWorking = false }

        guard HKHealthStore.isHealthDataAvailable() else {
            sheet = .failed("Health is not available on this device.")
            return
        }

        do {
            let before = try await store.statusForAuthorizationRequest(toShare: writeTypes, read: [steps])
            try await store.requestAuthorization(toShare: writeTypes, read: [steps])
            let after = try await store.statusForAuthorizationRequest(toShare: writeTypes, read: [steps])
            switch (before, after) {
            case (.unnecessary, _): sheet = .answeredEarlier
            case (_, .unnecessary): sheet = .shown
            default: sheet = .failed("iOS did not record an answer to the request.")
            }
        } catch {
            sheet = .failed(error.localizedDescription)
            return
        }

        await seedSimulatorSample()
        await readLatestSample()
    }

    private func readLatestSample() async {
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: steps)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        do {
            guard let latest = try await query.result(for: store).first else {
                sample = .none
                return
            }
            sample = .found(steps: latest.quantity.doubleValue(for: .count()),
                            ended: latest.endDate,
                            source: latest.sourceRevision.source.name)
        } catch {
            sample = .failed(error.localizedDescription)
        }
    }

    // MARK: Simulator-only sample, so CI can check that a reading is displayed

    private var writeTypes: Set<HKSampleType> {
        #if DEBUG && targetEnvironment(simulator)
        [steps]
        #else
        []
        #endif
    }

    private func seedSimulatorSample() async {
        #if DEBUG && targetEnvironment(simulator)
        let now = Date.now
        try? await store.save(HKQuantitySample(type: steps,
                                               quantity: HKQuantity(unit: .count(), doubleValue: 1234),
                                               start: now.addingTimeInterval(-600), end: now))
        #endif
    }

    // MARK: Report

    /// Safe to paste into a chat: it says whether a reading came back, not what it was.
    var report: String {
        let device = ProcessInfo.processInfo.operatingSystemVersion
        let lines = [
            "Health access test, version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?")",
            "iPhone model: \(Self.modelIdentifier)",
            "iOS: \(device.majorVersion).\(device.minorVersion).\(device.patchVersion)",
            "Entitlement in signature: \(describe(signature))",
            "Entitlement in profile: \(profile.map { $0.hasHealthKit ? "present" : "missing" } ?? "no profile found")",
            "Signature expires: \(profile?.expires?.formatted(date: .abbreviated, time: .omitted) ?? "unknown")",
            "Permission sheet: \(describe(sheet))",
            "Latest step sample: \(describe(sample))"
        ]
        return lines.joined(separator: "\n")
    }

    private func describe(_ result: SignatureResult) -> String {
        switch result {
        case .present: "present"
        case .missing: "missing"
        case .unreadable(let reason): "could not be read (\(reason))"
        }
    }

    private func describe(_ result: SheetResult) -> String {
        switch result {
        case .notAsked: "not requested yet"
        case .shown: "shown and answered"
        case .answeredEarlier: "not shown, already answered earlier"
        case .failed(let reason): "failed (\(reason))"
        }
    }

    private func describe(_ result: SampleResult) -> String {
        switch result {
        case .notRead: "not read"
        case .found: "returned (value left out of this report)"
        case .none: "no data available, or access is off"
        case .failed(let reason): "failed (\(reason))"
        }
    }

    private static var modelIdentifier: String {
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}
