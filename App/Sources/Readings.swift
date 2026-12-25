import AppState
import HealthCore
import SwiftUI

extension Reading {
    /// Only readings this app added can be deleted from Apple Health.
    var isOurs: Bool { source == .typedHere || source.id == Bundle.main.bundleIdentifier }
}

/// Every single reading, a month at a time.
struct ReadingsScreen: View {
    let id: MetricID
    @Environment(AppModel.self) private var model
    @State private var found: [HealthRepository.Recorded] = []
    @State private var nights: [Night] = []
    @State private var from: Day?
    @State private var isBusy = false
    @State private var problem = false

    var body: some View {
        let metric = model.metric(id), format = metric.map(model.format)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                SampleLabel().padding(.bottom, 12)
                if let metric, let format {
                    if case .night = metric.rule {
                        ForEach(nights, id: \.day) { night in
                            line(night.day.withWeekday, "\(model.clock(night.fellAsleep)) to \(model.clock(night.wokeUp)), \(night.source.name)", ValueFormat.duration(night.asleep).text)
                        }
                    } else {
                        ForEach(found) { item in
                            NavigationLink(value: Route.reading(item)) {
                                line(model.moment(item.reading.start), item.reading.source.name + (item.correction == nil ? "" : item.counted == nil ? ", left out" : ", corrected"),
                                     item.counted.map(format.text) ?? "Left out", opens: true)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if problem { Paragraph("Could not read these. Try again once your iPhone is unlocked.", 15, Theme.sub).padding(.vertical, 12) }
                else if !isBusy, found.isEmpty, nights.isEmpty { Paragraph("No data available, or access is off", 15, Theme.sub).padding(.vertical, 12) }
                if isBusy { ProgressView().frame(maxWidth: .infinity).padding() } else if hasMore { WideButton(title: "Show earlier", kind: .soft) { Task { await more() } }.padding(.top, 16) }
            }
            .padding(.horizontal, Theme.margin).padding(.vertical, 8)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("\(model.name(id)) readings").navigationBarTitleDisplayMode(.inline)
        .task(id: model.summaries(id).count) { from = nil; found = []; nights = []; await more() }
    }
    private var first: Day? { model.summaries(id).first?.day }
    private var hasMore: Bool { first.map { first in from.map { $0 > first } ?? true } ?? false }

    private func line(_ title: String, _ detail: String, _ value: String, opens: Bool = false) -> some View {
        VStack(spacing: 0) {
            Row(title, detail) { if opens { Chevron(value: value) } else { Text(value).type(16, .regular, Theme.sub) } }
            Rectangle().fill(Theme.line).frame(height: 1).accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private func more() async {
        guard !isBusy, let first, let metric = model.metric(id) else { return }
        isBusy = true; problem = false
        defer { isBusy = false }
        // Jumps over empty stretches, so a yearly measurement does not need dozens of taps.
        let recorded = model.summaries(id).map(\.day).last { $0 < (from ?? model.today + 1) } ?? first
        let start = max(first, recorded - 29)
        do {
            if case .night = metric.rule { nights += try await model.nights(start...recorded) } else { found += try await model.readings(id, days: start...recorded) }
            from = start
        } catch { problem = true }
    }
}

struct ReadingScreen: View {
    @State private var recorded: HealthRepository.Recorded
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var isChanging = false
    @State private var asksToDelete = false
    @State private var problem: String?
    init(recorded: HealthRepository.Recorded) { _recorded = State(initialValue: recorded) }

    private var reading: Reading { recorded.reading }

    var body: some View {
        if let metric = model.metric(reading.metric) {
            let format = model.format(metric), change = recorded.correction?.change
            Screen {
                SampleLabel()
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 7) { Image(systemName: metric.symbol).foregroundStyle(model.tint(metric.id)).accessibilityHidden(true); Text("\(model.name(metric.id)), \(model.moment(reading.start))") }.type(15, .semibold, Theme.sub)
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 2) {
                            if change != nil { Text(recorded.counted == nil ? "Left out" : "Corrected").type(13, .semibold, Theme.sub) }
                            BigValue(parts: format.parts(recorded.counted ?? reading.value), size: 38)
                        }
                        Spacer()
                        if case .replace = change {
                            VStack(alignment: .leading, spacing: 4) { Text("Original").type(13, .semibold, Theme.sub); Text(format.text(reading.value)).strikethrough().type(20, .semibold, Theme.sub) }.accessibilityElement(children: .combine)
                        }
                    }
                    if change != nil { Label("Changed in this app only", systemImage: "pencil").type(14, .semibold, Tint.teal.colour) }
                }
                .card(18)
                ListCard {
                    Row("Source", symbol: "sensor.tag.radiowaves.forward") { Text(reading.source.name).type(16, .regular, Theme.sub) }
                    if let correction = recorded.correction {
                        Row("Reason", symbol: "tag") { Text(correction.reason.isEmpty ? "None given" : correction.reason).type(16, .regular, Theme.sub) }
                        Row("Corrected on", symbol: "calendar") { Text(model.moment(correction.madeOn)).type(16, .regular, Theme.sub) }
                    }
                }
                ListCard {
                    ButtonRow("Change the value", symbol: "pencil", opens: true) { isChanging = true }
                    SwitchRow("Leave out of charts and scores", symbol: "minus.circle", isOn: Binding(get: { change == .leaveOut }, set: { set($0 ? .leaveOut : nil, "Left out") }))
                    if change != nil { ButtonRow("Restore the original", symbol: "arrow.uturn.backward") { set(nil, "") } }
                    if reading.isOurs { ButtonRow("Delete this reading", symbol: "trash", tint: Theme.warning, titleColour: Theme.warning) { asksToDelete = true } }
                }
                if let problem { Paragraph(problem, 15, Theme.warning) }
                if reading.source != .typedHere {
                    Paragraph("\(model.isSample ? "This is sample data." : "Apple Health still holds \(format.text(reading.value)).") \(reading.isOurs ? "" : "Apple only lets an app change readings it added itself, so a correction stays here and can always be undone.")", 15, Theme.sub)
                    if model.device.dataFrom == .appleHealth { WideButton(title: "Open Apple Health", kind: .soft) { HealthLink.open() } }
                }
            }
            .navigationTitle("Reading").navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $isChanging) { ChangeValueSheet(metric: metric, now: recorded.counted ?? reading.value) { value, reason in set(.replace(value), reason) } }
            .confirmationDialog("Delete this reading?", isPresented: $asksToDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { Task { do { try await model.delete(reading); dismiss() } catch { problem = "Could not delete this reading." } } }
            } message: { Text(reading.source == .typedHere ? "It is only kept in this app." : "It is also removed from Apple Health.") }
        }
    }

