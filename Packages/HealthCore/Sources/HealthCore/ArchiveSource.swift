import Foundation

/// Readings from an Apple Health export file, kept in small files on the phone.
///
/// The folder holds one file of 32-byte rows for each metric, in start order: value, start, end and source number.
public struct ArchiveSource: HealthSource {
    struct Index: Codable {
        struct Entry: Codable { var file: String; var count: Int; var longest: Double }
        var exportedOn: Date
        var sources: [Source]
        /// By Apple type name. Several of our metrics can share one.
        var types: [String: Entry]
        var workouts: [HealthRecord]
        var profile: Profile
    }
    static let row = 32

    public let name = "Apple Health export file"
    public let folder: URL
    let index: Index
    public var exportedOn: Date { index.exportedOn }
    public var person: Profile { index.profile }

    public init(folder: URL) throws {
        self.folder = folder
        index = try JSONDecoder().decode(Index.self, from: Data(contentsOf: folder.appending(path: "index.json")))
    }

    public func requestAccess(to metrics: [Metric]) async throws {}
    public func profile() async throws -> Profile { index.profile }

    /// The file never changes, so the only news is a newer import.
    public func changes(to metric: Metric, since anchor: Data?) async throws -> Changes {
        let now = Data("export \(index.exportedOn.timeIntervalSince1970)".utf8)
        return Changes(scope: anchor == now ? .days([]) : .everything, anchor: now)
    }

    static func typeName(_ metric: Metric) -> String? {
        switch metric.apple {
        case .quantity(let name, _, _), .category(let name, _): name
        case .sleep: "sleepAnalysis"
        case nil: nil
        }
    }

    public func firstRecord(of metric: Metric) async throws -> Date? {
        guard let name = Self.typeName(metric), let rows = try rows(name), rows.count > 0 else { return nil }
        return Date(timeIntervalSince1970: rows.start(0))
    }

    public func readings(of metric: Metric, in span: DateInterval) async throws -> [Reading] {
        guard let name = Self.typeName(metric), name != "sleepAnalysis", let rows = try rows(name) else { return [] }
        return rows.touching(span).map { i in
            let value = rows.value(i), start = rows.start(i), end = rows.end(i), source = rows.source(i)
            let counted = if case .category(_, let counting) = metric.apple { counting == .minutes ? (end - start) / 60 : value } else { value }
            return Reading(id: Self.identity(name, value, start, end, index.sources[source].name), metric: metric.id, value: counted,
                           start: Date(timeIntervalSince1970: start), end: Date(timeIntervalSince1970: end), source: index.sources[source])
        }
    }

    public func sleep(in span: DateInterval) async throws -> [SleepSegment] {
        guard let rows = try rows("sleepAnalysis") else { return [] }
        return rows.touching(span).map { i in
            SleepSegment(stage: SleepStage.allCases[Int(rows.value(i))], start: Date(timeIntervalSince1970: rows.start(i)),
                         end: Date(timeIntervalSince1970: rows.end(i)), source: index.sources[rows.source(i)])
        }
    }

    public func records(_ kind: RecordKind, in span: DateInterval) async throws -> [HealthRecord] {
        kind == .workouts ? index.workouts.filter { $0.end >= span.start && $0.start <= span.end }.sorted { $0.start > $1.start } : []
    }

    /// The same reading has the same identity after a later import, so corrections still apply.
    private static func identity(_ type: String, _ value: Double, _ start: Double, _ end: Double, _ source: String) -> UUID {
        var a: UInt64 = 0xCBF2_9CE4_8422_2325, b: UInt64 = 0x9E37_79B9_7F4A_7C15
        for byte in "\(type)|\(value.bitPattern)|\(start.bitPattern)|\(end.bitPattern)|\(source)".utf8 {
            a = (a ^ UInt64(byte)) &* 0x100_0000_01B3
            b = (b &+ UInt64(byte)) &* 0xD6E8_FEB8_6659_FD93 ^ (b >> 29)
        }
        return withUnsafeBytes(of: (a, b)) { UUID(uuid: $0.load(as: uuid_t.self)) }
    }

