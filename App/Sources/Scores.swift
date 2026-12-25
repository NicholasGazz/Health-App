import AppState
import HealthCore
import SwiftUI

extension HealthAge.Input {
    var metric: Metric { switch self { case .fitness: .cardioFitness; case .pulse: .restingHeartRate; case .sleep: .sleep; case .variability: .allDayHRV } }
    var kept: String { switch self { case .fitness: "75%"; case .pulse, .sleep: "50%"; case .variability: "25%" } }
}

struct HealthAgeScreen: View {
    @Environment(AppModel.self) private var model
    @State private var history: [(day: Day, value: Double)] = []

    var body: some View {
        Screen(gap: 16) {
            SampleLabel()
            switch model.healthAge() {
            case .missing(let needed):
                EmptyNote(symbol: Score.healthAge.symbol, title: "Not enough data yet", text: "Health Age needs a little more before it can be worked out.")
                ListCard("What is still needed") { ForEach(needed, id: \.self) { Row($0, symbol: "circle.dashed") } }
            case .estimate(let age): estimate(age)
            }
            ListCard {
                LinkRow("How this is calculated", "Inputs, weights, sources and weak points", symbol: "book", tint: Tint.teal.colour, to: .healthAgeHow)
                ScoreSwitch(score: .healthAge)
            }
            Paragraph("A wellness estimate from this app. It is not Apple’s Health Age, a medical result or a prediction of how long you will live. Next update \(next.weekdayName) \(next.long).", 13, Theme.sub)
        }
        .navigationTitle("Health Age").navigationBarTitleDisplayMode(.inline)
        .task { history = model.healthAgeHistory().map { ($0.day, $0.result.years) } }
    }
    private var next: Day { model.today.startOfWeek(on: 1) + 7 }

    @ViewBuilder private func estimate(_ age: HealthAge) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(AgeText.headline(age)).type(34, .bold)
                Text("About \(Int((age.age + age.years).rounded())), and your real age is \(model.person.age ?? Int(age.age))").type(16, .regular, Theme.sub)
            }
            .accessibilityElement(children: .combine)
            AgeRange(age: age)
            HStack { Text(AgeText.range(age)).type(14, .semibold); Spacer(); Text(age.confidence.rawValue).type(14, .semibold, Theme.sub) }
        }
        .card()
        VStack(alignment: .leading, spacing: 6) {
            Heading("What adds or removes years")
            ListCard { ForEach(age.parts, id: \.input) { AgePart(part: $0) } }
        }
        if !age.improvements.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Heading("What would help most")
                ListCard(note: "Estimates across large groups, not a promise for you.") {
                    ForEach(age.improvements, id: \.input) { item in
                        let words = advice(item.input)
                        Row(words.0, words.1, symbol: item.input.metric.symbol, tint: model.tint(item.input.metric.id)) { Text("\(AgeText.signed(item.years)) y").type(16, .semibold) }.accessibilityElement(children: .combine)
                    }
                }
            }
        }
        if history.count > 1 {
            VStack(alignment: .leading, spacing: 6) {
                Heading("History")
                let low = min(-2, (history.map(\.value).min()! / 2).rounded(.down) * 2), high = max(2, (history.map(\.value).max()! / 2).rounded(.up) * 2)
                ScoreChart(points: history, tint: Tint.teal.colour, domain: low...high, marks: Array(stride(from: low, through: high, by: 2)), text: { $0 == 0 ? "0" : String(AgeText.signed($0).dropLast(2)) },
                           spoken: "Health Age difference over \(history.count) weeks, from \(AgeText.signed(history.first!.value)) to \(AgeText.signed(history.last!.value)) years.").card()
            }
        }
    }
    private func advice(_ input: HealthAge.Input) -> (String, String) {
        switch input {
        case .fitness: ("Raise cardio fitness by 3.5", "Regular brisk or hard sessions, built up slowly")
        case .pulse: ("Lower resting heart rate by 5", "Usually follows from better fitness")
        case .sleep: ("Sleep 30 min more a night", "Counts only up to 7 hours")
        case .variability: ("Raise HRV", "Usually follows sleep, exercise and less alcohol")
        }
    }
}