    private func set(_ change: Correction.Change?, _ reason: String) {
        Task {
            do {
                if let change {
                    try await model.correct(reading, to: change, reason: reason)
                    recorded.correction = Correction(reading: reading.id, metric: reading.metric, change: change, reason: reason, madeOn: .now)
                } else {
                    try await model.restore(reading)
                    recorded.correction = nil
                }
                problem = nil
            } catch AppModel.EntryProblem.outOfRange { problem = "That value is outside what can be recorded for this metric." }
            catch { problem = "Could not save the correction." }
        }
    }
}

struct Keypad: View {
    @Binding var entry: NumberEntry
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(1..<10, id: \.self) { digit in key("\(digit)", .digit(digit)) }
            if entry.decimals > 0 { key(".", .point).accessibilityLabel("Point") } else { Color.clear }
            key("0", .digit(0))
            Button { entry.press(.delete) } label: { Image(systemName: "delete.left").type(23, .medium).frame(maxWidth: .infinity, minHeight: 54).contentShape(.rect) }
                .buttonStyle(Pressed()).buttonRepeatBehavior(.enabled).accessibilityLabel("Delete")
        }
    }
    private func key(_ name: String, _ press: NumberEntry.Key) -> some View {
        Button { entry.press(press) } label: { Text(name).type(25, .medium).frame(maxWidth: .infinity, minHeight: 54).background(Theme.raised, in: .rect(cornerRadius: 14)) }.buttonStyle(Pressed())
    }
}

