import Foundation

/// A run of daily summaries packed into 32 bytes each, so ten years of history loads quickly.
public enum SummaryBlock {
    private static let row = 32

    public static func encode(_ days: [DailySummary]) -> Data {
        var data = Data(capacity: days.count * row)
        for d in days {
            let number = UInt64(UInt32(bitPattern: Int32(clamping: d.day.ordinal))) << 32 | UInt64(UInt32(clamping: d.count))
            for bits in [number, d.value.bitPattern, d.low.bitPattern, d.high.bitPattern] {
                withUnsafeBytes(of: bits.littleEndian) { data.append(contentsOf: $0) }
            }
        }
        return data
    }

    /// Empty when the data is damaged, so the days are read from the source again.
    public static func decode(_ data: Data, metric: MetricID) -> [DailySummary] {
        guard data.count % row == 0 else { return [] }
        return data.withUnsafeBytes { bytes in
            stride(from: 0, to: bytes.count, by: row).map { at in
                func bits(_ i: Int) -> UInt64 { UInt64(littleEndian: bytes.loadUnaligned(fromByteOffset: at + i * 8, as: UInt64.self)) }
                return DailySummary(metric: metric, day: Day(ordinal: Int(Int32(bitPattern: UInt32(bits(0) >> 32)))), value: Double(bitPattern: bits(1)),
                                    low: Double(bitPattern: bits(2)), high: Double(bitPattern: bits(3)), count: Int(UInt32(truncatingIfNeeded: bits(0))))
            }
        }
    }
}

/// How far a metric has been read from Apple Health.
///
/// Apple says when a reading was removed but not which day it was on. Recent days are checked straight away,
/// and everything is checked again at most once a week.
public struct SyncState: Codable, Equatable, Sendable {
    static let recentDays = 60
    static let fullCheckGap: TimeInterval = 7 * 86_400
    public var anchor: Data
    var fullOn: Date
    var owesFull = false

    public init(anchor: Data, fullOn: Date) { self.anchor = anchor; self.fullOn = fullOn }

    public mutating func scope(changed: Set<Day>, removed: Bool, now: Date, today: Day) -> Changes.Scope {
        if removed { owesFull = true }
        if owesFull, now.timeIntervalSince(fullOn) >= Self.fullCheckGap {
            owesFull = false
            fullOn = now
            return .everything
        }
        return .days(removed ? changed.union((0..<Self.recentDays).map { today - $0 }) : changed)
    }
    public func data() throws -> Data { try JSONEncoder().encode(self) }
    public static func read(_ data: Data) -> SyncState? { try? JSONDecoder().decode(SyncState.self, from: data) }
}