struct AgeRange: View {
    let age: HealthAge
    var body: some View {
        let reach = max(6, (abs(age.years) + age.margin).rounded(.up))
        VStack(spacing: 4) {
            GeometryReader { box in
                let place = { (v: Double) in box.size.width * (min(max(v, -reach), reach) + reach) / (2 * reach) }
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.line).frame(height: 4)
                    Capsule().fill(Tint.teal.colour.opacity(0.45)).frame(width: place(age.years + age.margin) - place(age.years - age.margin), height: 12).offset(x: place(age.years - age.margin))
                    Rectangle().fill(Theme.sub).frame(width: 2, height: 28).offset(x: place(0) - 1)
                    Circle().fill(Theme.text).overlay { Circle().strokeBorder(Theme.card, lineWidth: 3) }.frame(width: 18, height: 18).offset(x: place(age.years) - 9)
                }
                .frame(height: box.size.height)
            }
            .frame(height: 30)
            HStack { Text("\(Int(reach)) younger"); Spacer(); Text("Real age"); Spacer(); Text("\(Int(reach)) older") }.type(12, .regular, Theme.sub)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("\(AgeText.range(age)) years. Best estimate \(AgeText.signed(age.years)).")
    }
}

struct AgePart: View {
    let part: HealthAge.Part
    @Environment(AppModel.self) private var model
    var body: some View {
        let format = ValueFormat(part.input.metric), scale = part.input == .sleep ? 60.0 : 1
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(part.input.rawValue).type(16, .medium)
                Text(part.input == .sleep ? "\(format.text(part.value * scale)), best near 7 h" : "\(format.text(part.value)), typical \(format.parts(part.reference).number)").type(13, .regular, Theme.sub)
            }
            Spacer(minLength: 4)
            Canvas { context, size in
                let middle = size.width / 2, reach = min(abs(part.years), 3) / 3 * middle
                context.fill(Path(CGRect(x: middle - 0.75, y: 0, width: 1.5, height: size.height)), with: .color(Theme.faint))
                context.fill(Path(roundedRect: CGRect(x: part.years < 0 ? middle - reach : middle, y: 4, width: max(2, reach), height: 8), cornerRadius: 3), with: .color(part.years <= 0 ? Tint.teal.colour : Theme.caution))
            }
            .frame(width: 84, height: 16).accessibilityHidden(true)
            Text(abs(part.years) < 0.05 ? "0.0" : AgeText.signed(part.years)).type(16, .semibold).monospacedDigit().frame(minWidth: 40, alignment: .trailing)
        }
        .padding(.vertical, 9).accessibilityElement(children: .combine)
    }
}

struct HealthAgeHowScreen: View {
    private static let inputs: [(HealthAge.Input, String, String, String, String)] = [
        (.fitness, "14% lower risk for each 3.5 mL/kg/min.", "the median for your age and sex, FRIEND registry 2015", "Pooled review, 2024", "Cardio fitness"),
        (.pulse, "9% higher risk for each 10 bpm.", "wearable users your age and sex, Vively 2026", "Zhang, CMAJ, 2016", "Resting heart rate"),
        (.sleep, "6% higher risk for each hour under 7. Long sleep is not penalised.", "7 hours", "Yin, JAHA, 2017", "Sleep"),
        (.variability, "56% higher risk in the lowest quarter. Limited to 0.9 years either way.", "Apple Watch users your age and sex, Vively 2026", "Jarczok, 2022", "HRV"),
    ]
    private static let weak = ["Your watch may read cardio fitness low, which can add about 2 years.", "Smoking, blood pressure, cholesterol, diabetes and weight are not included.",
                               "How much of each effect is kept is a judgement, not a published figure.", "The studies show links across large groups. They cannot promise a result for you."]
    @Environment(AppModel.self) private var model
    var body: some View {
        Screen(gap: 14) {
            Paragraph("Death risk rises about 10% with each year of age. Each input’s published risk is turned into years on that scale, then reduced because the inputs overlap.")
            ForEach(Self.inputs, id: \.4) { input, effect, compared, source, name in
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        Image(systemName: input.metric.symbol).type(17, .medium, model.tint(input.metric.id)).accessibilityHidden(true)
                        Text(name).type(17, .semibold)
                        Spacer()
                        Text("\(input.kept) kept").type(14, .semibold, Theme.sub)
                    }
                    Paragraph(effect, 15)
                    Paragraph("Compared with \(compared)", 14, Theme.sub)
                    SourceLine(source)
                }
                .card()
            }
            Heading("Weak points")
            Bullets(items: Self.weak)
        }
        .navigationTitle("How this is calculated").navigationBarTitleDisplayMode(.inline)
    }
}

struct ScoreSwitch: View {
    let score: Score
    @Environment(AppModel.self) private var model
    var body: some View {
        SwitchRow("Use \(score.name)", "Off hides it everywhere and stops the calculation", isOn: model.scoreBinding(score))
    }
}