struct EntryDisplay: View {
    let entry: NumberEntry
    let unit: String
    var isActive = true
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(entry.text).type(64, .bold, entry.isEmpty ? Theme.faint : isActive ? Theme.text : Theme.sub).monospacedDigit()
            Text(unit).type(24, .semibold, Theme.sub)
        }
        .lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth: .infinity).accessibilityElement(children: .ignore).accessibilityLabel("\(entry.text) \(unit)")
    }
}

extension AppModel.EntryProblem {
    var text: String {
        switch self {
        case .outOfRange: "That value is outside what can be recorded for this metric. Check the number and the unit."
        case .inTheFuture: "That time has not happened yet."
        case .notANumber: "Enter a number first."
        }
    }
}

struct AddReadingSheet: View {
    let metric: Metric
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var entries: [NumberEntry] = []
    @State private var active = 0
    @State private var time = Date.now
    @State private var toHealth = true
    @State private var tags: Set<String> = []
    @State private var note = ""
    @State private var problem: String?
    @State private var isSaving = false

    private var parts: [Metric] { [metric] + [metric.pairedWith.flatMap(model.metric)].compactMap { $0 } }

    var body: some View {
        NavigationStack {
            Screen(gap: 14) {
                SampleLabel()
                if entries.count == parts.count {
                    if parts.count == 1 {
                        EntryDisplay(entry: entries[0], unit: model.format(metric).entryUnit).padding(.top, 8)
                    } else {
                        HStack(alignment: .firstTextBaseline) {
                            ForEach(parts.indices, id: \.self) { i in
                                Button { active = i } label: {
                                    VStack(spacing: 2) {
                                        Text(i == 0 ? "Upper" : "Lower").type(13, .semibold, Theme.sub)
                                        EntryDisplay(entry: entries[i], unit: i == 1 ? model.format(parts[i]).entryUnit : "", isActive: active == i)
                                        Capsule().fill(active == i ? Tint.teal.colour : .clear).frame(height: 3)
                                    }
                                }
                                .buttonStyle(.plain).accessibilityAddTraits(active == i ? .isSelected : [])
                            }
                        }
                    }
                    if let latest = model.latest(metric.id) { Text("Last reading \(latest.parts.text), \(latest.when.lowercased())").type(15, .regular, Theme.sub).frame(maxWidth: .infinity) }
                    if let problem { Paragraph(problem, 15, Theme.warning) }
                    ListCard {
                        DatePicker("Time", selection: $time, in: ...Date.now).type(16, .medium).frame(minHeight: 48)
                        DisclosureGroup {
                            VStack(alignment: .leading, spacing: 12) { TagPicker(options: model.document.tags, chosen: $tags); TextBox(prompt: "Note", text: $note) }.padding(.bottom, 12)
                        } label: { Row("Tags and note", tags.isEmpty && note.isEmpty ? "None" : (tags.sorted() + [note]).filter { !$0.isEmpty }.joined(separator: ", ")) }
                        .tint(Theme.faint)
                        if model.canSaveToHealth(metric.id) { SwitchRow("Save to Apple Health", toHealth ? "Other apps will see it" : "Kept in this app only", isOn: $toHealth) }
                    }
                    Keypad(entry: $entries[active])
                }
            }
            .navigationTitle("Add \(model.name(metric.id).lowercasedFirst)").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Add", action: save).disabled(isSaving || entries.contains { $0.value == nil }) }
            }
        }
        .onAppear { if entries.isEmpty { entries = parts.map { NumberEntry(decimals: model.format($0).entryDecimals) } } }
        .presentationDragIndicator(.visible)
    }

    private func save() {
        let values = zip(parts, entries).compactMap { part, entry in entry.value.map(model.format(part).stored) }
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                try await model.add(metric.id, values: values, at: time, toHealth: toHealth && model.canSaveToHealth(metric.id))
                if !tags.isEmpty || !note.isEmpty {
                    let day = Day(time, in: .current)
                    model.change("Add a note") { $0.notes.append(Note(from: day, to: day, text: note, tags: tags.sorted(), shownOn: [metric.id])) }
                }
                dismiss()
            } catch let found as AppModel.EntryProblem { problem = found.text }
            catch { problem = "Could not save. If you turned off saving in Apple Health, turn off the switch here to keep it in this app." }
        }
    }
}

