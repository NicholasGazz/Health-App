import Foundation
@testable import HealthCore

let sydney = TimeZone(identifier: "Australia/Sydney")!
let perth = TimeZone(identifier: "Australia/Perth")!

/// A moment written as local wall-clock time, so tests read the way a person would say it.
func at(_ text: String, _ zone: TimeZone = sydney) -> Date {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = zone
    f.dateFormat = "yyyy-MM-dd HH:mm"
    return f.date(from: text)!
}

let watch = Source(id: "watch", name: "Watch", kind: .watch)
let phone = Source(id: "phone", name: "Phone", kind: .phone)
let other = Source(id: "other", name: "Sleep app", kind: .app)

func reading(_ metric: Metric, _ value: Double, _ start: String, _ end: String? = nil, from source: Source = watch,
             zone: TimeZone = sydney) -> Reading {
    Reading(metric: metric.id, value: value, start: at(start, zone), end: at(end ?? start, zone), source: source)
}

func sleep(_ stage: SleepStage, _ start: String, _ end: String, from source: Source = watch) -> SleepSegment {
    SleepSegment(stage: stage, start: at(start), end: at(end), source: source)
}
