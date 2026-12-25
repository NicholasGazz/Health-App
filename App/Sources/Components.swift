import AppState
import HealthCore
import SwiftUI

// MARK: Words and symbols

struct StatusLabel: View {
    let status: GuidelineStatus
    var text: String?
    var size: CGFloat = 13

    static func symbol(_ status: GuidelineStatus) -> String {
        switch status {
        case .within: "checkmark.circle"
        case .slightlyOutside, .outside: "diamond"
        case .wellOutside: "exclamationmark.triangle"
        case .note: "info.circle"
        case .noGuideline: "circle.dashed"
        }
    }
    static func colour(_ status: GuidelineStatus) -> Color {
        switch status {
        case .within: Tint.teal.colour
        case .slightlyOutside, .outside: Theme.caution
        case .wellOutside: Theme.warning
        case .note, .noGuideline: Theme.sub
        }
    }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: Self.symbol(status)).accessibilityHidden(true)
            Text(text ?? status.name)
        }
        .type(size, .semibold, Self.colour(status))
    }
}

/// Filled dots show how sure a trend is, so it never relies on colour.
struct TrendTag: View {
    let label: Finding.Label?
    var isSteady = false

    static func name(_ label: Finding.Label?) -> String {
        switch label { case .early: "Early sign"; case .likely: "Likely trend"; case .established: "Established trend"; case nil: "Record" }
    }
    private var filled: Int { switch label { case .early: 1; case .likely: 2; case .established: 3; case nil: 0 } }

    var body: some View {
        HStack(spacing: 6) {
            if label == nil {
                Image(systemName: isSteady ? "minus" : "arrow.up").accessibilityHidden(true)
            } else {
                HStack(spacing: 3) {
                    ForEach(0..<3, id: \.self) { i in
                        Circle().strokeBorder(Theme.sub, lineWidth: 1.5).background(Circle().fill(i < filled ? Theme.sub : .clear)).frame(width: 6, height: 6)
                    }
                }
                .accessibilityHidden(true)
            }
            Text(isSteady ? "Steady" : Self.name(label))
        }
        .type(12, .semibold, Theme.sub)
    }
}

struct SampleLabel: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if model.isSample {
            Text("Sample data").type(12, .semibold, Theme.sub).padding(.horizontal, 9).padding(.vertical, 3).background(Theme.raised, in: .capsule)
                .accessibilityLabel("Sample data. None of this is yours.")
        }
    }
}

struct BigValue: View {
    let parts: ValueFormat.Parts
    var size: CGFloat = 28
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(parts.number).type(size, .bold).monospacedDigit()
            if !parts.unit.isEmpty { Text(parts.unit).type(size * 0.45 + 2, .semibold, Theme.sub) }
        }
        .lineLimit(1).minimumScaleFactor(0.6)
        .accessibilityElement(children: .ignore).accessibilityLabel(parts.text)
    }
}

struct Heading: View {
    let text: String
    var link: String?
    var action: () -> Void = {}
    init(_ text: String, link: String? = nil, action: @escaping () -> Void = {}) { self.text = text; self.link = link; self.action = action }
    var body: some View {
        HStack {
            Text(text).type(20, .bold).accessibilityAddTraits(.isHeader)
            Spacer()
            if let link { Button(link, action: action).type(15, .semibold, Tint.teal.colour).frame(minWidth: 44, minHeight: 44, alignment: .trailing).contentShape(.rect) }
        }
        .frame(minHeight: 30)
    }
}

// MARK: Controls

struct RoundButton: View {
    let symbol: String
    let label: String
    var isOn = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).type(18, .semibold, isOn ? Theme.text : Theme.faint.opacity(0.6)).frame(width: 44, height: 44).contentShape(.circle)
        }
        .buttonStyle(.plain).floating(in: .circle).disabled(!isOn).accessibilityLabel(label)
    }
}

struct WideButton: View {
    enum Kind { case filled, soft, bad }
    let title: String
    var symbol: String?
    var kind = Kind.filled
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
                Text(title)
            }
            .type(17, .semibold, kind == .filled ? Theme.onAccent : kind == .bad ? Theme.warning : Theme.text)
            .padding(.horizontal, 18).padding(.vertical, 12).frame(maxWidth: .infinity, minHeight: 52)
            .background(kind == .filled ? Tint.teal.colour : Theme.raised, in: .capsule)
        }
        .buttonStyle(Pressed())
    }
}

