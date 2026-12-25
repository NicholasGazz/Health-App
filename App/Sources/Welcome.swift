import AppState
import HealthCore
import SwiftUI

struct WelcomeFlow: View {
    private enum Step { case access, export }
    @Environment(AppModel.self) private var model
    @State private var path: [Step] = []
    @State private var isBusy = false
    private static let points = [("sun.max", "See how you are going", "A plain answer first, with the detail underneath."), ("chart.line.uptrend.xyaxis", "Catch changes early", "Over days or years, with a warning when it may be noise."),
                                 ("book", "Know what is healthy", "Every range shows who published it and when."), ("lock", "Keep it on your phone", "No account, no tracking and no server.")]
    private static let kinds = [("moon", Tint.violet, "Sleep", "Duration, bedtime and stages"), ("heart", .coral, "Heart", "Pulse, HRV and blood pressure"), ("scalemass", .amber, "Body", "Weight, waist and height"),
                                ("figure.run", .lime, "Activity", "Steps, workouts and energy"), ("person", .teal, "Age and sex", "To choose the right published range")]

    var body: some View {
        NavigationStack(path: $path) {
            Screen(gap: 28) {
                Image("CairnPreview").resizable().frame(width: 92, height: 92).clipShape(.rect(cornerRadius: 21, style: .continuous)).padding(.top, 36).accessibilityHidden(true)
                Text("Your health, made clear").type(38, .bold).accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(Self.points, id: \.1) { symbol, title, text in
                        HStack(alignment: .top, spacing: 16) {
                            Image(systemName: symbol).type(25, .medium, Tint.teal.colour).fixedSize().frame(minWidth: 34).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) { Text(title).type(17, .semibold); Text(text).type(15, .regular, Theme.sub) }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                buttons {
                    WideButton(title: "Get started") { path.append(.access) }
                    WideButton(title: "Look around with sample data", kind: .soft) { begin(.sample) }
                }
            }
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: Step.self) { step in switch step { case .access: access; case .export: ImportScreen() } }
        }
        .disabled(isBusy)
    }

    private var access: some View {
        Screen {
            Text("Allow access to Apple Health").type(32, .bold).accessibilityAddTraits(.isHeader)
            Paragraph("Apple will ask next. Turn on whatever you want to see. You can change it at any time in the Health app.", 17, Theme.sub)
            ListCard(note: "Other categories ask only when you open them.") { ForEach(Self.kinds, id: \.2) { symbol, tint, name, detail in Row(name, detail, symbol: symbol, tint: tint.colour) } }
            Button("Use an export file instead") { path.append(.export) }.type(16, .semibold, Tint.teal.colour).frame(minHeight: 44)
        }
        .safeAreaInset(edge: .bottom) { buttons { WideButton(title: isBusy ? "Asking" : "Continue") { begin(.appleHealth) } } }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func buttons(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 10) { content() }.padding(.horizontal, Theme.margin).padding(.vertical, 12).background(Theme.background)
    }
    private func begin(_ choice: DataFrom) {
        isBusy = true
        Task { await model.begin(with: choice); isBusy = false; await model.refresh() }
    }
}

/// Fills the first tab while years of history are read for the first time.
struct FirstLoad: View {
    let loading: AppModel.Loading
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Reading your history").type(24, .bold).accessibilityAddTraits(.isHeader)
            Paragraph("You can start now. Recent weeks come first and older years fill in behind you.", 16, Theme.sub)
            LoadingCard(loading: loading)
            ListCard(note: "Copies from your phone and watch are matched up, so steps are not counted twice.") {
                ForEach([Metric.Category.sleep, .heart, .body, .activity]) { category in
                    Row(category.rawValue, symbol: category.symbol, tint: category.tint.colour) {
                        if loading.finished.contains(category) { Image(systemName: "checkmark.circle.fill").type(20, .regular, Tint.teal.colour).accessibilityLabel("Done") }
                        else { Text(loading.category == category ? "Reading" : "Waiting").type(15, .regular, Theme.sub) }
                    }
                }
            }
        }
    }
}

/// Changes the owner asked to hear about, until they are dismissed.
struct AlertCards: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        ForEach(model.newAlerts().filter { $0.urgent == nil }) { alert in
            HStack(alignment: .top, spacing: 12) {
                NavigationLink(value: Route.metric(alert.metric, tab: nil)) {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "bell").type(17, .medium, model.tint(alert.metric)).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) { Text(alert.title).type(16, .semibold); Text(alert.body).type(14, .regular, Theme.sub) }.multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
                Button("Dismiss", systemImage: "xmark") { model.acknowledge([alert]) }.labelStyle(.iconOnly).type(14, .bold, Theme.sub).frame(width: 44, height: 44).contentShape(.rect).padding(.top, -12).padding(.trailing, -12)
            }
            .card()
        }
    }
}
