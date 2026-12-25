import AppState
import HealthCore
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    private static let days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    private func setting<T>(_ name: String, _ path: WritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(get: { model.document.settings[keyPath: path] }, set: { new in model.change(name) { $0.settings[keyPath: path] = new } })
    }

    var body: some View {
        let settings = model.document.settings
        Screen(gap: 20) {
            SampleLabel()
            ListCard("Look and layout", note: "Light and dark follow your iPhone.") {
                LinkRow("Tabs", symbol: "square.grid.2x2", tint: Tint.teal.colour, value: "\(model.document.tabs.count)", to: .tabs)
                ChoiceRow(title: "Accent colour", symbol: "paintpalette", options: Tint.allCases.map { ($0, $0.name) }, selection: setting("Accent colour", \.accent))
                ChoiceRow(title: "Card spacing", symbol: "rectangle.split.1x2", options: AppSettings.Density.allCases.map { ($0, $0.rawValue) }, selection: setting("Card spacing", \.density))
                ChoiceRow(title: "Number rounding", symbol: "number", options: AppSettings.Rounding.allCases.map { ($0, $0.rawValue) }, selection: setting("Number rounding", \.rounding))
                ChoiceRow(title: "Week starts", symbol: "calendar", options: Self.days.enumerated().map { ($0 + 1, $1) }, selection: setting("Week starts", \.weekStart))
                ChoiceRow(title: "Default tab", symbol: "sun.max", options: [(nil, "First in the bar")] + model.document.pinned.map { (Optional($0.id), $0.name) }, selection: setting("Default tab", \.defaultTab))
                LinkRow("App icon", symbol: "app", tint: Tint.teal.colour, value: AppIcon.current.rawValue, to: .appIcon)
            }
            ListCard("Scores", note: "Turning a score off removes its cards. Turning it on puts them back where they were.") {
                ForEach(Score.allCases) { score in
                    SwitchRow(score.name, settings.isOn(score) ? nil : "Hidden and not calculated", symbol: score.symbol, tint: score.tint.colour, isOn: model.scoreBinding(score))
                }
            }
            ListCard("Findings") {
                ChoiceRow(title: "Trend sensitivity", symbol: "chart.line.uptrend.xyaxis", options: Sensitivity.allCases.map { ($0, $0.name) }, selection: setting("Trend sensitivity", \.sensitivity))
                LinkRow("Alerts and reminders", symbol: "bell", tint: Tint.amber.colour, value: settings.alerts ? "On" : "Off", to: .alerts)
                LinkRow("Weekly report", symbol: "doc.text", tint: Tint.teal.colour, to: .weekly)
                LinkRow("Guidelines and sources", symbol: "book", tint: Tint.teal.colour, value: "\(GuidelineBook.standard.rows.count)", to: .sources)
                LinkRow("Hidden categories", symbol: "eye.slash", value: "\(settings.hiddenCategories.count)", to: .hidden)
            }
            ListCard("Data") {
                LinkRow("Where data comes from", symbol: "heart", tint: Tint.coral.colour, value: model.device.dataFrom?.rawValue, to: .data)
                LinkRow("Devices", "Choose which one counts first", symbol: "applewatch", to: .devices)
                LinkRow("Notes and tags", symbol: "tag", value: "\(model.document.notes.count)", to: .notes)
                LinkRow("Corrections", symbol: "pencil", to: .corrections)
                LinkRow("Backup and restore", symbol: "square.and.arrow.up", value: model.device.lastBackup.map { Day($0, in: .current) == model.today ? "Today" : Day($0, in: .current).short }, to: .backup)
            }
            ListCard { LinkRow("Privacy", "Everything stays on this iPhone", symbol: "lock", tint: Tint.teal.colour, to: .privacy) }
            if model.canUndo || model.canRedo {
                ListCard("Recent changes") {
                    if model.canUndo { ButtonRow("Undo \(model.undoName?.lowercasedFirst ?? "")", symbol: "arrow.uturn.backward") { model.undo() } }
                    if model.canRedo { ButtonRow("Redo \(model.redoName?.lowercasedFirst ?? "")", symbol: "arrow.uturn.forward") { model.redo() } }
                }
            }
        }
        .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: Data

struct DataScreen: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Screen(gap: 20) {
            if let loading = model.loading { LoadingCard(loading: loading) }
            ListCard("Read from", note: "Your tabs, notes, goals and corrections are kept when you change this.") {
                ForEach(DataFrom.allCases, id: \.self) { choice in
                    let isOn = model.device.dataFrom == choice, isReady = choice != .exportFile || model.hasExportFile
                    Button { if !isOn { Task { await model.begin(with: choice); await model.refresh() } } } label: {
                        Row(choice.rawValue, about(choice), symbol: symbol(choice), tint: Tint.teal.colour) { CheckMark(isOn: isOn) }.opacity(isReady ? 1 : 0.6)
                    }
                    .buttonStyle(.plain).disabled(!isReady).accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            if model.device.dataFrom == .appleHealth {
                ListCard("Apple Health access", note: "To change what this app can read: open the Health app, touch your picture, then Apps. Apple never tells this app what you turned off.") {
                    ButtonRow("Ask Apple Health again", "Only lists what it has not asked before", symbol: "checkmark.shield") { Task { await model.askAgain() } }
                    ButtonRow("Open the Health app", symbol: "arrow.up.forward.app") { HealthLink.open() }
                }
            }
            ListCard("Export file") { NavigationLink { ImportScreen() } label: { Row(model.hasExportFile ? "Import a newer export" : "Import an export", "For when Apple Health access does not work", symbol: "square.and.arrow.down", tint: Tint.teal.colour) { Chevron() } }.buttonStyle(.plain) }
            ListCard(note: "Works out every day again from the original readings. It can take a few minutes.") { ButtonRow("Read everything again", symbol: "arrow.clockwise") { Task { await model.readAgain() } } }
        }
        .navigationTitle("Where data comes from").navigationBarTitleDisplayMode(.inline)
    }
    private func about(_ choice: DataFrom) -> String {
        switch choice {
        case .appleHealth: "Kept up to date each time you open the app"
        case .exportFile: model.hasExportFile ? "A copy, updated only when you import again" : "Import a file first"
        case .sample: "Made up, for looking around"
        }
    }
    private func symbol(_ choice: DataFrom) -> String { switch choice { case .appleHealth: "heart"; case .exportFile: "doc.zipper"; case .sample: "wand.and.stars" } }
}

struct LoadingCard: View {
    let loading: AppModel.Loading
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Meter(value: loading.fraction, tint: Tint.teal.colour, height: 10)
            HStack { Text(loading.category.map { "Reading \($0.rawValue.lowercased())" } ?? "Reading").type(14, .semibold, Theme.sub); Spacer(); Text("\(Int(loading.fraction * 100))%").type(14, .semibold, Theme.sub) }
        }
        .card().accessibilityElement(children: .ignore).accessibilityLabel("Reading your history, \(Int(loading.fraction * 100)) percent")
    }
}

