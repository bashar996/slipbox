import SwiftUI
import SlipboxCore

// Small building blocks shared by every feature. Keep them visual; behaviour lives in the store.

/// A Luhmann ID: mono, always left to right in Latin digits, isolated so the bidirectional algorithm
/// cannot reorder it inside an Arabic sentence, and read character by character by VoiceOver.
struct IDText: View {
    let id: String
    var style: TypeStyle = .listID
    var color: ColorToken = .muted

    init(_ id: String, style: TypeStyle = .listID, color: ColorToken = .muted) {
        self.id = id; self.style = style; self.color = color
    }

    var body: some View {
        Text(verbatim: "\u{2066}\(id)\u{2069}")
            .typeStyle(style)
            .foregroundStyle(.token(color))
            // The label leaves out the isolate characters.
            .accessibilityLabel(Text(verbatim: id).speechSpellsOutCharacters())
    }
}

/// The same isolated ID, for use inside a larger `Text` concatenation.
func isolatedID(_ id: String) -> String { "\u{2066}\(id)\u{2069}" }

/// An uppercase section label in `muted`.
struct SectionLabel: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .typeStyle(.sectionLabel)
            .foregroundStyle(.token(.muted))
            .accessibilityAddTraits(.isHeader)
    }
}

/// A view title in Newsreader.
struct ViewTitle: View {
    let text: LocalizedStringKey
    @Environment(\.posture) private var posture
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .typeStyle(posture.isRegular ? .viewTitleRegular : .viewTitle)
            .foregroundStyle(.token(.ink))
            .accessibilityAddTraits(.isHeader)
    }
}

/// Supporting copy in Hanken Grotesk, `ink-4`.
struct SupportingText: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .typeStyle(.supporting)
            .foregroundStyle(.token(.ink4))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// An empty state in italic Newsreader, `ink-4`.
struct EmptyStateText: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .typeStyle(.emptyState)
            .foregroundStyle(.token(.ink4))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The user's own writing: direction set from its content, as `dir="auto"` does in the prototype.
struct UserText: View {
    let text: String
    var style: TypeStyle = .readingBody
    var color: ColorToken = .ink

    var body: some View {
        Text(verbatim: text)
            .typeStyle(style)
            .foregroundStyle(.token(color))
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            // Applied outside the frame so the text starts on its own side, whatever the interface direction.
            .environment(\.layoutDirection, text.isRightToLeft ? .rightToLeft : .leftToRight)
    }
}

extension String {
    /// True when the first strong directional character is Arabic or Hebrew.
    var isRightToLeft: Bool {
        for scalar in unicodeScalars {
            switch scalar.value {
            case 0x0590...0x08FF, 0xFB1D...0xFDFF, 0xFE70...0xFEFF: return true
            case 0x41...0x5A, 0x61...0x7A, 0xC0...0x24F: return false
            default: continue
            }
        }
        return false
    }
}

// MARK: Buttons

/// The primary button: the accent fill with `on-accent` text. "File as 2a3", "Save to inbox".
/// Disabled, it is a dashed outline on a quiet fill with a readable label (Lamplight), not a faded
/// accent: 5.7:1 in dark, 5.9:1 in light.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        configuration.label
            .typeStyle(.controlStrong)
            .foregroundStyle(.token(isEnabled ? .onAccent : .offLabel))
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background {
                if isEnabled {
                    shape.fill(.token(.accent))
                } else {
                    shape.fill(.token(.offFill))
                        .strokeBorder(.token(.edge), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
            }
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// The accent button, for the thing that needs you and for destructive actions. Text on the accent
/// is `on-accent`: white in light, near-black in dark.
struct AccentButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .typeStyle(.controlStrong)
            .foregroundStyle(.token(.onAccent))
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(.token(.accent), in: .rect(cornerRadius: 10, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
    }
}

/// A quiet bordered button: `ink-3` label on the page.
struct GhostButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .typeStyle(.control)
            .foregroundStyle(.token(.ink3))
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.token(.surface).opacity(configuration.isPressed ? 0.9 : 0.5))
                    .strokeBorder(.token(.rule), lineWidth: 1)
            }
            .opacity(isEnabled ? 1 : 0.4)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle { static var slipboxPrimary: PrimaryButtonStyle { .init() } }