extension AppModel {
    func scoreBinding(_ score: Score) -> Binding<Bool> {
        Binding(get: { self.document.settings.isOn(score) }, set: { on in
            self.change(on ? "Turn on \(score.name)" : "Turn off \(score.name)") {
                switch score { case .healthAge: $0.settings.healthAge = on; case .sleep: $0.settings.sleepScore = on; case .readiness: $0.settings.readiness = on }
            }
        })
    }
}

struct ScoreScreen: View {
    let score: Score
    @Environment(AppModel.self) private var model

    private struct Shown { var total: Int; var line: String; var parts: [(name: String, points: Double, most: Double, detail: String)] }
    private var shown: Shown? {
        switch score {
        case .sleep: model.sleepScore().map { s in Shown(total: s.total, line: s.line, parts: s.parts.map { ($0.name.rawValue, $0.points, $0.most, s.detail($0)) }) }
        case .readiness: model.readiness().map { r in Shown(total: r.total, line: r.line, parts: r.parts.map { ($0.name.rawValue, $0.points, $0.name.most, r.detail($0)) }) }
        case .healthAge: nil
        }
    }

    var body: some View {
        let tint = score.tint.colour
        Screen(gap: 16) {
            SampleLabel()
            if !model.document.settings.isOn(score) {
                EmptyNote(symbol: score.symbol, title: "\(score.name) is off", text: "It is hidden everywhere and not calculated.")
            } else if let shown {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 18) { ring(shown, tint); Text(shown.line).type(17, .medium).frame(minWidth: 130, maxWidth: .infinity, alignment: .leading) }
                    VStack(spacing: 14) { ring(shown, tint); Text(shown.line).type(17, .medium) }
                }
                .card(18).accessibilityElement(children: .combine)
                VStack(alignment: .leading, spacing: 6) {
                    Heading("What made this score")
                    ListCard {
                        ForEach(shown.parts, id: \.name) { part in
                            VStack(alignment: .leading, spacing: 7) {
                                HStack { Text(part.name).type(16, .medium); Spacer(); Text("\(Int(part.points.rounded())) of \(Int(part.most))").type(15, .semibold) }
                                Meter(value: part.points / part.most, tint: tint, height: 6)
                                Text(part.detail).type(13, .regular, Theme.sub)
                            }
                            .padding(.vertical, 12).accessibilityElement(children: .combine)
                        }
                    }
                }
                history(tint)
            } else {
                EmptyNote(symbol: score.symbol, title: "Not enough data yet", text: score == .sleep ? "It needs last night’s sleep and at least 7 earlier nights in the fortnight before."
                    : "It needs last night’s sleep score, a resting heart rate for today, and 14 earlier days in the last 28.")
            }
            ListCard {
                LinkRow("How this is calculated", symbol: "book", tint: Tint.teal.colour, to: .scoresHow)
                ForEach(model.document.tabs.filter { $0.cards.contains { $0.content == .score(score) } }) { page in
                    ButtonRow("Remove from \(page.name)", "You can add it back at any time", symbol: "minus.circle") { model.change("Remove \(score.name)") { $0.removeScore(score, from: page.id) } }
                }
                ScoreSwitch(score: score)
            }
            Paragraph(score == .sleep ? "This app’s own score. Apple’s Sleep Score cannot be read by other apps, so the two will differ. Sleep stages are left out because experts have not agreed on targets."
                : "Compares today with your own last 28 days. It describes how you are placed for today. It does not say whether you are healthy.", 13, Theme.sub)
        }
        .navigationTitle(score.name).navigationBarTitleDisplayMode(.inline)
    }

    private func ring(_ shown: Shown, _ tint: Color) -> some View {
        Ring(value: Double(shown.total) / 100, tint: tint, size: 124).overlay {
            VStack(spacing: 0) { Text("\(shown.total)").font(.system(size: 42, weight: .bold)).foregroundStyle(Theme.text); Text("of 100").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.sub) }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("\(shown.total) of 100")
    }

    @ViewBuilder private func history(_ tint: Color) -> some View {
        let series = model.scoreHistory(score, days: 30)
        let points = series.values.enumerated().compactMap { i, v in v.map { (day: series.first + i, value: $0) } }
        if points.count > 1 {
            VStack(alignment: .leading, spacing: 6) {
                Heading("Last 30 days")
                let low = min(40, ((points.map(\.value).min() ?? 40) / 20).rounded(.down) * 20)
                ScoreChart(points: points, tint: tint, domain: low...100, marks: Array(stride(from: low, through: 100, by: 20)),
                           spoken: "\(score.name) over 30 days, from \(Int(points.map(\.value).min()!)) to \(Int(points.map(\.value).max()!)).").card()
            }
        }
    }
}