struct AddSleepSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var from = Calendar.current.date(bySettingHour: 23, minute: 0, second: 0, of: .now.addingTimeInterval(-86400)) ?? .now
    @State private var to = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: .now) ?? .now
    @State private var problem: String?
    var body: some View {
        NavigationStack {
            Screen {
                BigValue(parts: ValueFormat.duration(max(0, to.timeIntervalSince(from) / 60)), size: 50).frame(maxWidth: .infinity)
                ListCard(note: "Saved to Apple Health as sleep, without stages.") {
                    DatePicker("Fell asleep", selection: $from, in: ...Date.now).type(16, .medium).frame(minHeight: 48)
                    DatePicker("Woke up", selection: $to, in: ...Date.now).type(16, .medium).frame(minHeight: 48)
                }
                if let problem { Paragraph(problem, 15, Theme.warning) }
            }
            .navigationTitle("Add sleep").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        Task {
                            do { try await model.addSleep(from: from, to: to); dismiss() }
                            catch AppModel.EntryProblem.outOfRange { problem = "Waking up has to be after falling asleep, and within 24 hours." }
                            catch let found as AppModel.EntryProblem { problem = found.text }
                            catch { problem = "Could not save to Apple Health." }
                        }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct ChangeValueSheet: View {
    let metric: Metric
    let now: Double
    let save: (Double, String) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var entry: NumberEntry?
    @State private var reason = "Typing mistake"
    static let reasons = ["Typing mistake", "Someone else used it", "Device error", "Other"]
    var body: some View {
        let format = model.format(metric)
        NavigationStack {
            Screen(gap: 14) {
                if let entry {
                    EntryDisplay(entry: entry, unit: format.entryUnit).padding(.top, 8)
                    Text("Now \(format.text(now))").type(15, .regular, Theme.sub).frame(maxWidth: .infinity)
                    ListCard { ChoiceRow(title: "Reason", options: Self.reasons.map { ($0, $0) }, selection: $reason) }
                    Keypad(entry: Binding(get: { entry }, set: { self.entry = $0 }))
                }
            }
            .navigationTitle("Change the value").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { if let value = entry?.value { save(format.stored(value), reason); dismiss() } }.disabled(entry?.value == nil) }
            }
        }
        .onAppear { if entry == nil { entry = NumberEntry(decimals: format.entryDecimals) } }
    }
}

struct NoteSheet: View {
    let note: Note?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var from: Date
    @State private var to: Date
    @State private var text: String
    @State private var tags: Set<String>
    @State private var shownOn: Set<MetricID>?
    @State private var newTag = ""
    @State private var asksForTag = false
    @State private var added: [String] = []
    private let metric: MetricID?

    init(note: Note?, day: Day, metric: MetricID?) {
        self.note = note; self.metric = metric
        _from = State(initialValue: (note?.from ?? day).start(in: .gmt)); _to = State(initialValue: (note?.to ?? day).start(in: .gmt))
        _text = State(initialValue: note?.text ?? ""); _tags = State(initialValue: Set(note?.tags ?? []))
        _shownOn = State(initialValue: note?.shownOn)
    }