/// Answers a touch straight away.
struct Pressed: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var still
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !still ? 0.98 : 1).opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct Segments<Value: Hashable>: View {
    let options: [(value: Value, name: String, spoken: String)]
    @Binding var selection: Value
    let label: String
    /// Nothing is marked as chosen, because something else decides.
    var isOff = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize, isOff {
            Menu { ForEach(options, id: \.value) { option in Button(option.spoken) { selection = option.value } } } label: { Text(label) }.frame(minHeight: 44)
        } else if typeSize.isAccessibilitySize {
            Picker(label, selection: $selection) { ForEach(options, id: \.value) { Text($0.spoken).tag($0.value) } }.pickerStyle(.menu)
        } else {
            HStack(spacing: 2) {
                ForEach(options, id: \.value) { option in
                    let isOn = option.value == selection && !isOff
                    Button { selection = option.value } label: {
                        Text(option.name).type(14, .semibold, isOn ? Theme.text : Theme.sub).lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity, minHeight: 36).background(isOn ? Theme.selected : .clear, in: .capsule).contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityLabel(option.spoken).accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .padding(4).background(Theme.raised, in: .capsule).accessibilityElement(children: .contain).accessibilityLabel(label)
        }
    }
}

extension Segments where Value: RawRepresentable, Value.RawValue == String {
    init(_ label: String, _ values: [Value], selection: Binding<Value>, spoken: @escaping (Value) -> String = { $0.rawValue }, isOff: Bool = false) {
        self.init(options: values.map { ($0, $0.rawValue, spoken($0)) }, selection: selection, label: label, isOff: isOff)
    }
}

struct Chips<Value: Hashable>: View {
    let options: [(value: Value, name: String)]
    let selected: Value?
    let choose: (Value) -> Void
    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(options, id: \.value) { option in
                        let isOn = option.value == selected
                        Button { choose(option.value) } label: {
                            Text(option.name).type(15, .semibold, isOn ? Theme.background : Theme.sub).padding(.horizontal, 17).frame(minHeight: 44)
                                .background(isOn ? Theme.text : Theme.raised, in: .capsule)
                        }
                        .buttonStyle(Pressed()).id(option.value).accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
                .padding(.horizontal, Theme.margin)
            }
            .scrollIndicators(.hidden).padding(.horizontal, -Theme.margin)
            .onAppear { if let selected { reader.scrollTo(selected, anchor: .center) } }
        }
    }
}

