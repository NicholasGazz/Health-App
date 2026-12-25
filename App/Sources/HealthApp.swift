import AppleHealth
import AppState
import BackgroundTasks
import HealthCore
import SwiftUI
import WidgetKit

@main
struct HealthApp: App {
    @State private var model = AppModel(.live)
    @Environment(\.scenePhase) private var scene

    var body: some Scene {
        WindowGroup {
            RootView().environment(model).tint(model.document.settings.accent.colour)
                #if DEBUG
                .preferredColorScheme(ProcessInfo.processInfo.arguments.contains("-testDark") ? .dark : nil)
                #endif
        }
        .onChange(of: scene) { _, now in
            switch now {
            case .active: Task { await model.wake() }
            case .background: AppModel.planNextCheck()
            default: break
            }
        }
        // iOS decides when this runs, and Apple Health cannot be read while the phone is locked.
        .backgroundTask(.appRefresh(Notifier.checkID)) { await model.checkInBackground() }
    }
}

extension AppModel.Setup {
    static var live: AppModel.Setup {
        var directory = "Health"
        #if DEBUG
        // UI tests must never read or overwrite the owner's saved source.
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-sample") { directory = "UITestSample" }
        if arguments.contains("-testWelcome") { directory = "UITestWelcome-\(UUID().uuidString)" }
        #endif
        let folder = URL.applicationSupportDirectory.appending(path: directory)
        return AppModel.Setup(folder: folder, health: {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            return (HealthKitSource(), try SwiftDataStore.open(at: folder.appending(path: "summaries.store")))
        })
    }
}

extension AppModel {
    /// Each time the app comes to the front.
    func wake() async {
        await open()
        #if DEBUG
        // Lets the screenshot tests start on sample data.
        if ProcessInfo.processInfo.arguments.contains("-sample"), !isSample { await begin(with: .sample) }
        #endif
        guard phase == .ready else { return }
        await refresh()
        await Notifier.plan(self)
        updateWidgets()
        if isBackupDue { try? await BackupFile.saveToChosenFolder(self) }
    }

    /// iOS chooses the moment, and may never do it.
    static func planNextCheck() {
        let request = BGAppRefreshTaskRequest(identifier: Notifier.checkID)
        request.earliestBeginDate = .now.addingTimeInterval(4 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }

    func updateWidgets() { if WidgetLink.write(widgetSnapshot()) { WidgetCenter.shared.reloadAllTimelines() } }

    func checkInBackground() async {
        await open()
        guard phase == .ready else { return }
        await refresh(only: allTabMetrics.compactMap(metric))
        await Notifier.plan(self)
        updateWidgets()
        AppModel.planNextCheck()
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        switch model.phase {
        case .opening: LoadingScreen()
        case .welcome: WelcomeFlow()
        case .ready: MainTabs()
        }
    }
}

/// Every screen that can be opened from a tab.
enum Route: Hashable {
    case metric(MetricID, tab: UUID?), changes([MetricID], title: String), about(MetricID), readings(MetricID), reading(HealthRepository.Recorded), customise(MetricID)
    case healthAge, healthAgeHow, score(Score), scoresHow
    case tab(UUID), category(Metric.Category), records(RecordKind)
    case settings, data, sources, notes, corrections, backup, export, appIcon, hidden, alerts, privacy, devices, weekly, custom, tabs
}

enum Place: Hashable { case tab(UUID), healthAge, browse }

struct MainTabs: View {
    @Environment(AppModel.self) private var model
    @State private var place: Place?
    @State private var urgent: HealthAlert?

    private var current: Binding<Place> {
        Binding(get: {
            if let place, isThere(place) { return place }
            if let first = model.document.settings.defaultTab, model.document.pinnedIDs.contains(first) { return .tab(first) }
            return model.document.pinned.first.map { .tab($0.id) } ?? (model.document.showsHealthAgeTab ? .healthAge : .browse)
        }, set: { place = $0 })
    }
    private func isThere(_ place: Place) -> Bool {
        switch place {
        case .tab(let id): model.document.pinnedIDs.contains(id)
        case .healthAge: model.document.showsHealthAgeTab
        case .browse: true
        }
    }

    var body: some View {
        TabView(selection: current) {
            ForEach(model.document.pinned) { page in
                Tab(page.name, systemImage: page.symbol, value: Place.tab(page.id)) { Stack { TabScreen(id: page.id) } }
            }
            if model.document.showsHealthAgeTab {
                Tab("Health Age", systemImage: Score.healthAge.symbol, value: Place.healthAge) {
                    Stack { HealthAgeScreen(isTab: true) }
                }
            }
            Tab("Browse", systemImage: "square.grid.2x2", value: Place.browse) { Stack { BrowseScreen() } }
        }
        .onChange(of: model.urgent, initial: true) { _, found in if urgent == nil { urgent = found } }
        .sheet(item: $urgent) { alert in UrgentScreen(alert: alert) }
    }
}

struct Stack<Root: View>: View {
    @ViewBuilder let root: Root
    var body: some View {
        NavigationStack { root.navigationDestination(for: Route.self) { RouteView(route: $0) } }
    }
}

struct RouteView: View {
    let route: Route
    var body: some View {
        switch route {
        case .metric(let id, let tab): DetailScreen(start: id, tab: tab)
        case .changes(let ids, let title): ChangesScreen(ids: ids, title: title)
        case .about(let id): AboutMetricScreen(id: id)
        case .readings(let id): ReadingsScreen(id: id)
        case .reading(let recorded): ReadingScreen(recorded: recorded)
        case .customise(let id): CustomiseScreen(id: id)
        case .healthAge: HealthAgeScreen()
        case .healthAgeHow: HealthAgeHowScreen()
        case .score(let score): ScoreScreen(score: score)
        case .scoresHow: ScoresHowScreen()
        case .tab(let id): TabScreen(id: id)
        case .category(let category): CategoryScreen(category: category)
        case .records(let kind): RecordsScreen(kind: kind)
        case .settings: SettingsScreen()
        case .sources: SourcesList()
        case .data: DataScreen()
        case .notes: NotesScreen()
        case .corrections: CorrectionsScreen()
        case .backup: BackupScreen()
        case .export: ExportScreen()
        case .appIcon: AppIconScreen()
        case .hidden: HiddenScreen()
        case .alerts: AlertsScreen()
        case .privacy: PrivacyScreen()
        case .devices: DevicesScreen()
        case .weekly: WeeklyScreen()
        case .custom: CustomMetricsScreen()
        case .tabs: EditTabsScreen()
        }
    }
}