struct ImportScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var picks = false
    @State private var progress: Double?
    @State private var problem: String?
    @State private var isDone = false
    private static let steps = ["Open the Health app and touch your picture at the top.", "Touch Export All Health Data, then save it to Files. This can take several minutes.",
                                "In Files, touch export.zip once. A folder called apple_health_export appears beside it.", "Come back here and choose export.xml from that folder."]
    var body: some View {
        Screen(gap: 20) {
            Paragraph("Apple can put your whole history in one file. This app reads it on your iPhone and keeps only the readings.")
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(Self.steps.enumerated()), id: \.offset) { i, step in
                    HStack(alignment: .firstTextBaseline, spacing: 12) { Text("\(i + 1)").type(15, .bold).frame(width: 28, height: 28).background(Theme.raised, in: .circle); Paragraph(step) }.accessibilityElement(children: .combine)
                }
            }
            .card()
            if let progress {
                VStack(alignment: .leading, spacing: 8) { Meter(value: progress, tint: Tint.teal.colour, height: 10); Text("Reading the file, \(Int(progress * 100))%. Keep the app open.").type(14, .semibold, Theme.sub) }.card()
            } else if isDone {
                Label("Imported. You can delete the export from Files.", systemImage: "checkmark.circle").type(16, .semibold, Tint.teal.colour).card()
            } else {
                WideButton(title: "Choose export.xml", symbol: "doc") { picks = true }
            }
            if let problem { Paragraph(problem, 15, Theme.warning) }
        }
        .navigationTitle("Import an export").navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $picks, allowedContentTypes: [.xml]) { result in if case .success(let file) = result { run(file) } }
    }
    private func run(_ file: URL) {
        progress = 0; problem = nil
        UIApplication.shared.isIdleTimerDisabled = true
        Task {
            let isOpen = file.startAccessingSecurityScopedResource()
            defer { if isOpen { file.stopAccessingSecurityScopedResource() }; progress = nil; UIApplication.shared.isIdleTimerDisabled = false }
            do {
                try await model.importExport(file) { value in await MainActor.run { if progress != nil { progress = value } } }
                isDone = true
            } catch ExportImporter.Problem.notAnExport { problem = "That is not an Apple Health export. Choose export.xml." }
            catch { problem = "Could not read that file. Check there is free space on your iPhone, then try again." }
        }
    }
}