/// Tags that wrap onto more lines.
struct TagPicker: View {
    let options: [String]
    @Binding var chosen: Set<String>
    var body: some View {
        Flow(spacing: 8) {
            ForEach(options, id: \.self) { option in
                let isOn = chosen.contains(option)
                Button { if isOn { chosen.remove(option) } else { chosen.insert(option) } } label: {
                    HStack(spacing: 6) {
                        if isOn { Image(systemName: "checkmark").type(13, .bold, Tint.teal.colour) }
                        Text(option).type(15, .semibold)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 44).background(isOn ? Theme.raised : .clear, in: .capsule)
                    .overlay { Capsule().strokeBorder(isOn ? Tint.teal.colour : Theme.line, lineWidth: 1.5) }
                }
                .buttonStyle(Pressed()).accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}

struct Flow: Layout {
    var spacing: CGFloat
    private func rows(_ width: CGFloat, _ subviews: Subviews) -> (places: [CGPoint], size: CGSize) {
        var places: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, tall: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            var size = view.sizeThatFits(.unspecified)
            // Long text wraps inside the row. Otherwise it would push the whole screen wider than the phone.
            if size.width > width { size = view.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if x > 0, x + size.width > width { x = 0; y += tall + spacing; tall = 0 }
            places.append(CGPoint(x: x, y: y))
            x += size.width + spacing; tall = max(tall, size.height); widest = max(widest, x - spacing)
        }
        return (places, CGSize(width: widest, height: y + tall))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { rows(proposal.width ?? .infinity, subviews).size }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, place) in zip(subviews, rows(bounds.width, subviews).places) {
            view.place(at: CGPoint(x: bounds.minX + place.x, y: bounds.minY + place.y), proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }
}

// MARK: Lists

/// A card of rows with a small title above and a note below.
struct ListCard<Content: View>: View {
    var title: String?
    var note: String?
    @ViewBuilder let content: Content
    init(_ title: String? = nil, note: String? = nil, @ViewBuilder content: () -> Content) { self.title = title; self.note = note; self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title { Text(title).type(14, .semibold, Theme.sub).padding(.horizontal, 4).accessibilityAddTraits(.isHeader) }
            VStack(spacing: 0) { Divided { content } }.padding(.horizontal, 16).padding(.vertical, 2).background(Theme.card, in: .rect(cornerRadius: Theme.radius))
            if let note { Text(note).type(13, .regular, Theme.sub).padding(.horizontal, 4) }
        }
    }
}

/// Puts a hairline between rows, and none after the last.
struct Divided<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        Group(subviews: content) { rows in
            ForEach(rows) { row in
                row
                if row.id != rows.last?.id { Rectangle().fill(Theme.line).frame(height: 1).accessibilityHidden(true) }
            }
        }
    }
}

struct Row<Trailing: View>: View {
    let title: String
    var detail: String?
    var symbol: String?
    var tint: Color = Theme.sub
    var titleColour: Color = Theme.text
    @ViewBuilder let trailing: Trailing
    init(_ title: String, _ detail: String? = nil, symbol: String? = nil, tint: Color = Theme.sub, titleColour: Color = Theme.text, @ViewBuilder trailing: () -> Trailing) {
        self.title = title; self.detail = detail; self.symbol = symbol; self.tint = tint; self.titleColour = titleColour; self.trailing = trailing()
    }
    var body: some View {
        HStack(spacing: 12) {
            if let symbol { Image(systemName: symbol).type(19, .medium, tint).fixedSize().frame(minWidth: 26).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).type(16, .medium, titleColour)
                if let detail, !detail.isEmpty { Text(detail).type(13, .regular, Theme.sub) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            trailing
        }
        .padding(.vertical, 7).frame(minHeight: 52).contentShape(.rect)
    }
}
extension Row where Trailing == EmptyView {
    init(_ title: String, _ detail: String? = nil, symbol: String? = nil, tint: Color = Theme.sub, titleColour: Color = Theme.text) {
        self.init(title, detail, symbol: symbol, tint: tint, titleColour: titleColour) { EmptyView() }
    }
}

struct Chevron: View {
    var value: String?
    var body: some View {
        HStack(spacing: 6) {
            if let value { Text(value).type(16, .regular, Theme.sub).multilineTextAlignment(.trailing) }
            Image(systemName: "chevron.right").type(13, .semibold, Theme.faint).accessibilityHidden(true)
        }
    }
}

/// A row that opens another screen.
struct LinkRow: View {
    let route: Route
    let title: String
    var detail: String?
    var symbol: String?
    var tint: Color = Theme.sub
    var value: String?
    init(_ title: String, _ detail: String? = nil, symbol: String? = nil, tint: Color = Theme.sub, value: String? = nil, to route: Route) {
        self.title = title; self.detail = detail; self.symbol = symbol; self.tint = tint; self.value = value; self.route = route
    }
    var body: some View {
        NavigationLink(value: route) { Row(title, detail, symbol: symbol, tint: tint) { Chevron(value: value) } }.buttonStyle(.plain)
    }
}

struct ButtonRow: View {
    let title: String
    var detail: String?
    var symbol: String?
    var tint: Color = Tint.teal.colour
    var titleColour: Color = Theme.text
    var value: String?
    var opens = false
    let action: () -> Void
    init(_ title: String, _ detail: String? = nil, symbol: String? = nil, tint: Color = Tint.teal.colour, titleColour: Color = Theme.text, value: String? = nil, opens: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.detail = detail; self.symbol = symbol; self.tint = tint; self.titleColour = titleColour; self.value = value; self.opens = opens; self.action = action
    }
    var body: some View {
        Button(action: action) {
            Row(title, detail, symbol: symbol, tint: tint, titleColour: titleColour) {
                if opens { Chevron(value: value) } else if let value { Text(value).type(16, .regular, Theme.sub) }
            }
        }
        .buttonStyle(.plain)
    }
}

struct SwitchRow: View {
    let title: String
    var detail: String?
    var symbol: String?
    var tint: Color = Tint.teal.colour
    @Binding var isOn: Bool
    init(_ title: String, _ detail: String? = nil, symbol: String? = nil, tint: Color = Tint.teal.colour, isOn: Binding<Bool>) {
        self.title = title; self.detail = detail; self.symbol = symbol; self.tint = tint; _isOn = isOn
    }
    var body: some View {
        Toggle(isOn: $isOn) { Row(title, detail, symbol: symbol, tint: tint) }.tint(Tint.teal.colour)
    }
}

/// A row that picks one of several choices.
struct ChoiceRow<Value: Hashable>: View {
    let title: String
    var detail: String?
    var symbol: String?
    let options: [(value: Value, name: String)]
    @Binding var selection: Value
    var body: some View {
        Menu {
            Picker(title, selection: $selection) { ForEach(options, id: \.value) { Text($0.name).tag($0.value) } }
        } label: {
            Row(title, detail, symbol: symbol, tint: Tint.teal.colour) {
                HStack(spacing: 6) {
                    Text(options.first { $0.value == selection }?.name ?? "").type(16, .regular, Theme.sub)
                    Image(systemName: "chevron.up.chevron.down").type(12, .semibold, Theme.faint).accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

struct Paragraph: View {
    let text: String
    var size: CGFloat = 16
    var colour: Color = Theme.text
    init(_ text: String, _ size: CGFloat = 16, _ colour: Color = Theme.text) { self.text = text; self.size = size; self.colour = colour }
    var body: some View { Text(text).type(size, .regular, colour).lineSpacing(3).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true) }
}

struct SourceLine: View {
    let text: String
    var tint: Color
    init(_ text: String, tint: Color = Theme.sub) { self.text = text; self.tint = tint }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) { Image(systemName: "book").accessibilityHidden(true); Text(text) }.type(13, .regular, tint)
    }
}

struct Bullets: View {
    let items: [String]
    var tint: Color = Theme.sub
    @ScaledMetric private var dot: CGFloat = 6
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle().fill(tint).frame(width: dot, height: dot).alignmentGuide(.firstTextBaseline) { $0[.bottom] + dot / 2 }.accessibilityHidden(true)
                    Paragraph(item)
                }
            }
        }
    }
}

