import Foundation
import HealthCore

/// The newest value of a metric, ready to show.
public struct Latest: Hashable, Sendable {
    public var day: Day
    public var value: Double
    public var parts: ValueFormat.Parts
    /// Such as "Last night" or "Mon 29 Jun".
    public var when: String
    /// A daily total that is still rising.
    public var soFar: Bool
    /// Nil while a total is still rising towards a guideline.
    public var assessment: Assessment?
}

public struct ShownFinding: Hashable, Sendable, Identifiable {
    public var metric: Metric
    public var finding: Finding
    public var text: FindingText
    public var id: String { "\(metric.id.rawValue) \(text.sentence)" }
}

public struct TrendRow: Hashable, Sendable, Identifiable {
    public enum Direction: String, Sendable { case up = "Up", down = "Down", steady = "Steady", tooFew = "Too few" }
    public var period: Int
    public var change: String
    public var direction: Direction
    public var label: Finding.Label?
    /// Oldest first.
    public var pattern: [Double?]
    public var recorded = 0
    public var needed = 0
    public var id: Int { period }
    public var name: String { period == 365 ? "1 year" : "\(period) days" }
}

public struct ShownLink: Hashable, Sendable, Identifiable {
    public var a: MetricID
    public var b: MetricID
    public var link: MetricLink
    public var id: String { a.rawValue + " " + b.rawValue }
}

extension AppModel {
    /// Remembers a result until readings or settings change.
    private func remembered<T: Sendable>(_ key: String, _ work: () -> T) -> T {
        // Touching these makes a screen redraw when either changes, even when the answer comes from the cache.
        _ = stored.count; _ = document
        // Unwrapped first, or a missing answer would look like a remembered "nothing".
        if let found = cache[key], let typed = found as? T { return typed }
        let made = work()
        cache[key] = made
        return made
    }

    // MARK: Values

    public func metric(_ id: MetricID) -> Metric? { document.metric(id) }
    public func name(_ id: MetricID) -> String { metric(id).map(document.name) ?? "" }
    public func shortName(_ id: MetricID) -> String { metric(id).map(document.shortName) ?? "" }
    public func format(_ metric: Metric) -> ValueFormat { document.format(metric) }
    public var person: Person { profile.person(on: today) }

    public func summaries(_ id: MetricID) -> [DailySummary] {
        if let formula = document.custom.first(where: { $0.id == id })?.formula {
            return remembered("formula \(id.rawValue)") {
                formula.series(for: id, Dictionary(uniqueKeysWithValues: formula.metrics.compactMap { input in self.series(input).map { (input, $0) } }))
            }
        }
        let own = stored[id] ?? []
        guard id == Metric.bodyMassIndex.id else { return own }
        return remembered("bmi") {
            let recorded = Set(own.map(\.day))
            let derived = Derived.bodyMassIndex(weights: self.stored[Metric.weight.id] ?? [], heights: self.stored[Metric.height.id] ?? []).filter { !recorded.contains($0.day) }
            return (own + derived).sorted { $0.day < $1.day }
        }
    }

    /// Nil without a date of birth, or when no heart rate was recorded during it.
    public func effort(in workout: HealthRecord) async -> WorkoutEffort? {
        let zones = device.zones, day = Day(workout.start, in: zones.zone(at: workout.start))
        let recorded = (try? await readings(Metric.heartRate.id, days: day...Day(workout.end, in: zones.zone(at: workout.end)))) ?? []
        return WorkoutEffort(recorded.map(\.reading), from: workout.start, to: workout.end, age: profile.person(on: day).age)
    }
    public var cycleEstimate: CycleEstimate { CycleEstimate.from(summaries(Metric.menstrualFlow.id).map(\.day), today: today) }

    /// Up to today, or up to the last finished day for finding trends. Nil when nothing is recorded.
    public func series(_ id: MetricID, forTrends: Bool = false) -> DailySeries? {
        remembered("series \(id.rawValue) \(forTrends)") { () -> DailySeries? in
            guard let metric = self.metric(id) else { return nil }
            let last = forTrends ? TrendEngine(metric: metric).lastUsableDay(today: self.today) : self.today
            let days = self.summaries(id).filter { $0.day <= last }
            return days.isEmpty ? nil : DailySeries(days, through: last)
        }
    }

    public func assess(_ metric: Metric, _ value: Double) -> Assessment { GuidelineBook.standard.assess(metric.id, value, for: person) }
    public func guideline(_ id: MetricID) -> Guideline? { GuidelineBook.standard.guideline(for: id, person: person) }
    /// The main one first, then everything else published that applies.
    public func guidelines(_ id: MetricID) -> [Guideline] { GuidelineBook.standard.guidelines(for: id, person: person) }