struct DevicesScreen: View {
    @Environment(AppModel.self) private var model
    @State private var found: [AppModel.RecentSource]?
    var body: some View {
        let chosen = model.document.settings.preferredSources.first
        Screen {
            Paragraph("When two devices record the same thing at once, only one is counted. Automatic uses Apple Health’s own matching, which suits most people.", 15, Theme.sub)
            ListCard("Count first", note: "Changing this works out every day again.") {
                row("Automatic", "Watch first, then iPhone", "wand.and.stars", isOn: chosen == nil) { set([]) }
                ForEach(found ?? []) { item in
                    row(item.source.name, item.metrics.map { model.document.shortName($0) }.joined(separator: ", "), symbol(item.source.kind), isOn: chosen == item.id) { set([item.id]) }
                }
                if found == nil { HStack { ProgressView(); Text("Looking at the last fortnight").type(15, .regular, Theme.sub); Spacer() }.frame(minHeight: 52) }
            }
        }
        .navigationTitle("Devices").navigationBarTitleDisplayMode(.inline)
        .task { found = await model.recentSources() }
    }
    private func set(_ ids: [String]) { model.change("Change device order") { $0.settings.preferredSources = ids } }
    private func symbol(_ kind: Source.Kind) -> String { switch kind { case .watch: "applewatch"; case .phone: "iphone"; case .app: "app"; case .typedIn: "keyboard" } }
    private func row(_ name: String, _ detail: String, _ symbol: String, isOn: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Row(name, detail, symbol: symbol) { CheckMark(isOn: isOn) } }.buttonStyle(.plain).accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct NotesScreen: View {
    @Environment(AppModel.self) private var model
    @State private var editing: Note?
    @State private var isNew = false
    var body: some View {
        let notes = model.document.notes.sorted { $0.from > $1.from }
        Screen {
            if notes.isEmpty { EmptyNote(symbol: "tag", title: "No notes yet", text: "Mark illness, travel, alcohol or a hard session, and see it on your charts.") } else {
                ListCard { ForEach(notes) { note in ButtonRow(note.text.isEmpty ? note.tags.joined(separator: ", ") : note.text, note.from.withWeekday + (note.text.isEmpty || note.tags.isEmpty ? "" : ", \(note.tags.joined(separator: ", "))"), symbol: "tag", opens: true) { editing = note } } }
            }
            WideButton(title: "New note", symbol: "plus", kind: .soft) { isNew = true }
        }
        .navigationTitle("Notes and tags").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { NoteSheet(note: $0, day: $0.from, metric: nil) }
        .sheet(isPresented: $isNew) { NoteSheet(note: nil, day: model.today, metric: nil) }
    }
}

struct CorrectionsScreen: View {
    @Environment(AppModel.self) private var model
    @State private var found: [Correction]?
    var body: some View {
        Screen {
            if let found {
                if found.isEmpty { EmptyNote(symbol: "pencil", title: "No corrections", text: "Open any reading to change its value or leave it out. Apple Health is never changed.") } else {
                    ListCard(note: "To undo one, open that metric’s readings and restore the original.") {
                        ForEach(found, id: \.reading) { item in
                            LinkRow(model.name(item.metric), [text(item), item.reason, model.moment(item.madeOn)].filter { !$0.isEmpty }.joined(separator: ", "), symbol: model.metric(item.metric)?.symbol, tint: model.tint(item.metric), to: .readings(item.metric))
                        }
                    }
                }
            } else { ProgressView().frame(maxWidth: .infinity).padding(40) }
        }
        .navigationTitle("Corrections").navigationBarTitleDisplayMode(.inline)
        .task { found = (try? await model.corrections()) ?? [] }
    }
    private func text(_ item: Correction) -> String {
        switch item.change { case .leaveOut: "Left out"; case .replace(let value): model.metric(item.metric).map { "Changed to \(model.format($0).text(value))" } ?? "" }
    }
}

// MARK: Alerts

struct AlertsScreen: View {
    @Environment(AppModel.self) private var model
    @State private var editing: Reminder?
    @State private var isNew = false
    @State private var isBlocked = false
    var body: some View {
        let settings = model.document.settings
        let watched = model.document.styles.filter { $0.value.alertOnTrend == true || $0.value.alertOutsideGuideline == true }.keys.sorted { model.name($0) < model.name($1) }
        Screen(gap: 20) {
            if isBlocked {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Notifications are off for this app").type(16, .semibold)
                    Button("Open iPhone Settings") { if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) } }.type(16, .semibold, Tint.teal.colour).frame(minHeight: 44)
                }
                .card()
            }
            ListCard("Alerts", note: "Checked when you open the app. iOS may also check in the background, but this can depend on how the app was signed. Never rely on this app for urgent warnings.") {
                SwitchRow("Alerts", "For the metrics below", symbol: "bell", isOn: toggle("Alerts", \.alerts))
                ForEach(watched, id: \.self) { id in LinkRow(model.name(id), symbol: model.metric(id)?.symbol, tint: model.tint(id), to: .customise(id)) }
                if watched.isEmpty { Row("No metrics chosen yet", "Open a metric, then Customise, then Alerts") }
            }
            ListCard("Reminders") {
                ForEach(settings.reminders) { item in ButtonRow(item.text, "\(ValueFormat(.bedtime).text(Double(item.time))), \(ReminderSheet.days(item.weekdays))", symbol: "alarm", opens: true) { editing = item } }
                ButtonRow("New reminder", symbol: "plus") { isNew = true }
            }
            ListCard { SwitchRow("Weekly report", "A notification when each week’s report is ready", symbol: "doc.text", isOn: toggle("Weekly report", \.weeklyReport)) }
        }
        .navigationTitle("Alerts and reminders").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { ReminderSheet(existing: $0) }
        .sheet(isPresented: $isNew) { ReminderSheet(existing: nil) }
        .task(id: settings) { isBlocked = await Notifier.isBlocked; await Notifier.plan(model) }
    }
    private func toggle(_ name: String, _ path: WritableKeyPath<AppSettings, Bool>) -> Binding<Bool> {
        Binding(get: { model.document.settings[keyPath: path] }, set: { on in
            model.change(name) { $0.settings[keyPath: path] = on }
            if on { Task { @MainActor in await Notifier.ask(); isBlocked = await Notifier.isBlocked; await Notifier.plan(model) } }
        })
    }
}