// MARK: Screens

/// The shared shape of a screen: a scrolling column on the app's background.
struct Screen<Content: View>: View {
    var gap: CGFloat = 18
    @ViewBuilder let content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: gap) { content }.padding(.horizontal, Theme.margin).padding(.top, 8).padding(.bottom, 32).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea()).scrollDismissesKeyboard(.interactively)
    }
}

struct EmptyNote: View {
    let symbol: String
    let title: String
    let text: String
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol).type(46, .light, Theme.sub).accessibilityHidden(true)
            Text(title).type(24, .bold).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
            Text(text).type(16, .regular, Theme.sub).multilineTextAlignment(.center).lineSpacing(3)
        }
        .frame(maxWidth: .infinity).padding(.horizontal, 14).padding(.vertical, 40)
    }
}

struct TextBox: View {
    let prompt: String
    @Binding var text: String
    var symbol: String?
    var body: some View {
        HStack(spacing: 10) {
            if let symbol { Image(systemName: symbol).type(17, .regular, Theme.sub).accessibilityHidden(true) }
            TextField(prompt, text: $text).type(17, .medium)
            if symbol != nil, !text.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { text = "" }.labelStyle(.iconOnly).foregroundStyle(Theme.faint).frame(minWidth: 44, minHeight: 44)
            }
        }
        .padding(.horizontal, 14).frame(minHeight: 50).background(Theme.raised, in: .rect(cornerRadius: 14))
    }
}

struct Captioned<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) { self.title = title; self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).type(14, .semibold, Theme.sub).padding(.horizontal, 4)
            content
        }
    }
}
