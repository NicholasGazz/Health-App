// How often each trend rule speaks up on invented data. Run: swift run -c release trend-check
import Foundation
import HealthCore

let metric = Metric("sleep", "Sleep", .minutes, .night(.asleep), .absolute(20))
let runs = CommandLine.arguments.dropFirst().first.flatMap(Int.init) ?? 1500

/// Nightly spread 45 min, 10% of nights missing, 5% odd nights, each night a little like the last.
func series(_ days: Int, _ seed: UInt64, odd: Double = 0.05, _ change: (Int) -> Double) -> DailySeries {
    var r = SeededRandom(seed &* 7919 &+ 13), e = r.normal(0, 45)
    let values = (0..<days).map { i -> Double? in
        e = 0.3 * e + r.normal(0, 45 * 0.9539)
        let extra = r.fraction() < odd ? r.normal(0, 135) : 0
        return r.fraction() < 0.1 ? nil : 420 + e + extra + change(days - 1 - i)
    }
    return DailySeries(first: Day(2026, 12, 24) - (days - 1), values: values)
}

func name(_ kind: Finding.Kind) -> String {
    switch kind {
    case .change: "change"
    case .jump: "jump"
    case .run: "run"
    case .moreVariable: "more variable"
    case .drift: "drift"
    case .sameTimeLastYear: "last year"
    case .season: "season"
    case .lowestWeek, .highestWeek: "record"
    }
}

/// `change` is given days before the end, so 0 is the last day.
func measure(_ title: String, view: Int, days: Int, k: Double = 1, odd: Double = 0.05, _ change: @escaping @Sendable (Int) -> Double) {
    var counts: [String: Int] = [:]
    let engine = TrendEngine(metric: metric, strictness: k)
    let lock = NSLock()
    nonisolated(unsafe) var shared = counts
    DispatchQueue.concurrentPerform(iterations: runs) { i in
        let found = engine.findings(series(days, UInt64(i), odd: odd, change), view: view)
        lock.lock(); defer { lock.unlock() }
        for f in found { shared["\(name(f.kind))\(f.label.map { ", \($0.rawValue)" } ?? "")", default: 0] += 1 }
    }
    counts = shared
    let text = counts.sorted { $0.key < $1.key }.map { "\($0.key) \(String(format: "%.1f", 100 * Double($0.value) / Double(runs)))%" }
    print("  view \(view): \(text.isEmpty ? "nothing" : text.joined(separator: "; "))")
}

print("NOTHING CHANGED (every label here is a false alarm)")
for view in TrendEngine.periods { measure("", view: view, days: 800) { _ in 0 } }
print("NOTHING CHANGED, and no odd nights")
for view in [3, 14] { measure("", view: view, days: 800, odd: 0) { _ in 0 } }
print("LAST NIGHT 150 MIN SHORT")
measure("", view: 7, days: 800, odd: 0) { $0 == 0 ? -150 : 0 }
print("SPREAD DOUBLES (via alternating nights) FOR THE PERIOD")
for view in [14, 30, 90] { measure("", view: view, days: 800) { $0 < view ? ($0 % 2 == 0 ? 75 : -75) : 0 } }
print("SLOW DRIFT OF 40 MIN OVER THE YEAR")
measure("", view: 365, days: 365) { -40 * Double($0) / 365 }
print("SEASONAL SWING OF 40 MIN, LOWEST TO HIGHEST")
measure("", view: 365, days: 800) { 20 * cos(2 * .pi * Double($0) / 365.25) }
print("40 MIN LOWER THAN THIS TIME LAST YEAR")
measure("", view: 365, days: 800) { $0 < 120 ? -40 : 0 }

print("LINKS")
for (title, share) in [("unrelated", 0.0), ("weak real link, 0.3", 0.3), ("clear real link, 0.5", 0.5)] {
    var text: [String] = []
    for days in [90, 180, 365] {
        let found = (0..<runs).filter { i in
            let c = series(days, UInt64(i + 900_000)) { _ in 0 }, a = series(days, UInt64(i)) { _ in 0 }, b = series(days, UInt64(i + 500_000)) { _ in 0 }
            func mix(_ x: DailySeries) -> DailySeries {
                DailySeries(first: x.first, values: zip(x.values, c.values).map { x, c in x.flatMap { x in c.map { (x - 420) * (1 - share).squareRoot() + ($0 - 420) * share.squareRoot() } } })
            }
            return MetricLink.between(share == 0 ? a : mix(a), share == 0 ? b : mix(b), days: days) != nil
        }.count
        text.append("\(days) days \(String(format: "%.2f", 100 * Double(found) / Double(runs)))%")
    }
    print("  \(title): \(text.joined(separator: "; "))")
}

let ten = series(3650, 1) { _ in 0 }, clock = ContinuousClock(), engine = TrendEngine(metric: metric)
print("SPEED, ten years of one metric")
for view in TrendEngine.periods { print("  view \(view): \(clock.measure { for _ in 0..<20 { _ = engine.findings(ten, view: view) } } / 20)") }