struct ReminderSheet: View {
    let existing: Reminder?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var time = Date(timeIntervalSince1970: 7 * 3600)
    @State private var weekdays: Set<Int> = []
    private static let names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    static func days(_ days: Set<Int>) -> String {
        days.isEmpty || days.count == 7 ? "every day" : days == [1, 2, 3, 4, 5] ? "weekdays" : days == [6, 7] ? "weekends" : days.sorted().map { names[$0 - 1] }.joined(separator: ", ")
    }
    var body: some View {
        Stack {
            Screen {
                Captioned("Reminder") { TextBox(prompt: "Such as Weigh in", text: $text) }
                ListCard { DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute).environment(\.timeZone, .gmt).type(16, .medium).frame(minHeight: 48) }
                Captioned("Days, or none for every day") {
                    TagPicker(options: Self.names, chosen: Binding(get: { Set(weekdays.map { Self.names[$0 - 1] }) }, set: { chosen in weekdays = Set(Self.names.enumerated().filter { chosen.contains($1) }.map { $0.offset + 1 }) }))
                }
                if let existing { WideButton(title: "Delete reminder", symbol: "trash", kind: .bad) { model.change("Delete a reminder") { $0.settings.reminders.removeAll { $0.id == existing.id } }; dismiss() } }
            }
            .navigationTitle(existing == nil ? "New reminder" : "Reminder").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(text.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
        }
        .onAppear { if let existing, text.isEmpty { text = existing.text; time = Date(timeIntervalSince1970: Double(existing.time) * 60); weekdays = existing.weekdays } }
    }
    private func save() {
        var made = Reminder(text: text.trimmingCharacters(in: .whitespaces), time: Int(time.timeIntervalSince1970 / 60) % 1440, weekdays: weekdays)
        if let existing { made.id = existing.id }
        model.change(existing == nil ? "Add a reminder" : "Change a reminder") { document in
            if let i = document.settings.reminders.firstIndex(where: { $0.id == made.id }) { document.settings.reminders[i] = made } else { document.settings.reminders.append(made) }
        }
        Task { await Notifier.ask(); await Notifier.plan(model) }
        dismiss()
    }
}