extension ButtonStyle where Self == AccentButtonStyle { static var slipboxAccent: AccentButtonStyle { .init() } }
extension ButtonStyle where Self == GhostButtonStyle { static var slipboxGhost: GhostButtonStyle { .init() } }

// MARK: Surfaces

/// A fleeting slip: yellow paper, radius 6. Selected slips use `hl` with a 2 pt ink ring.
struct SlipCard<Content: View>: View {
    var selected = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? .token(.hl) : .token(.slip), in: .rect(cornerRadius: 6, style: .continuous))
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(.token(.ink), lineWidth: 2)
                } else {
                    // In light the yellow paper is its own edge.
                    RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(.cardEdge(light: .clear), lineWidth: 1)
                }
            }
    }
}

/// A card on the page: surface fill, rule border, radius 10 (fields, link cards) or 14 (checklist).
struct Card<Content: View>: View {
    var radius: CGFloat = 14
    var border: ColorToken = .rule
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.token(.surface).opacity(0.7))
                    .strokeBorder(border == .rule ? AnyShapeStyle(.cardEdge) : AnyShapeStyle(.token(border)), lineWidth: 1)
            }
    }
}

/// A text field's placeholder in `faint` (5.2:1 on the panel in dark) instead of the system's dimmer
/// placeholder grey (Lamplight).
func Placeholder(_ key: LocalizedStringKey) -> Text {
    Text(key).foregroundStyle(.token(.faint))
}

/// A text field on the page, in the house style.
struct FieldStyle: ViewModifier {
    var style: TypeStyle = .control
    var invalid = false

    func body(content: Content) -> some View {
        content
            .typeStyle(style)
            .foregroundStyle(.token(.ink))
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minHeight: 44)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.token(.surface))
                    .strokeBorder(invalid ? .token(.accent) : .fieldBorder, lineWidth: 1)
            }
    }
}

extension View {
    func slipboxField(_ style: TypeStyle = .control, invalid: Bool = false) -> some View {
        modifier(FieldStyle(style: style, invalid: invalid))
    }
}

/// A chip: a pill holding a term or an ID.
struct Chip<Label: View>: View {
    @ViewBuilder var label: Label

    var body: some View {
        label
            .padding(.horizontal, 12)
            .frame(minHeight: 32)
            .background {
                Capsule().fill(.token(.surface).opacity(0.7)).strokeBorder(.token(.rule), lineWidth: 1)
            }
    }
}

/// Content rising 6 pt while fading in, on the house curve; a plain fade under Reduce Motion.
struct RiseIn: ViewModifier {
    var delay: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 6)
            .onAppear {
                withAnimation(.timingCurve(0.2, 0.75, 0.2, 1, duration: reduceMotion ? 0.18 : 0.3).delay(delay)) { shown = true }
            }
    }
}

extension View {
    func riseIn(delay: Double = 0) -> some View { modifier(RiseIn(delay: delay)) }
}

/// The Search toolbar item that every screen carries. It opens the root's search sheet.
struct SearchToolbarItem: ToolbarContent {
    @Environment(AppState.self) private var app
    @Environment(\.allAppsAction) private var allApps

    var body: some ToolbarContent {
        // "All apps" (the Quarto shelf), only when a host provides it. A leading item: the first button at
        // the top left on a normal iPhone, the rail's top button on the Duo; one level deeper the
        // system's Back comes first and this sits next to it.
        if let allApps {
            ToolbarItem(placement: .topBarLeading) {
                // Tap for the shelf; hold for a menu of the apps.
                Menu {
                    ForEach(allApps.items) { item in
                        Button {
                            if !item.isHere { item.open() }
                        } label: {
                            if item.isHere { Image(systemName: "checkmark") }
                            Text(verbatim: item.title)
                            Text(verbatim: item.detail)
                        }
                        .accessibilityAddTraits(item.isHere ? .isSelected : [])
                    }
                } label: {
                    Label("All apps", systemImage: "square.grid.2x2")
                } primaryAction: {
                    allApps.open()
                }
                .menuOrder(.fixed)
                .barInk()
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Button("Search", systemImage: "magnifyingglass") { app.searchPresented = true }
                .barInk()
        }
    }
}
