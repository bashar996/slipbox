import SwiftUI
import SlipboxCore

// Typing [[ (build list item 5). While "[[" is open in the note on page B, page A shows the notes that match
// what follows it, and "New note". Picking one writes "[[id]]" in place. With one page (compact width, or
// focus mode) the same list sits under the editor. A hardware keyboard moves through it with ↑ ↓, picks
// with Return and closes it with Escape.

/// The "[[" being typed, which note it's in, and the highlighted row.
struct InlineLinkState: Equatable {
    let noteId: String
    var open: OpenInlineLink
    var highlight = 0
}

/// A row picked in the list, waiting for the editor to write it in.
enum InlineLinkPick: Equatable {
    case note(String)
    case newNote(title: String)
}

extension InlineLinkState {
    /// The suggested note IDs, then "New note" when something is typed.
    func rows(in box: Box) -> [InlineLinkPick] {
        var rows = inlineLinkSuggestions(open.query, in: box, excluding: noteId).map(InlineLinkPick.note)
        if !open.query.isEmpty { rows.append(.newNote(title: open.query)) }
        return rows
    }
}

/// The list of matching notes. `compact` trims it for the space under the editor.
struct InlineLinkSuggestionList: View {
    let state: InlineLinkState
    var compact = false
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        let rows = state.rows(in: store.box)
        let notes = rows.filter { if case .note = $0 { true } else { false } }.count
        VStack(alignment: .leading, spacing: compact ? 4 : 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: "[[")
                    .typeStyle(.openNoteID)
                    .foregroundStyle(.token(.accent))
                Text(verbatim: state.open.query)
                    .typeStyle(.controlStrong)
                    .foregroundStyle(.token(.ink))
                Spacer(minLength: 8)
                Text(notes == 1 ? "1 note" : "\(notes) notes")
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.muted))
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("Notes matching \(state.open.query)"))
            ForEach(Array(rows.prefix(compact ? 4 : 7).enumerated()), id: \.offset) { i, row in
                rowView(row, highlighted: i == state.highlight)
            }
        }
        .padding(compact ? 10 : 12)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func rowView(_ row: InlineLinkPick, highlighted: Bool) -> some View {
        Button {
            app.inlineLinkPick = row
        } label: {
            Group {
                switch row {
                case .note(let id): noteRow(id)
                case .newNote(let title):
                    Label {
                        Text("New note “\(trunc(title, 30))”")
                    } icon: {
                        Image(systemName: "plus")
                    }
                    .typeStyle(.control)
                    .foregroundStyle(.token(.accent))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.horizontal, 10)
            .background(highlighted ? .token(.surface) : .clear, in: .rect(cornerRadius: 10, style: .continuous))
            .overlay {
                if highlighted {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.token(.ink3), lineWidth: 1)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(highlighted ? .isSelected : [])
    }

    @ViewBuilder
    private func noteRow(_ id: String) -> some View {
        let note = store.note(id)
        let backs = store.liveNotes.filter { $0.links.contains { $0.to == id } }.count
        let source = store.box.sources.first { $0.id == note?.source }
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            IDText(id, style: .openNoteID, color: .accent)
                .frame(minWidth: 34, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(highlightedTitle(note?.title ?? ""))
                    .typeStyle(.control)
                    .foregroundStyle(.token(.ink))
                    .lineLimit(compact ? 1 : 2)
                if !compact, backs > 0 || source != nil {
                    detail(backs: backs, source: source)
                        .typeStyle(.supporting)
                        .foregroundStyle(.token(.ink4))
                        .lineLimit(1)
                }
            }
        }
    }

    private func detail(backs: Int, source: Source?) -> Text {
        let linked = backs == 0 ? nil : backs == 1 ? Text("Linked from 1 note") : Text("Linked from \(backs) notes")
        let src = source.map { Text(verbatim: "\($0.author), \(trunc($0.title, 28))") }
        switch (linked, src) {
        case let (l?, s?): return Text("\(l) · \(s)")
        case let (l?, nil): return l
        case let (nil, s?): return s
        default: return Text(verbatim: "")
        }
    }

    /// The title with the typed text marked, as on the board.
    private func highlightedTitle(_ title: String) -> AttributedString {
        var a = AttributedString(trunc(title, 70))
        let q = state.open.query
        guard !q.isEmpty, let r = a.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) else { return a }
        a[r].backgroundColor = .token(.hl)
        return a
    }
}

extension AppState {
    /// Moves the highlight by `delta`, wrapping, over `count` rows.
    func moveInlineLinkHighlight(_ delta: Int, count: Int) {
        guard var s = inlineLink, count > 0 else { return }
        s.highlight = (s.highlight + delta + count) % count
        inlineLink = s
    }
}
