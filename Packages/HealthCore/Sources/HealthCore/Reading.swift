import Foundation

/// Where a reading came from.
public struct Source: Hashable, Codable, Sendable {
    public enum Kind: Int, Codable, Sendable, Comparable {
        case watch, phone, app, typedIn
        public static func < (a: Kind, b: Kind) -> Bool { a.rawValue < b.rawValue }
    }
    public var id: String
    public var name: String
    public var kind: Kind
    public init(id: String, name: String, kind: Kind) { self.id = id; self.name = name; self.kind = kind }
}

public struct Reading: Hashable, Codable, Sendable, Identifiable {
    public var id: UUID
    public var metric: MetricID
    /// In the metric's stored unit.
    public var value: Double
    public var start: Date
    public var end: Date
    public var source: Source

    public init(id: UUID = UUID(), metric: MetricID, value: Double, start: Date, end: Date, source: Source) {
        self.id = id; self.metric = metric; self.value = value; self.start = start; self.end = end; self.source = source
    }
}

public enum SleepStage: String, Codable, Sendable, CaseIterable {
    case inBed, awake, asleep, core, deep, rem
    public var isAsleep: Bool { self != .inBed && self != .awake }
}

public struct SleepSegment: Hashable, Codable, Sendable {
    public var stage: SleepStage
    public var start: Date
    public var end: Date
    public var source: Source
    public init(stage: SleepStage, start: Date, end: Date, source: Source) {
        self.stage = stage; self.start = start; self.end = end; self.source = source
    }
}