struct ScoresHowScreen: View {
    private struct Rule: Identifiable { var name: String, points: Int, full: String, none: String, source: String; var id: String { name } }
    private let sleep = [
        Rule(name: "Duration", points: 45, full: "7 to 9 h, or 7 to 8 h from age 65", none: "4 h or less, 12 h or more", source: "Australian 24-hour movement guidelines, March 2026. The zero points are our judgement"),
        Rule(name: "Regularity", points: 35, full: "bedtime and wake time within 30 min of your two-week usual, on average", none: "2 h or more away", source: "Limits are our judgement"),
        Rule(name: "Continuity", points: 20, full: "awake 20 min or less", none: "awake 90 min or more", source: "National Sleep Foundation, 2017. The zero point is our judgement"),
    ]
    private let ready = [
        Rule(name: "Last night’s sleep", points: 35, full: "Sleep score 100", none: "Sleep score 0", source: ""),
        Rule(name: "Resting heart rate", points: 30, full: "at or below your usual", none: "far above your usual", source: ""),
        Rule(name: "Overnight HRV", points: 20, full: "at or above your usual", none: "far below your usual", source: ""),
        Rule(name: "Recent activity", points: 15, full: "close to your last 4 weeks", none: "twice your last 4 weeks", source: ""),
    ]
    var body: some View {
        Screen {
            group("Sleep score", sleep)
            group("Readiness", ready)
            Paragraph("“Usual” means the last 28 days, with at least 14 recorded. The points for Readiness are our judgement. Research on training by HRV shows small benefits, so treat this as a nudge. If HRV or activity is missing, the other parts are scaled up to 100.", 15, Theme.sub)
        }
        .navigationTitle("How scores work").navigationBarTitleDisplayMode(.inline)
    }
    private func group(_ title: String, _ rules: [Rule]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Heading(title)
            ListCard {
                ForEach(rules) { rule in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack { Text(rule.name).type(16, .semibold); Spacer(); Text("\(rule.points) points").type(15, .semibold, Theme.sub) }
                        Paragraph("Full: \(rule.full)", 15)
                        Paragraph("None: \(rule.none)", 15)
                        if !rule.source.isEmpty { Text(rule.source).type(13, .regular, Theme.sub) }
                    }
                    .padding(.vertical, 13)
                }
            }
        }
    }
}

/// Shown over everything for a reading that may need care soon.
struct UrgentScreen: View {
    let alert: HealthAlert
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var adds = false
    var body: some View {
        if let advice = alert.urgent {
            NavigationStack {
                Screen {
                    Label(model.latest(alert.metric)?.assessment?.status == .wellOutside ? "Well outside guideline" : "Check this reading", systemImage: "exclamationmark.triangle").type(18, .semibold, Theme.warning)
                    Text(advice.title).type(34, .bold).accessibilityAddTraits(.isHeader)
                    if let latest = model.latest(alert.metric) { Paragraph("\(latest.when). \(advice.intro)", 17, Theme.sub) }
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(Array(advice.steps.enumerated()), id: \.offset) { i, step in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text("\(i + 1)").type(15, .bold).frame(width: 28, height: 28).background(Theme.raised, in: .circle)
                                Paragraph(step, 17)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .card(18)
                    Button { if let url = URL(string: "tel:000") { openURL(url) } } label: {
                        Label("Call 000", systemImage: "phone.fill").type(18, .bold, .white).frame(maxWidth: .infinity, minHeight: 56).background(Theme.emergency, in: .capsule)
                    }
                    .buttonStyle(Pressed()).accessibilityHint("Your iPhone asks before calling")
                    if let metric = model.metric(alert.metric), metric.canBeTyped { WideButton(title: "I measured again", kind: .soft) { adds = true } }
                    SourceLine(advice.source)
                    Paragraph("This app cannot diagnose anything, and it only sees a reading when you open it.", 14, Theme.sub)
                }
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark", action: close) } }
                .sheet(isPresented: $adds, onDismiss: close) { if let metric = model.metric(alert.metric) { AddReadingSheet(metric: metric) } }
            }
            .interactiveDismissDisabled()
        }
    }
    private func close() { model.acknowledge([alert]); dismiss() }
}