    public func latest(_ id: MetricID) -> Latest? {
        guard let metric = metric(id), let last = summaries(id).last(where: { $0.day <= today }) else { return nil }
        return shown(metric, last)
    }
    public func shown(_ metric: Metric, _ summary: DailySummary) -> Latest {
        let soFar = metric.needsFullDay && summary.day == today
        var parts = format(metric).parts(summary.value), assessment: Assessment? = assess(metric, summary.value)
        if let other = metric.pairedWith.flatMap(self.metric), let second = summaries(other.id).last(where: { $0.day == summary.day }) {
            parts.number += "/" + format(other).parts(second.value).number
            let paired = assess(other, second.value)
            if let first = assessment, paired.status.concern > first.status.concern { assessment = paired }
        }
        if soFar, assessment?.status != .within { assessment = nil }
        let when = summary.day == today ? (metric.isNightly ? "Last night" : soFar ? "Today so far" : "Today")
            : summary.day == today - 1 && !metric.isNightly ? "Yesterday" : summary.day.withWeekday
        return Latest(day: summary.day, value: summary.value, parts: parts, when: when, soFar: soFar, assessment: assessment)
    }

    /// The typical day over a period, such as "7 h 0 min".
    public func usual(_ id: MetricID, days: Int = 30) -> Double? {
        let recorded = series(id, forTrends: true)?.window(endingOn: series(id, forTrends: true)!.last, days: days).compactMap { $0 } ?? []
        return recorded.count >= min(7, days) ? typical(recorded) : nil
    }

    public func plot(_ id: MetricID, _ timeframe: Timeframe, end: Day, from: Day? = nil) -> MetricPlot? {
        guard let metric = metric(id), let series = series(id) else { return nil }
        return remembered("plot \(id.rawValue) \(timeframe.rawValue) \(end.ordinal) \(from?.ordinal ?? 0)") {
            let guide = self.guideline(id)
            let band = guide?.band ?? guide?.typical.map { GuidelineBand(low: $0.lowerBound, high: $0.upperBound) }
            return MetricPlot(series, metric: metric, timeframe: timeframe, end: end, from: from, band: band, format: self.format(metric))
        }
    }

    // MARK: Scores

    private func empty() -> DailySeries { DailySeries(first: today, values: [nil]) }

    public func sleepScore(on day: Day? = nil) -> SleepScore? {
        let day = day ?? today
        guard document.settings.sleepScore || document.settings.readiness else { return nil }
        return remembered("sleep score \(day.ordinal)") { () -> SleepScore? in
            guard let asleep = self.series(Metric.sleep.id), let awake = self.series(Metric.timeAwake.id),
                  let bed = self.series(Metric.bedtime.id), let wake = self.series(Metric.wakeTime.id) else { return nil }
            return SleepScore.on(day, asleep: asleep, awake: awake, bedtime: bed, wakeTime: wake, age: self.person.age)
        }
    }
    public func readiness(on day: Day? = nil) -> Readiness? {
        let day = day ?? today
        guard document.settings.readiness else { return nil }
        return remembered("readiness \(day.ordinal)") { () -> Readiness? in
            guard let pulse = self.series(Metric.restingHeartRate.id) else { return nil }
            return Readiness.on(day, sleepScore: self.sleepScore(on: day).map { Double($0.total) }, pulse: pulse,
                                variability: self.series(Metric.overnightHRV.id) ?? self.empty(), activeEnergy: self.series(Metric.activeEnergy.id) ?? self.empty())
        }
    }
    private var ageReadings: HealthAge.Readings {
        HealthAge.Readings(fitness: series(Metric.cardioFitness.id) ?? empty(), pulse: series(Metric.restingHeartRate.id) ?? empty(),
                           sleep: series(Metric.sleep.id) ?? empty(), variability: series(Metric.allDayHRV.id) ?? empty())
    }
    /// Worked out each Monday, so it does not move from day to day.
    public func healthAge() -> HealthAge.Result {
        remembered("health age") {
            let monday = self.today.startOfWeek(on: 1)
            let result = HealthAge.on(monday, born: self.profile.born, sex: self.profile.sex, self.ageReadings)
            // Someone who has just started would otherwise wait up to a week.
            if case .missing = result { return HealthAge.on(self.today, born: self.profile.born, sex: self.profile.sex, self.ageReadings) }
            return result
        }
    }
    public func healthAgeHistory() -> [(day: Day, result: HealthAge)] {
        remembered("health age history") { HealthAge.history(through: self.today, weeks: 26, born: self.profile.born, sex: self.profile.sex, self.ageReadings) }
    }
    public func scoreHistory(_ score: Score, days: Int) -> DailySeries {
        DailySeries(first: today - (days - 1), values: ((today - (days - 1))...today).map { day in
            switch score {
            case .sleep: sleepScore(on: day).map { Double($0.total) }
            case .readiness: readiness(on: day).map { Double($0.total) }
            case .healthAge: nil
            }
        })
    }