    private func rows(_ name: String) throws -> Rows? {
        guard let entry = index.types[name] else { return nil }
        return Rows(data: try Data(contentsOf: folder.appending(path: entry.file), options: .mappedIfSafe), count: entry.count, longest: entry.longest)
    }

    private struct Rows {
        var data: Data, count: Int, longest: Double
        private func number(_ i: Int, _ field: Int) -> Double {
            data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: i * ArchiveSource.row + field * 8, as: Double.self) }
        }
        func value(_ i: Int) -> Double { number(i, 0) }
        func start(_ i: Int) -> Double { number(i, 1) }
        func end(_ i: Int) -> Double { number(i, 2) }
        func source(_ i: Int) -> Int { Int(number(i, 3)) }

        func touching(_ span: DateInterval) -> [Int] {
            let from = span.start.timeIntervalSince1970, to = span.end.timeIntervalSince1970
            var low = 0, high = count
            while low < high {
                let middle = (low + high) / 2
                if start(middle) < from - longest { low = middle + 1 } else { high = middle }
            }
            var found: [Int] = []
            while low < count, start(low) <= to {
                if end(low) >= from { found.append(low) }
                low += 1
            }
            return found
        }
    }
}

/// Reads export.xml a piece at a time, because the file can be several gigabytes.
public struct ExportImporter: Sendable {
    public enum Problem: Error, Equatable { case notAnExport }
    let piece: Int
    public init(piece: Int = 1 << 20) { self.piece = piece }

    /// Replaces the folder only after the whole file has been read. Progress runs from 0 to 1.
    public func run(_ file: URL, into folder: URL, progress: @Sendable (Double) async -> Void) async throws -> ArchiveSource {
        let files = FileManager.default, working = folder.deletingLastPathComponent().appending(path: "import-\(UUID().uuidString)")
        try files.createDirectory(at: working, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: working) }
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        let size = Double(max(1, try handle.seekToEnd()))
        try handle.seek(toOffset: 0)

