import SwiftUI
import SlipboxCore

// Link types (build list item 4): how each type looks everywhere it shows, and the optional picker.
// Colours and strokes follow the Context map board: Supports green solid, Contradicts accent dashed,
// Extends gold dotted, Example blue solid. The stroke differs as well as the colour, so the graph still
// reads without colour.

extension LinkType {
    var label: LocalizedStringKey {
        switch self {
        case .supports: "Supports"
        case .contradicts: "Contradicts"
        case .extends: "Extends"
        case .example: "Example of"
        }
    }

    var symbol: String {
        switch self {
        case .supports: "hand.thumbsup"
        case .contradicts: "arrow.left.arrow.right"
        case .extends: "arrow.turn.down.right"
        case .example: "diamond"
        }
    }

    var color: ColorToken {
        switch self {
        case .supports: .green
        case .contradicts: .accent
        case .extends: .gold
        case .example: .blue
        }
    }

    /// The edge's dash pattern in the graph and legend. Empty is a solid line.
    var dash: [CGFloat] {
        switch self {
        case .supports, .example: []
        case .contradicts: [5, 4]
        case .extends: [1.5, 4]
        }
    }
}

/// "Type · optional": four chips, at most one on. Tapping the chosen one again clears it.
struct LinkTypePicker: View {
    @Binding var type: LinkType?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Type · optional")
                .typeStyle(.sectionLabel)
                .foregroundStyle(.token(.muted))
                .accessibilityHidden(true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chips }
                Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                    GridRow { chip(.supports); chip(.contradicts) }
                    GridRow { chip(.example); chip(.extends) }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Type of link, optional"))
    }

    @ViewBuilder private var chips: some View {
        ForEach([LinkType.supports, .contradicts, .example, .extends], id: \.self) { chip($0) }
    }

    private func chip(_ t: LinkType) -> some View {
        let on = type == t
        return Button {
            type = on ? nil : t
        } label: {
            Label(t.label, systemImage: t.symbol)
                .typeStyle(.controlStrong)
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(on ? .token(.paper) : .token(t.color == .gold ? .ink : t.color))
                .frame(maxWidth: .infinity, minHeight: 48)
                .padding(.horizontal, 12)
                .background(on ? .token(t.color == .gold ? .ink : t.color) : .token(.surface).opacity(0.6),
                            in: .rect(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(on ? .clear : .token(.ink3), lineWidth: 1)
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A small coloured label for a typed link, with a menu to change or clear the type. Untyped links show
/// "Add type" in the same place.
struct LinkTypeMenu: View {
    let type: LinkType?
    let set: (LinkType?) -> Void

    var body: some View {
        Menu {
            ForEach(LinkType.allCases, id: \.self) { t in
                Button { set(t) } label: {
                    Label(t.label, systemImage: type == t ? "checkmark" : t.symbol)
                }
            }
            if type != nil {
                Divider()
                Button("No type", systemImage: "minus.circle") { set(nil) }
            }
        } label: {
            Group {
                if let type {
                    Label(type.label, systemImage: type.symbol)
                        .foregroundStyle(.token(type.color == .gold ? .ink3 : type.color))
                } else {
                    Label("Add type", systemImage: "plus")
                        .foregroundStyle(.token(.ink4))
                }
            }
            .typeStyle(.supporting)
            .labelStyle(.titleAndIcon)
            .imageScale(.small)
            .frame(minHeight: 32)
            .contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .accessibilityLabel(type.map { Text("Link type: \(Text($0.label))") } ?? Text("Add link type"))
    }
}
