import SwiftUI

@main
struct ProbeApp: App {
    var body: some Scene {
        WindowGroup { ProbeView() }
    }
}

struct ProbeView: View {
    @State private var probe = HealthProbe()
    @State private var copied = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VerdictView(verdict: probe.verdict)
                }

                Section("Checks") {
                    signatureRow
                    profileRow
                    sheetRow
                    sampleRow
                }

                Section {
                    Button("Request Health access", systemImage: "heart.text.square") {
                        Task { await probe.run() }
                    }
                    .disabled(probe.isWorking)
                    .accessibilityIdentifier("request")

                    Button(copied ? "Report copied" : "Copy report",
                           systemImage: copied ? "checkmark" : "doc.on.doc") {
                        UIPasteboard.general.string = probe.report
                        copied = true
                    }
                    .accessibilityIdentifier("copy")
                } footer: {
                    Text("The report lists your iPhone model, iOS version and the results above. It leaves out your step count.")
                }
            }
            .navigationTitle("Health access test")
            .onChange(of: probe.isWorking) { copied = false }
        }
    }

    private var signatureRow: some View {
        switch probe.signature {
        case .present:
            CheckRow(title: "Entitlement in signature", detail: "Present", state: .passed)
        case .missing:
            CheckRow(title: "Entitlement in signature", detail: "Missing. It was dropped when the app was signed.", state: .failed)
        case .unreadable(let reason):
            CheckRow(title: "Entitlement in signature", detail: reason, state: .unknown)
        }
    }

    private var profileRow: some View {
        guard let profile = probe.profile else {
            return CheckRow(title: "Entitlement from Apple", detail: "No provisioning profile found in this install.", state: .unknown)
        }
        let expiry = profile.expires.map { " Signature expires \($0.formatted(date: .abbreviated, time: .shortened))." } ?? ""
        return CheckRow(title: "Entitlement from Apple",
                        detail: (profile.hasHealthKit ? "Granted in the provisioning profile." : "Not in the provisioning profile.") + expiry,
                        state: profile.hasHealthKit ? .passed : .failed)
    }

    private var sheetRow: some View {
        switch probe.sheet {
        case .notAsked:
            CheckRow(title: "Permission sheet", detail: "Not requested yet", state: .waiting)
        case .shown:
            CheckRow(title: "Permission sheet", detail: "Shown and answered", state: .passed)
        case .answeredEarlier:
            CheckRow(title: "Permission sheet", detail: "Not shown this time, because you have already answered it", state: .passed)
        case .failed(let reason):
            CheckRow(title: "Permission sheet", detail: reason, state: .failed)
        }
    }

    private var sampleRow: some View {
        switch probe.sample {
        case .notRead:
            CheckRow(title: "Latest step sample", detail: "Not read yet", state: .waiting)
        case .found(let steps, let ended, let source):
            CheckRow(title: "Latest step sample",
                     detail: "\(steps.formatted(.number.precision(.fractionLength(0)))) steps, \(ended.formatted(date: .abbreviated, time: .shortened)), from \(source)",
                     state: .passed)
        case .none:
            CheckRow(title: "Latest step sample", detail: "No data available, or access is off", state: .unknown)
        case .failed(let reason):
            CheckRow(title: "Latest step sample", detail: reason, state: .failed)
        }
    }
}

private struct VerdictView: View {
    let verdict: HealthProbe.Verdict

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.title2.weight(.semibold))
                .accessibilityIdentifier("verdict")
            Text(detail)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
    }

    private var title: String {
        switch verdict {
        case .ready: "Ready to test"
        case .works: "Health access works"
        case .blocked: "Health access is blocked"
        case .unclear: "Not confirmed yet"
        }
    }

    private var detail: String {
        switch verdict {
        case .ready: "Tap Request Health access, then allow Steps."
        case .works: "This install can read from Health."
        case .blocked: "This install cannot read from Health. Copy the report and send it back."
        case .unclear: "The request went through, but no reading came back. Check that Steps is on in Settings, under Health, then try again."
        }
    }
}

private struct CheckRow: View {
    enum CheckState {
        case passed, failed, unknown, waiting

        var symbol: String {
            switch self {
            case .passed: "checkmark.circle.fill"
            case .failed: "xmark.octagon.fill"
            case .unknown: "questionmark.circle"
            case .waiting: "circle.dashed"
            }
        }

        var colour: Color {
            switch self {
            case .passed: .green
            case .failed: .red
            case .unknown, .waiting: .secondary
            }
        }

        var spoken: String {
            switch self {
            case .passed: "Passed"
            case .failed: "Failed"
            case .unknown: "Unknown"
            case .waiting: "Waiting"
            }
        }
    }

    let title: String
    let detail: String
    let state: CheckState

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: state.symbol)
                .foregroundStyle(state.colour)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title). \(state.spoken). \(detail)")
    }
}