        var writer = Writer(folder: working), rest = [UInt8](), done = 0.0, sawExport = false
        while let next = try handle.read(upToCount: piece), !next.isEmpty {
            try Task.checkCancellation()
            rest += next
            done += Double(next.count)
            var used = 0
            try rest.withUnsafeBufferPointer { bytes in
                while let element = Element(bytes, from: used) {
                    used = element.end
                    if element.name == "HealthData" { sawExport = true }
                    // Nothing before the first real element looks like an export, so stop early on another kind of file.
                    if !sawExport, element.name == "html" || element.name == "ClinicalDocument" { throw Problem.notAnExport }
                    try writer.take(element)
                }
            }
            rest.removeFirst(used)
            await progress(min(done / size, 1))
        }
        guard sawExport else { throw Problem.notAnExport }
        try writer.finish()
        if files.fileExists(atPath: folder.path) { try files.removeItem(at: folder) }
        try files.moveItem(at: working, to: folder)
        return try ArchiveSource(folder: folder)
    }

    /// One opening tag with its attributes.
    struct Element {
        var name: String
        var end: Int
        private var attributes: [(key: Range<Int>, value: Range<Int>)] = []
        private let bytes: UnsafeBufferPointer<UInt8>

        init?(_ bytes: UnsafeBufferPointer<UInt8>, from: Int) {
            self.bytes = bytes
            var i = from
            while i < bytes.count {
                guard let open = bytes[i...].firstIndex(of: UInt8(ascii: "<")), open + 1 < bytes.count else { return nil }
                let first = bytes[open + 1]
                guard first != UInt8(ascii: "/"), first != UInt8(ascii: "!"), first != UInt8(ascii: "?") else { i = open + 1; continue }
                var j = open + 1
                while j < bytes.count, !Self.endsName(bytes[j]) { j += 1 }
                let nameEnd = j
                var key = j..<j
                while j < bytes.count {
                    let c = bytes[j]
                    if c == UInt8(ascii: ">") {
                        name = String(decoding: bytes[(open + 1)..<nameEnd], as: UTF8.self)
                        end = j + 1
                        return
                    }
                    if c == UInt8(ascii: "\"") {
                        guard let close = bytes[(j + 1)...].firstIndex(of: UInt8(ascii: "\"")) else { return nil }
                        attributes.append((key, (j + 1)..<close))
                        j = close + 1
                    } else if Self.endsName(c) || c == UInt8(ascii: "=") {
                        j += 1
                    } else {
                        let start = j
                        while j < bytes.count, !Self.endsName(bytes[j]), bytes[j] != UInt8(ascii: "=") { j += 1 }
                        key = start..<j
                    }
                }
                return nil // The rest of this tag is in the next piece.
            }
            return nil
        }
        private static func endsName(_ c: UInt8) -> Bool { c <= 32 || c == UInt8(ascii: ">") || c == UInt8(ascii: "/") }

        subscript(_ key: StaticString) -> String? {
            guard let range = range(key) else { return nil }
            let text = String(decoding: bytes[range], as: UTF8.self)
            guard text.contains("&") else { return text }
            return [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&apos;", "'"), ("&#39;", "'"), ("&amp;", "&")].reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
        }
        private func range(_ key: StaticString) -> Range<Int>? {
            attributes.first { a in
                a.key.count == key.utf8CodeUnitCount && zip(a.key, 0..<key.utf8CodeUnitCount).allSatisfy { bytes[$0] == key.utf8Start[$1] }
            }?.value
        }

        /// Dates look like 2026-06-01 08:00:00 +1000. Read by hand because a large file has millions of them.
        func date(_ key: StaticString) -> Double? {
            guard let r = range(key), r.count == 25 else { return nil }
            func digits(_ from: Int, _ count: Int) -> Int {
                (from..<(from + count)).reduce(0) { $0 * 10 + Int(bytes[r.lowerBound + $1]) - 48 }
            }
            let day = Day(digits(0, 4), digits(5, 2), digits(8, 2)).ordinal
            let offset = (digits(21, 2) * 3600 + digits(23, 2) * 60) * (bytes[r.lowerBound + 20] == UInt8(ascii: "-") ? -1 : 1)
            return Double(day * 86_400 + digits(11, 2) * 3600 + digits(14, 2) * 60 + digits(17, 2) - offset)
        }
    }

    private struct Writer {
        let folder: URL
        var exportedOn = Date(timeIntervalSince1970: 0), profile = Profile()
        var sources: [Source] = [], sourceNumbers: [String: Int] = [:]
        var workouts: [HealthRecord] = []
        var waiting: [String: [UInt8]] = [:], handles: [String: FileHandle] = [:], counts: [String: Int] = [:]
        /// Type name to the unit it is stored in here.
        let units: [String: DisplayUnit] = Dictionary(Metric.all.compactMap { m in ArchiveSource.typeName(m).map { ($0, m.unit) } }, uniquingKeysWith: { a, _ in a })

        init(folder: URL) { self.folder = folder }

        mutating func take(_ e: Element) throws {
            switch e.name {
            case "Record":
                guard let type = e["type"], let start = e.date("startDate"), let end = e.date("endDate") else { return }
                if type.hasPrefix("HKQuantityTypeIdentifier") {
                    let name = Self.ourName(type.dropFirst(24))
                    guard let unit = units[name], let raw = e["value"].flatMap(Double.init), let value = UnitReader.convert(raw, from: e["unit"] ?? "", to: unit) else { return }
                    try add(name, value, start, end, source(e))
                } else if type == "HKCategoryTypeIdentifierSleepAnalysis" {
                    guard let stage = e["value"].flatMap(Self.stage), let number = SleepStage.allCases.firstIndex(of: stage) else { return }
                    try add("sleepAnalysis", Double(number), start, end, source(e))
                } else if type.hasPrefix("HKCategoryTypeIdentifier") {
                    let name = Self.ourName(type.dropFirst(24)), value = e["value"] ?? ""
                    guard units[name] != nil, !value.hasSuffix("NotPresent"), !value.hasSuffix("None"), !value.hasSuffix("StandHourIdle"), !value.hasSuffix("NoChange") else { return }
                    try add(name, 1, start, end, source(e))
                }
            case "Workout":
                guard let start = e.date("startDate"), let end = e.date("endDate") else { return }
                let name = Self.words((e["workoutActivityType"] ?? "Other").replacingOccurrences(of: "HKWorkoutActivityType", with: ""))
                var facts = [HealthRecord.Fact("Duration", ValueFormat.duration((end - start) / 60).text)]
                // Older exports keep these on the workout itself.
                if let energy = e["totalEnergyBurned"].flatMap(Double.init), energy > 0 { facts.append(.init("Active energy", "\(Int(energy.rounded())) \(e["totalEnergyBurnedUnit"] ?? "kcal")")) }
                workouts.append(HealthRecord(kind: .workouts, title: name, start: Date(timeIntervalSince1970: start), end: Date(timeIntervalSince1970: end),
                                             facts: facts, source: e["sourceName"] ?? "", isStrength: name.contains("strength")))
            case "WorkoutStatistics":
                guard !workouts.isEmpty, let type = e["type"], let sum = e["sum"].flatMap(Double.init), let metric = Metric.all.first(where: {
                    ArchiveSource.typeName($0) == Self.ourName(type.dropFirst(24))
                }), let value = UnitReader.convert(sum, from: e["unit"] ?? "", to: metric.unit) else { return }
                let name = metric.id == Metric.activeEnergy.id ? "Active energy" : metric.name.contains("distance") ? "Distance" : metric.name
                if !workouts[workouts.count - 1].facts.contains(where: { $0.name == name }) {
                    workouts[workouts.count - 1].facts.append(.init(name, ValueFormat(metric).text(value)))
                }
            case "Me":
                if let parts = e["HKCharacteristicTypeIdentifierDateOfBirth"]?.split(separator: "-").compactMap({ Int($0) }), parts.count == 3 { profile.born = Day(parts[0], parts[1], parts[2]) }
                profile.sex = switch e["HKCharacteristicTypeIdentifierBiologicalSex"] { case "HKBiologicalSexFemale": .female; case "HKBiologicalSexMale": .male; default: nil }
            case "ExportDate": exportedOn = e.date("value").map { Date(timeIntervalSince1970: $0) } ?? exportedOn
            default: break
            }
        }

        private mutating func source(_ e: Element) -> Int {
            let name = e["sourceName"] ?? "Unknown"
            if let known = sourceNumbers[name] { return known }
            let device = (name + (e["device"] ?? "") + (e["sourceVersion"] ?? "")).lowercased()
            let kind: Source.Kind = device.contains("watch") ? .watch : device.contains("iphone") ? .phone : name == "Health" ? .typedIn : .app
            sources.append(Source(id: "export." + name, name: name, kind: kind))
            sourceNumbers[name] = sources.count - 1
            return sources.count - 1
        }

        private mutating func add(_ name: String, _ value: Double, _ start: Double, _ end: Double, _ source: Int) throws {
            withUnsafeBytes(of: (value, start, max(start, end), Double(source))) { waiting[name, default: []].append(contentsOf: $0) }
            counts[name, default: 0] += 1
            if waiting[name]!.count >= 1 << 16 { try write(name) }
        }
        private mutating func write(_ name: String) throws {
            if handles[name] == nil {
                let url = folder.appending(path: name + ".rows")
                _ = FileManager.default.createFile(atPath: url.path, contents: nil)
                handles[name] = try FileHandle(forWritingTo: url)
            }
            try handles[name]!.write(contentsOf: Data(waiting[name] ?? []))
            waiting[name] = []
        }

        mutating func finish() throws {
            var types: [String: ArchiveSource.Index.Entry] = [:]
            for name in counts.keys {
                try write(name)
                try handles[name]?.close()
                let url = folder.appending(path: name + ".rows")
                typealias Row = (Double, Double, Double, Double)
                var rows = try Data(contentsOf: url).withUnsafeBytes { Array($0.bindMemory(to: Row.self)) }
                rows.sort { ($0.1, $0.2, $0.3, $0.0) < ($1.1, $1.2, $1.3, $1.0) }
                try rows.withUnsafeBytes { Data($0) }.write(to: url)
                types[name] = .init(file: name + ".rows", count: rows.count, longest: rows.reduce(0) { max($0, $1.2 - $1.1) })
            }
            let index = ArchiveSource.Index(exportedOn: exportedOn, sources: sources, types: types, workouts: workouts, profile: profile)
            try JSONEncoder().encode(index).write(to: folder.appending(path: "index.json"))
        }

        /// StepCount to stepCount, and VO2Max to vo2Max.
        static func ourName(_ apple: Substring) -> String { apple.hasPrefix("VO2") ? "vo2" + apple.dropFirst(3) : apple.prefix(1).lowercased() + apple.dropFirst() }
        static func words(_ name: String) -> String {
            let spaced = name.reduce(into: "") { $0 += $1.isUppercase && !$0.isEmpty ? " " + $1.lowercased() : String($1) }
            return spaced.isEmpty ? "Workout" : spaced
        }
        static func stage(_ value: String) -> SleepStage? {
            switch value.replacingOccurrences(of: "HKCategoryValueSleepAnalysis", with: "") {
            case "InBed": .inBed
            case "Awake": .awake
            case "Asleep", "AsleepUnspecified": .asleep
            case "AsleepCore": .core
            case "AsleepDeep": .deep
            case "AsleepREM": .rem
            default: nil
            }
        }
    }
}