/// Everything sent as a notification. It is all made on the phone.
@MainActor enum Notifier {
    /// Read from the app itself, because a signing app may rename one and not the other. iOS refuses a name that is not listed there.
    static let checkID = (Bundle.main.object(forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers") as? [String])?.first ?? (Bundle.main.bundleIdentifier ?? "") + ".check"
    private static var centre: UNUserNotificationCenter { .current() }

    static func ask() async { _ = try? await centre.requestAuthorization(options: [.alert, .sound]) }
    static var isBlocked: Bool { get async { await centre.notificationSettings().authorizationStatus == .denied } }

    /// Replaces the planned reminders, and sends anything found while the app is not on screen.
    static func plan(_ model: AppModel) async {
        let settings = model.document.settings, status = await centre.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }
        centre.removeAllPendingNotificationRequests()
        for reminder in settings.reminders {
            for (i, moment) in reminder.moments.enumerated() {
                await send("\(reminder.id.uuidString).\(i)", reminder.text, "", UNCalendarNotificationTrigger(dateMatching: moment, repeats: true))
            }
        }
        if settings.weeklyReport, !model.isSample {
            for moment in Reminder(text: "", time: 8 * 60, weekdays: [settings.weekStart]).moments {
                await send("weekly", "Your weekly report is ready", "See how last week compared with the one before.", UNCalendarNotificationTrigger(dateMatching: moment, repeats: true))
            }
        }
        guard UIApplication.shared.applicationState == .background else { return }
        for alert in model.newAlerts() where !model.device.told.contains("sent." + alert.key) {
            // Health details stay off the Lock Screen.
            await send(alert.key, alert.urgent == nil ? "Something changed" : "Check a recent reading", "Open the app to see it.", nil)
            model.tell(["sent." + alert.key])
        }
    }
    private static func send(_ id: String, _ title: String, _ body: String, _ trigger: UNNotificationTrigger?) async {
        let content = UNMutableNotificationContent()
        content.title = title; content.body = body; content.sound = .default
        try? await centre.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

struct WeeklyScreen: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let report = model.weeklyReport()
        Screen {
            SampleLabel()
            Text("\(report.week.lowerBound.long) to \(report.week.upperBound.long)").type(15, .semibold, Theme.sub)
            if report.lines.isEmpty { EmptyNote(symbol: "doc.text", title: "Not enough data yet", text: "A metric needs at least 4 recorded days in the week.") } else {
                ListCard(note: "Averages for the last full week, against the week before. One week is often noise.") {
                    ForEach(report.lines) { line in
                        NavigationLink(value: Route.metric(line.id, tab: nil)) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .firstTextBaseline) { Text(line.name).type(16, .medium); Spacer(); Text(line.average).type(16, .semibold) }
                                HStack(alignment: .firstTextBaseline) { Text(line.change.map { "\($0) on the week before" } ?? "No week before to compare").type(13, .regular, Theme.sub); Spacer(); if line.status != .noGuideline { StatusLabel(status: line.status) } }
                                Text(line.recorded + " recorded").type(13, .regular, Theme.sub)
                            }
                            .padding(.vertical, 12).contentShape(.rect)
                        }
                        .buttonStyle(.plain).accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .navigationTitle("Weekly report").navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: Backup

struct BackupFile {
    static var name: String { "Cairn backup \(Date.now.formatted(.iso8601.year().month().day())).json" }

    /// Writes into the folder chosen in Files.
    @MainActor static func saveToChosenFolder(_ model: AppModel) async throws {
        guard let bookmark = model.device.backupFolder else { return }
        var isStale = false
        let folder = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &isStale)
        let isOpen = folder.startAccessingSecurityScopedResource()
        defer { if isOpen { folder.stopAccessingSecurityScopedResource() } }
        try await model.backup().write(to: folder.appending(path: name), options: .atomic)
        if isStale { model.rememberBackupFolder(try? folder.bookmarkData()) }
        model.didBackUp()
    }
}

struct BackupScreen: View {
    @Environment(AppModel.self) private var model
    private enum Picking { case folder, backup }
    @State private var picking = Picking.folder
    @State private var picks = false
    @State private var message: String?
    @State private var failed = false
    @State private var waiting: Data?

    var body: some View {
        Screen {
            SampleLabel()
            VStack(alignment: .leading, spacing: 6) {
                Label(model.device.lastBackup.map { "Backed up \(model.moment($0))" } ?? "Not backed up yet", systemImage: model.device.lastBackup == nil ? "circle.dashed" : "checkmark.circle").type(18, .semibold)
                Text(model.device.backupFolder == nil ? "Choose a folder in Files first." : "Saved in Files, in the folder you chose.").type(15, .regular, Theme.sub)
            }
            .card(18)
            if let message { Paragraph(message, 15, failed ? Theme.warning : Tint.teal.colour).accessibilityAddTraits(.updatesFrequently) }
            ListCard {
                ButtonRow("Back up now", symbol: "square.and.arrow.up") { if model.device.backupFolder == nil { picking = .folder; picks = true } else { save() } }
                ButtonRow(model.device.backupFolder == nil ? "Choose a folder" : "Change the folder", symbol: "folder") { picking = .folder; picks = true }
                SwitchRow("Weekly backup", "When you first open the app each week", symbol: "calendar", isOn: Binding(get: { model.document.settings.weeklyBackup }, set: { on in
                    model.change("Weekly backup") { $0.settings.weeklyBackup = on }
                    if on, model.device.backupFolder == nil { picking = .folder; picks = true }
                }))
                ButtonRow("Restore from a file", symbol: "arrow.uturn.backward") { picking = .backup; picks = true }
            }
            ListCard("What is included") {
                ForEach(["Tabs, cards and settings", "Notes and tags", "Corrections and custom metrics", "Readings typed into this app only"], id: \.self) { name in Row(name) { Image(systemName: "checkmark").foregroundStyle(Tint.teal.colour).accessibilityLabel("Included") } }
                Row("Readings from Apple Health", "Already in your iPhone backup") { Image(systemName: "xmark").foregroundStyle(Theme.faint).accessibilityLabel("Not included") }
            }
            ListCard(note: "A backup file is not encrypted. Keep it somewhere private.") { LinkRow("Export readings", "Spreadsheet file, any metric and dates", symbol: "tablecells", tint: Tint.teal.colour, to: .export) }
            Paragraph("This app opens only while the certificate that signed it is valid. Back up before you change certificate, or remove or reinstall the app.", 14, Theme.sub)
        }
        .navigationTitle("Backup and restore").navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $picks, allowedContentTypes: picking == .folder ? [.folder] : [.json]) { result in
            guard case .success(let url) = result else { return }
            let isOpen = url.startAccessingSecurityScopedResource()
            defer { if isOpen { url.stopAccessingSecurityScopedResource() } }
            if picking == .folder {
                do { model.rememberBackupFolder(try url.bookmarkData()); save() } catch { say("Could not use that folder. Try one in On My iPhone or iCloud Drive.", bad: true) }
            } else {
                do { waiting = try Data(contentsOf: url) } catch { say("Could not open that file.", bad: true) }
            }
        }
        .confirmationDialog("Restore this backup?", isPresented: Binding(get: { waiting != nil }, set: { if !$0 { waiting = nil } }), titleVisibility: .visible, presenting: waiting) { data in
            Button("Restore") { restore(data) }
        } message: { _ in Text("Your tabs, settings and notes are replaced. You can undo that part. Corrections are added to the ones here.") }
    }
    private func say(_ text: String, bad: Bool = false) { message = text; failed = bad }
    private func save() { Task { do { try await BackupFile.saveToChosenFolder(model); say("Backed up.") } catch { say("Could not save to that folder. Choose it again.", bad: true) } } }
    private func restore(_ data: Data) {
        Task {
            do { try await model.restore(from: data); say("Restored.") }
            catch Backup.Problem.tooNew { say("That backup was made by a newer version of this app.", bad: true) }
            catch Backup.Problem.notABackup { say("That is not a backup from this app.", bad: true) }
            catch { say("Could not restore that file.", bad: true) }
        }
    }
}

struct ExportScreen: View {
    @Environment(AppModel.self) private var model
    @State private var chosen: Set<MetricID> = []
    @State private var span = Timeframe.year
    @State private var file: URL?
    @State private var failed = false
    var body: some View {
        let all = (Metric.all + model.document.custom.map(\.metric)).filter { model.latest($0.id) != nil }
        Screen {
            SampleLabel()
            Segments("Dates", [.month, .quarter, .half, .year, .all], selection: $span, spoken: \.name)
            if let file {
                ShareLink(item: file) { Label("Share \(chosen.count) metric\(chosen.count == 1 ? "" : "s")", systemImage: "square.and.arrow.up").type(17, .semibold, Theme.onAccent).frame(maxWidth: .infinity, minHeight: 52).background(Tint.teal.colour, in: .capsule) }
            } else {
                WideButton(title: "Make the file", symbol: "tablecells", action: make).disabled(chosen.isEmpty).opacity(chosen.isEmpty ? 0.5 : 1)
            }
            if failed { Paragraph("Could not make the file.", 15, Theme.warning) }
            ListCard("Metrics", note: "One line for each day. The file is not encrypted.") {
                ButtonRow(chosen.count == all.count ? "Choose none" : "Choose all", symbol: "checklist") { chosen = chosen.count == all.count ? [] : Set(all.map(\.id)) }
                ForEach(all) { metric in
                    Button { if !chosen.insert(metric.id).inserted { chosen.remove(metric.id) } } label: { Row(model.document.name(metric), symbol: metric.symbol, tint: model.tint(metric.id)) { CheckMark(isOn: chosen.contains(metric.id)) } }
                        .buttonStyle(.plain).accessibilityAddTraits(chosen.contains(metric.id) ? .isSelected : [])
                }
            }
        }
        .navigationTitle("Export readings").navigationBarTitleDisplayMode(.inline)
        .onChange(of: chosen) { file = nil }.onChange(of: span) { file = nil }
        .onDisappear { try? FileManager.default.removeItem(at: Self.place) }
    }
    private static var place: URL { .temporaryDirectory.appending(path: "Health readings.csv") }
    private func make() {
        let ids = Metric.all.map(\.id).filter(chosen.contains) + model.document.custom.map(\.id).filter(chosen.contains)
        let first = span.days.map { model.today - ($0 - 1) } ?? ids.compactMap { model.summaries($0).first?.day }.min() ?? model.today
        do {
            try Data(model.spreadsheet(ids, days: first...model.today).utf8).write(to: Self.place, options: [.atomic, .completeFileProtection])
            file = Self.place; failed = false
        } catch { failed = true }
    }
}

// MARK: Small screens

enum AppIcon: String, CaseIterable, Identifiable {
    case cairn = "Cairn", tidemark = "Tidemark", drift = "Drift"
    var id: Self { self }
    /// The main icon has no name of its own.
    var alternate: String? { self == .cairn ? nil : rawValue }
    @MainActor static var current: AppIcon { allCases.first { $0.alternate == UIApplication.shared.alternateIconName } ?? .cairn }
}

struct AppIconScreen: View {
    @State private var current = AppIcon.current
    @State private var failed = false
    var body: some View {
        Screen {
            HStack(spacing: 10) {
                ForEach(AppIcon.allCases) { icon in
                    let isOn = icon == current
                    Button {
                        Task { do { try await UIApplication.shared.setAlternateIconName(icon.alternate); current = icon; failed = false } catch { failed = true } }
                    } label: {
                        VStack(spacing: 10) {
                            Image("\(icon.rawValue)Preview").resizable().frame(width: 76, height: 76).clipShape(.rect(cornerRadius: 17, style: .continuous))
                            Text(icon.rawValue).type(15, .semibold).lineLimit(1).minimumScaleFactor(0.7)
                            Image(systemName: "checkmark").type(16, .bold, Tint.teal.colour).opacity(isOn ? 1 : 0)
                        }
                        .padding(.vertical, 16).frame(maxWidth: .infinity).background(Theme.card, in: .rect(cornerRadius: Theme.radius))
                        .overlay { if isOn { RoundedRectangle(cornerRadius: Theme.radius).strokeBorder(Tint.teal.colour, lineWidth: 2) } }
                    }
                    .buttonStyle(Pressed()).accessibilityLabel("\(icon.rawValue) icon").accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            if failed { Paragraph("iOS did not allow the change. Try again after restarting the app.", 15, Theme.warning) }
            Paragraph("Each icon has light, dark and tinted versions that follow your Home Screen.", 14, Theme.sub)
        }
        .navigationTitle("App icon").navigationBarTitleDisplayMode(.inline)
    }
}

struct PrivacyScreen: View {
    private static let facts = ["Your health data is read on this iPhone and stays on it.", "There is no account, no tracking, no advertising and no server. The app never connects to the internet. Source links open in your browser.",
        "Daily summaries, notes and corrections are kept in the app’s own storage, which iOS encrypts while your iPhone is locked after a restart.",
        "Your date of birth and sex are read from Apple Health to choose the right range. This app does not save them, unless you import an export file, which contains them.",
        "Backups and spreadsheet files leave the app only when you make them. They are not encrypted."]
    var body: some View {
        Screen(gap: 18) {
            Bullets(items: Self.facts, tint: Tint.teal.colour)
            Text("What this app is").type(20, .bold).accessibilityAddTraits(.isHeader)
            Paragraph("A personal tool for looking at your own records. It is not a medical device and cannot diagnose anything. Its explanations have not been reviewed by a health professional. Speak to your doctor before acting on them, and never change a medicine because of this app.")
            Paragraph("In an emergency in Australia, call 000.")
        }
        .navigationTitle("Privacy").navigationBarTitleDisplayMode(.inline)
    }
}
