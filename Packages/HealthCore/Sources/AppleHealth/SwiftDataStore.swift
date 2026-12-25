#if canImport(SwiftData)
import Foundation
import HealthCore
import SwiftData

/// One metric's daily summaries for one calendar year, packed by `SummaryBlock`.
@Model final class YearRow {
    @Attribute(.unique) var key: String
    var metric: String
    var year: Int
    var days: Data
    init(metric: String, year: Int, days: Data) { key = "\(metric) \(year)"; self.metric = metric; self.year = year; self.days = days }
}

@Model final class AnchorRow {
    @Attribute(.unique) var metric: String
    var anchor: Data
    init(metric: String, anchor: Data) { self.metric = metric; self.anchor = anchor }
}

@Model final class CorrectionRow {
    @Attribute(.unique) var reading: UUID
    var metric: String
    var encoded: Data
    init(_ correction: Correction) throws { reading = correction.reading; metric = correction.metric.rawValue; encoded = try JSONEncoder().encode(correction) }
}

@ModelActor public actor SwiftDataStore: SummaryStore {
    public static func open(at url: URL) throws -> SwiftDataStore {
        let configuration = ModelConfiguration(url: url, cloudKitDatabase: .none)
        return SwiftDataStore(modelContainer: try ModelContainer(for: YearRow.self, AnchorRow.self, CorrectionRow.self, configurations: configuration))
    }

    private func rows(_ metric: MetricID, _ days: ClosedRange<Day>) throws -> [YearRow] {
        let name = metric.rawValue, first = days.lowerBound.parts.year, last = days.upperBound.parts.year
        return try modelContext.fetch(FetchDescriptor<YearRow>(predicate: #Predicate { $0.metric == name && $0.year >= first && $0.year <= last }, sortBy: [SortDescriptor(\.year)]))
    }

    public func summaries(of metric: MetricID, in days: ClosedRange<Day>) throws -> [DailySummary] {
        try rows(metric, days).flatMap { SummaryBlock.decode($0.days, metric: metric) }.filter { days.contains($0.day) }
    }

    public func replace(_ metric: MetricID, days: ClosedRange<Day>, with summaries: [DailySummary]) throws {
        var waiting = Dictionary(grouping: summaries, by: { $0.day.parts.year })
        for row in try rows(metric, days) {
            let kept = SummaryBlock.decode(row.days, metric: metric).filter { !days.contains($0.day) }
            let all = (kept + (waiting.removeValue(forKey: row.year) ?? [])).sorted { $0.day < $1.day }
            if all.isEmpty { modelContext.delete(row) } else { row.days = SummaryBlock.encode(all) }
        }
        for (year, days) in waiting { modelContext.insert(YearRow(metric: metric.rawValue, year: year, days: SummaryBlock.encode(days.sorted { $0.day < $1.day }))) }
        try modelContext.save()
    }

    private func anchorRow(_ metric: MetricID) throws -> AnchorRow? {
        let name = metric.rawValue
        return try modelContext.fetch(FetchDescriptor<AnchorRow>(predicate: #Predicate { $0.metric == name })).first
    }
    public func anchor(for metric: MetricID) throws -> Data? { try anchorRow(metric)?.anchor }
    public func setAnchor(_ anchor: Data?, for metric: MetricID) throws {
        switch (try anchorRow(metric), anchor) {
        case (let row?, let anchor?): row.anchor = anchor
        case (let row?, nil): modelContext.delete(row)
        case (nil, let anchor?): modelContext.insert(AnchorRow(metric: metric.rawValue, anchor: anchor))
        case (nil, nil): return
        }
        try modelContext.save()
    }

    public func corrections(for metric: MetricID) throws -> [Correction] {
        let name = metric.rawValue
        return try modelContext.fetch(FetchDescriptor<CorrectionRow>(predicate: #Predicate { $0.metric == name })).map { try JSONDecoder().decode(Correction.self, from: $0.encoded) }
    }
    public func save(_ correction: Correction) throws {
        try removeRow(correction.reading)
        modelContext.insert(try CorrectionRow(correction))
        try modelContext.save()
    }
    public func removeCorrection(of reading: UUID) throws {
        try removeRow(reading)
        try modelContext.save()
    }
    private func removeRow(_ reading: UUID) throws {
        for row in try modelContext.fetch(FetchDescriptor<CorrectionRow>(predicate: #Predicate { $0.reading == reading })) { modelContext.delete(row) }
    }
}
#endif