    private var choices: [MetricID] {
        let all = [metric].compactMap { $0 } + Array(shownOn ?? []) + model.allTabMetrics
        return Array(all.reduce(into: [MetricID]()) { if !$0.contains($1) { $0.append($1) } }.prefix(14))
    }

    var body: some View {
        NavigationStack {
            Screen(gap: 20) {
                ListCard {
                    DatePicker("From", selection: $from, displayedComponents: .date).type(16, .medium).frame(minHeight: 48)
                    DatePicker("To", selection: $to, in: from..., displayedComponents: .date).type(16, .medium).frame(minHeight: 48)
                }
                .environment(\.timeZone, .gmt)
                Captioned("Tags") {
                    VStack(alignment: .leading, spacing: 10) {
                        TagPicker(options: model.document.tags + added, chosen: $tags)
                        Button("New tag", systemImage: "plus") { asksForTag = true }.type(15, .semibold, Tint.teal.colour).frame(minHeight: 44)
                    }
                }
                Captioned("Note") {
                    TextField("What happened", text: $text, axis: .vertical).type(17).lineLimit(3...8).padding(14).background(Theme.raised, in: .rect(cornerRadius: 16))
                }
                Captioned("Shows on") {
                    Flow(spacing: 8) {
                        chip("Every chart", isOn: shownOn == nil) { shownOn = shownOn == nil ? Set([metric ?? model.allTabMetrics.first].compactMap { $0 }) : nil }
                        ForEach(choices, id: \.self) { id in
                            chip(model.shortName(id), isOn: shownOn?.contains(id) == true) {
                                var now = shownOn ?? []
                                if now.contains(id) { now.remove(id) } else { now.insert(id) }
                                shownOn = now.isEmpty ? nil : now
                            }
                        }
                    }
                }
                if let note { WideButton(title: "Delete this note", symbol: "trash", kind: .bad) { model.change("Delete a note") { $0.notes.removeAll { $0.id == note.id } }; dismiss() } }
                Paragraph("Notes stay in this app. They are included in backups.", 13, Theme.sub)
            }
            .navigationTitle("Note").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(text.isEmpty && tags.isEmpty) }
            }
            .alert("New tag", isPresented: $asksForTag) {
                TextField("Name", text: $newTag)
                Button("Add") { let name = newTag.trimmingCharacters(in: .whitespaces); if !name.isEmpty { if !(model.document.tags + added).contains(name) { added.append(name) }; tags.insert(name) }; newTag = "" }
                Button("Cancel", role: .cancel) { newTag = "" }
            }
        }
        .presentationDragIndicator(.visible)
    }
    private func chip(_ name: String, isOn: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) { if isOn { Image(systemName: "checkmark").type(13, .bold, Tint.teal.colour) }; Text(name).type(15, .semibold) }
                .padding(.horizontal, 16).frame(minHeight: 44).background(isOn ? Theme.raised : .clear, in: .capsule).overlay { Capsule().strokeBorder(isOn ? Tint.teal.colour : Theme.line, lineWidth: 1.5) }
        }
        .buttonStyle(Pressed()).accessibilityAddTraits(isOn ? .isSelected : [])
    }
    private func save() {
        var made = Note(from: Day(from, in: .gmt), to: Day(to, in: .gmt), text: text.trimmingCharacters(in: .whitespacesAndNewlines), tags: tags.sorted(), shownOn: shownOn)
        if let note { made.id = note.id }
        model.change(note == nil ? "Add a note" : "Change a note") { document in
            if let i = document.notes.firstIndex(where: { $0.id == made.id }) { document.notes[i] = made } else { document.notes.append(made) }
        }
        dismiss()
    }
}