/// Units as Apple writes them in an export, which follow the phone's own settings.
enum UnitReader {
    private static let factors: [String: (kind: String, size: Double)] = {
        var t: [String: (String, Double)] = [:]
        for (u, f) in [("kg", 1.0), ("g", 0.001), ("mg", 1e-6), ("mcg", 1e-9), ("lb", 0.45359237), ("oz", 0.028349523), ("st", 6.35029318)] { t[u] = ("mass", f) }
        for (u, f) in [("km", 1000.0), ("m", 1), ("cm", 0.01), ("mm", 0.001), ("mi", 1609.344), ("ft", 0.3048), ("in", 0.0254), ("yd", 0.9144)] { t[u] = ("length", f) }
        for (u, f) in [("kcal", 1.0), ("Cal", 1), ("kJ", 1 / 4.184), ("cal", 0.001), ("J", 1 / 4184)] { t[u] = ("energy", f) }
        for (u, f) in [("ms", 0.001), ("s", 1.0), ("min", 60), ("hr", 3600)] { t[u] = ("time", f) }
        for (u, f) in [("L", 1.0), ("mL", 0.001), ("fl_oz_us", 0.0295735296), ("fl_oz_imp", 0.0284130625), ("cup_us", 0.2365882365), ("dL", 0.1)] { t[u] = ("volume", f) }
        for (u, f) in [("m/s", 1.0), ("km/hr", 1 / 3.6), ("mi/hr", 0.44704), ("km/h", 1 / 3.6), ("mph", 0.44704), ("ft/s", 0.3048)] { t[u] = ("speed", f) }
        for (u, f) in [("mmHg", 1.0), ("kPa", 7.500617)] { t[u] = ("pressure", f) }
        for (u, f) in [("L/min", 1.0), ("L/s", 60)] { t[u] = ("flow", f) }
        for (u, f) in [("mmol<180.1558800000541>/L", 1.0), ("mmol/L", 1), ("mg/dL", 1 / 18.0156)] { t[u] = ("glucose", f) }
        return t
    }()

    static func convert(_ value: Double, from apple: String, to unit: DisplayUnit) -> Double? {
        switch unit {
        case .percent: return value * 100
        case .celsius: return apple == "degF" ? (value - 32) / 1.8 : value
        default: break
        }
        let ours = ["µg": "mcg", "h": "hr"][unit.symbol] ?? unit.symbol
        guard let from = factors[apple] else {
            // Plain counts, rates, decibels and the like are already in the unit we keep, unless ours can be measured another way.
            return factors[ours] == nil ? value : nil
        }
        guard let to = factors[ours] else { return nil }
        return from.kind == to.kind ? value * from.size / to.size : nil
    }
}
