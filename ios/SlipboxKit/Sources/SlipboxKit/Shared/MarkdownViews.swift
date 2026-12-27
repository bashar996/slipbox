import SwiftUI
import SlipboxCore

// Formatting (build list item 6): the reading view of a body, and the formatting controls.

/// One paragraph of a body, read: styles applied, markers gone. List items get a bullet or a box,
/// quotes a rule, headings weight. Inline [[id]] links are chips that open the note (`linkScheme:id`).
struct MarkdownParagraph: View {
    let text: String
    let style: TypeStyle
    let liveById: [String: Note]
    let linkScheme: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var category: UIContentSizeCategory { UIContentSizeCategory(dynamicTypeSize) }

    var body: some View {
        let lines = text.components(separatedBy: "\n").map { ($0, formatLine($0)) }
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, item in
                row(item.0, item.1)
            }
        }
    }

    @ViewBuilder
    private func row(_ line: String, _ f: FormattedLine) -> some View {
        let content = Text(attributed(line, f))
            .typeStyle(style)
            .foregroundStyle(.token(.ink))
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.layoutDirection, line.isRightToLeft ? .rightToLeft : .leftToRight)
        switch f.style {
        case .plain, .heading:
            content.accessibilityAddTraits(f.style == .plain ? [] : .isHeader)
        case .bullet:
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "•").typeStyle(style).foregroundStyle(.token(.ink3)).accessibilityHidden(true)
                content
            }
        case .task(let done):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: done ? "checkmark.square" : "square")
                    .foregroundStyle(.token(done ? .ink3 : .ink))
                    .accessibilityHidden(true)
                content
            }
            .accessibilityElement(children: .combine)
            .accessibilityValue(done ? Text("Done") : Text("Not done"))
        case .quote:
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 1).fill(.token(.rule2)).frame(width: 3).accessibilityHidden(true)
                content.foregroundStyle(.token(.ink2))
            }
        }
    }

    private func font(_ s: InlineStyle, heading: Int?) -> Font {
        if s.contains(.code) || s.contains(.link) {
            return Font(TypeStyle(family: .code, weight: 600, size: style.size * 0.8, textStyle: style.textStyle).uiFont(for: category) as CTFont)
        }
        let grow: CGFloat = switch heading { case 1: 1.3; case 2: 1.18; case 3: 1.08; default: 1 }
        let bold = s.contains(.bold) || heading != nil
        return Font(TypeStyle(family: s.contains(.italic) ? .serifItalic : .serif, weight: bold ? 650 : style.weight,
                              size: style.size * grow, textStyle: style.textStyle).uiFont(for: category) as CTFont)
    }

    private func attributed(_ line: String, _ f: FormattedLine) -> AttributedString {
        var heading: Int?
        if case .heading(let n) = f.style { heading = n }
        var out = AttributedString()
        for (t, s, linkId) in formattedText(f, in: line) {
            if let id = linkId {
                var chip = AttributedString("\u{00A0}→\u{00A0}\u{2066}\(id)\u{2069}\u{00A0}")
                chip.font = font(s, heading: heading)
                if liveById[id] != nil {
                    chip.link = URL(string: "\(linkScheme):\(id)")
                    chip.foregroundColor = .token(.accent)
                    chip.backgroundColor = .token(.accent).opacity(0.08)
                } else {
                    chip.foregroundColor = .token(.muted)
                    chip.strikethroughStyle = .single
                    chip.backgroundColor = .token(.ink).opacity(0.05)
                }
                out += chip
                continue
            }
            var a = AttributedString(t)
            if !s.isEmpty || heading != nil { a.font = font(s, heading: heading) }
            if s.contains(.strike) { a.strikethroughStyle = .single; a.foregroundColor = .token(.ink3) }
            if s.contains(.mark) { a.backgroundColor = .token(.hl) }
            if s.contains(.code) { a.backgroundColor = .token(.ink).opacity(0.07) }
            out += a
        }
        return out
    }
}

// MARK: Controls

/// One formatting control.
private struct FormatButton: Identifiable {
    let command: FormatCommand
    var id: String { command.rawValue }

    var title: LocalizedStringResource {
        switch command {
        case .bold: "Bold"
        case .italic: "Italic"
        case .highlight: "Highlight"
        case .strike: "Strikethrough"
        case .code: "Code"
        case .heading: "Heading"
        case .bullet: "List"
        case .task: "Checklist"
        case .quote: "Quote"
        case .link: "Link to note"
        }
    }

    var symbol: String {
        switch command {
        case .bold: "bold"
        case .italic: "italic"
        case .highlight: "highlighter"
        case .strike: "strikethrough"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .heading: "textformat.size"
        case .bullet: "list.bullet"
        case .task: "checklist"
        case .quote: "text.quote"
        case .link: "link"
        }
    }

    static let rail: [FormatButton] = [.bold, .italic, .highlight, .heading, .bullet, .quote, .link, .code].map(FormatButton.init)
    static let bar: [FormatButton] = [.bold, .italic, .highlight, .link, .bullet, .task, .quote, .heading, .code, .strike].map(FormatButton.init)

    @MainActor func isOn(_ c: MarkdownEditorController) -> Bool {
        switch command {
        case .bold: c.styles.contains(.bold)
        case .italic: c.styles.contains(.italic)
        case .highlight: c.styles.contains(.mark)
        case .strike: c.styles.contains(.strike)
        case .code: c.styles.contains(.code)
        case .heading: if case .heading = c.lineStyle { true } else { false }
        case .bullet: c.lineStyle == .bullet
        case .task: if case .task = c.lineStyle { true } else { false }
        case .quote: c.lineStyle == .quote
        case .link: false
        }
    }
}

/// The symbol rail on the Duo's open page: a column of formatting buttons, then Done.
struct FormattingRail: View {
    let controller: MarkdownEditorController

    var body: some View {
        ScrollView(.vertical) {
            VStack(spacing: 5) {
                ForEach(FormatButton.rail) { b in
                    FormatButtonView(button: b, controller: controller)
                }
            }
            .padding(.vertical, 8)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: 60)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
        .keepsKeyboard()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Formatting"))
    }
}

/// The same controls in a row, for the bar above the keyboard when there's one page.
struct FormattingBarItems: View {
    let controller: MarkdownEditorController

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 2) {
                ForEach(FormatButton.bar) { b in
                    FormatButtonView(button: b, controller: controller, compact: true)
                }
            }
            .padding(.horizontal, 6)
        }
        .scrollIndicators(.hidden)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Formatting"))
    }
}

private struct FormatButtonView: View {
    let button: FormatButton
    let controller: MarkdownEditorController
    var compact = false

    var body: some View {
        let on = button.isOn(controller)
        Button {
            controller.apply(button.command)
        } label: {
            Image(systemName: button.symbol)
                .font(.system(size: 17, weight: .medium))
                .frame(width: compact ? 44 : 48, height: 44)
                .foregroundStyle(on ? .token(.selLabel) : .token(.ink))
                .background(on ? .token(.selFill) : .clear, in: .rect(cornerRadius: 12, style: .continuous))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(button.title))
        .accessibilityAddTraits(on ? .isSelected : [])
        .help(Text(button.title))
    }
}