    // MARK: Trends

    public func trendRows(_ id: MetricID) -> [TrendRow] {
        guard let metric = metric(id), let series = series(id, forTrends: true) else { return [] }
        return remembered("rows \(id.rawValue)") {
            let engine = TrendEngine(metric: metric, sensitivity: self.document.sensitivity(id)), format = self.format(metric)
            return [3, 7, 14, 30, 90, 365].map { period in
                let step = max(1, Int((Double(period) / 8).rounded()))
                let pattern: [Double?] = stride(from: 2 * period - step, through: 0, by: -step).map { back in
                    let part = series.window(endingOn: series.last - back, days: step).compactMap { $0 }
                    return part.isEmpty ? nil : typical(part)
                }
                switch engine.compare(series, period: period) {
                case .notEnough(let recorded, let needed):
                    return TrendRow(period: period, change: "", direction: .tooFew, pattern: pattern, recorded: recorded, needed: needed)
                case .compared(let c):
                    return TrendRow(period: period, change: format.change(c.change), direction: c.label == nil ? .steady : c.change > 0 ? .up : .down, label: c.label, pattern: pattern)
                }
            }
        }
    }

    /// Ranked across all of these metrics. Worked out away from the screen, because it reads years of history.
    /// `through` is the last day of an earlier period, using only what was known by then.
    public func findings(_ ids: [MetricID], view: Int, through end: Day? = nil) async -> [ShownFinding] {
        let past = end.flatMap { $0 < today ? $0 : nil }
        let key = "findings \(ids.map(\.rawValue).joined(separator: ",")) \(view) \(past?.ordinal ?? 0)"
        if let found = cache[key] as? [ShownFinding] { return found }
        let work = ids.compactMap { id -> (Metric, DailySeries, Sensitivity, String, ValueFormat)? in
            guard let metric = metric(id), let all = series(id, forTrends: true), let series = past.map({ all.through($0) }) ?? all else { return nil }
            return (metric, series, document.sensitivity(id), document.name(metric), format(metric))
        }
        let found = await Task.detached(priority: .userInitiated) {
            let info = Dictionary(work.map { ($0.0.id, $0) }, uniquingKeysWith: { a, _ in a })
            let all = work.flatMap { TrendEngine(metric: $0.0, sensitivity: $0.2).findings($0.1, view: view) }
            return Finding.ranked(all).map { ShownFinding(metric: info[$0.metric]!.0, finding: $0, text: FindingText($0, name: info[$0.metric]!.3, format: info[$0.metric]!.4, isPast: past != nil)) }
        }.value
        cache[key] = found
        return found
    }

    public func links(_ ids: [MetricID]) async -> [ShownLink] {
        // Parts of one night, and copies of one sensor, always move together and would only be clutter.
        let work = ids.compactMap { id -> (Metric, DailySeries)? in
            guard let metric = metric(id), let series = series(id, forTrends: true) else { return nil }
            return (metric, series)
        }
        return await Task.detached(priority: .userInitiated) {
            work.indices.flatMap { i in
                work[(i + 1)...].compactMap { other in
                    MetricLink.between(work[i].1, other.1, days: 180).map { ShownLink(a: work[i].0.id, b: other.0.id, link: $0) }
                }
            }.sorted { $0.link.strength > $1.link.strength }
        }.value
    }

    // MARK: Workouts

    public var strengthDaysThisWeek: Int {
        let monday = today.startOfWeek(on: document.settings.weekStart), zone = device.zones.zone(on: today)
        return Set(workouts.filter(\.isStrength).map { Day($0.start, in: zone) }.filter { $0 >= monday && $0 <= today }).count
    }

    // MARK: Alerts and reports

    public var allTabMetrics: [MetricID] {
        var seen = Set<MetricID>()
        return (document.pinned + document.unpinned).flatMap(\.metrics).filter { seen.insert($0).inserted }
    }

    /// Everything not yet acknowledged. Readings that may need care are always included, even with alerts off.
    public func newAlerts() -> [HealthAlert] {
        guard !isSample else { return [] }
        return remembered("alerts") {
            self.stored.keys.sorted { $0.rawValue < $1.rawValue }.flatMap { id -> [HealthAlert] in
                guard let metric = self.metric(id), let series = self.series(id) else { return [] }
                let newest = self.summaries(id).last { $0.day <= self.today }
                return HealthAlert.check(series, latest: newest, metric: metric, style: self.document.style(id), person: self.person, sensitivity: self.document.sensitivity(id),
                                         today: self.today, name: self.document.name(metric), format: self.format(metric))
            }
        }.filter { ($0.urgent != nil || document.settings.alerts) && !device.told.contains($0.key) }
    }
    public var urgent: HealthAlert? { newAlerts().first { $0.urgent != nil } }
    public func acknowledge(_ alerts: [HealthAlert]) { tell(alerts.map(\.key)) }

    private var reportItems: [WeeklyReport.Item] {
        allTabMetrics.compactMap { id in
            guard let metric = metric(id), let series = series(id) else { return nil }
            return WeeklyReport.Item(metric: metric, name: document.name(metric), format: format(metric), series: series)
        }
    }
    public func weeklyReport() -> WeeklyReport { WeeklyReport.make(today: today, weekStart: document.settings.weekStart, reportItems, person: person) }

    public func spreadsheet(_ ids: [MetricID], days: ClosedRange<Day>) -> String {
        CSV.daily(ids.compactMap { id in metric(id).map { (document.name($0), format($0), summaries(id).filter { days.contains($0.day) }) } })
    }

    // MARK: Widgets

    /// Metrics and scores from the first tab, in card order.
    public func widgetSnapshot() -> WidgetSnapshot {
        let cards = document.pinned.first.map(document.visibleCards) ?? []
        let items = cards.compactMap { card -> WidgetSnapshot.Item? in
            switch card.content {
            case .metric(let id):
                guard let metric = metric(id), let latest = latest(id) else { return nil }
                return WidgetSnapshot.Item(id: id.rawValue, name: shortName(id), value: latest.parts.text, when: latest.when, symbol: metric.symbol,
                                           tint: card.tint ?? document.style(id).tint ?? metric.category.tint, recent: series(id)?.window(endingOn: today, days: 14) ?? [])
            case .score(let score):
                guard let total = score == .sleep ? sleepScore()?.total : score == .readiness ? readiness()?.total : nil else { return nil }
                return WidgetSnapshot.Item(id: score.rawValue, name: score.name, value: "\(total) of 100", when: "Today", symbol: score.symbol, tint: card.tint ?? score.tint,
                                           recent: scoreHistory(score, days: 14).values)
            default: return nil
            }
        }
        return WidgetSnapshot(day: today, isSample: isSample, items: Array(items.prefix(6)))
    }

    // MARK: Search

    private static let otherWords: [MetricID: String] = [
        Metric.restingHeartRate.id: "pulse beats", Metric.heartRate.id: "pulse beats", Metric.overnightHRV.id: "variability", Metric.allDayHRV.id: "variability",
        Metric.cardioFitness.id: "vo2 max", Metric.systolic.id: "bp hypertension systolic", Metric.weight.id: "mass scale", Metric.bodyMassIndex.id: "bmi",
        Metric.bloodOxygen.id: "spo2 saturation", Metric.activeEnergy.id: "calories burned", Metric.bloodGlucose.id: "sugar diabetes", Metric.steps.id: "walking",
    ]
    public func search(_ text: String) -> (metrics: [Metric], tabs: [TabPage], notes: [Note]) {
        let words = text.lowercased().split(separator: " ").map(String.init)
        guard !words.isEmpty else { return ([], [], []) }
        func has(_ parts: String...) -> Bool { let all = parts.joined(separator: " ").lowercased(); return words.allSatisfy(all.contains) }
        let hidden = document.settings.hiddenCategories
        return ((Metric.all.filter { !hidden.contains($0.category) } + document.custom.map(\.metric))
                    .filter { has($0.name, $0.shortName, document.name($0), $0.category.rawValue, Self.otherWords[$0.id] ?? "") },
                document.tabs.filter { has($0.name) }, document.notes.filter { has($0.text, $0.tags.joined(separator: " ")) })
    }
}

extension GuidelineStatus {
    /// Which of two statuses to show for a pair of readings.
    var concern: Int { switch self { case .noGuideline: 0; case .within: 1; case .note: 2; case .slightlyOutside, .outside: 3; case .wellOutside: 4 } }
}
