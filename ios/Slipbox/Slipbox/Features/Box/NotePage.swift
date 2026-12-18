import SwiftUI
import UIKit
import SlipboxCore

/// Page B of the Box tab: the note, read or edited, with the checklist and the thinking prompt
/// beneath it (handover section 7, "Box: the note"; prototype `vNote`).
struct NotePage: View {
    let note: Note
    let actions: BoxActions

    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage(Preferences.coachingKey) private var coaching: CoachingLevel = .strong
    @State private var promptIndex = 0
    @FocusState private var titleFocused: Bool
    @FocusState private var bodyFocused: Bool
    /// The body's caret, to spot a "[[" being typed (item 5).
    @State private var bodySelection: TextSelection?

    /// A note with no title and no body is always shown for editing, as in the prototype.
    static func isEditing(_ note: Note, app: AppState) -> Bool {
        app.editing || (note.title.isEmpty && note.body.isEmpty)
    }

    private var editing: Bool { Self.isEditing(note, app: app) }
    private var focusing: Bool { app.focus && posture == .open }

    private var titleStyle: TypeStyle {
        if focusing { return .noteTitleFocus }
        return posture == .compact || posture == .book ? .noteTitle : .noteTitleOpen
    }

    private var bodyStyle: TypeStyle {
        if focusing { return .readingBodyFocus }
        return posture == .compact || posture == .book ? .readingBody : .readingBodyOpen
    }

    private var padding: EdgeInsets {
        switch posture {
        case .compact: EdgeInsets(top: 24, leading: 18, bottom: 22, trailing: 18)
        case .book: EdgeInsets(top: 22, leading: 22, bottom: 18, trailing: 22)
        case .portrait, .tabletop: EdgeInsets(top: 20, leading: 28, bottom: 18, trailing: 28)
        case .open: focusing ? EdgeInsets(top: 36, leading: 40, bottom: 36, trailing: 40)
                             : EdgeInsets(top: 24, leading: 38, bottom: 22, trailing: 38)
        }
    }

    /// "Why are they linked?" after a note was dropped on this page or picked with Link to….
    @ViewBuilder
    private var linkCard: some View {
        @Bindable var app = app
        if let draft = app.linkDraft, draft.from == note.id {
            LinkReasonCard(draft: Binding(get: { app.linkDraft ?? draft }, set: { app.linkDraft = $0 }),
                           cancel: { app.linkDraft = nil },
                           confirm: {
                               if let d = app.linkDraft { store.link(d) }
                               app.linkDraft = nil
                           })
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    var body: some View {
        let liveById = store.liveById
        let checks = noteChecks(note, liveById: liveById, index: store.box.index)
        let shows = coachingShows(coaching)
        let missing = note.links.filter { liveById[$0.to] != nil && jsTrim($0.reason).isEmpty }.count

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header(liveById: liveById, done: checks.filter(\.done).count)
                VStack(alignment: .leading, spacing: 14) {
                    if editing, let prompt = note.prompt { answering(prompt) }
                    IDText(note.id, style: .openNoteID, color: .accent)
                    if editing { editor } else { reading(liveById: liveById) }
                    if missing > 0 && !editing {
                        Button("\(missing) links without a reason") { actions.showConnections() }
                            .buttonStyle(.plain)
                            .typeStyle(.controlStrong)
                            .foregroundStyle(.token(.accent))
                            .frame(minHeight: 44)
                    }
                    if shows.checklist && !focusing {
                        ChecklistCard(note: note, checks: checks, showPrompt: shows.prompt,
                                      promptIndex: $promptIndex, actions: actions)
                    }
                }
                .frame(maxWidth: focusing ? 680 : 660, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .padding(padding)
        }
        .scrollDismissesKeyboard(.interactively)
        .linkDropTarget(for: note.id)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                // With one page, the "[[" suggestions ride just above the keyboard.
                if !pageAShows, let state = app.inlineLink, state.noteId == note.id {
                    InlineLinkSuggestionList(state: state, compact: true)
                        .background {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(.token(.paper))
                                .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
                        }
                        .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.token(.ink3), lineWidth: 1) }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                }
                linkCard
            }
        }
        .onAppear(perform: focusNewNote)
        .onChange(of: note.id) { focusNewNote(); app.inlineLink = nil }
        .onChange(of: bodySelection) { trackInlineLink() }
        .onChange(of: note.body) { trackInlineLink() }
        .onChange(of: bodyFocused) { trackInlineLink() }
        .onChange(of: editing) { if !editing { app.inlineLink = nil } }
        .onChange(of: app.inlineLinkPick) { if let pick = app.inlineLinkPick { insert(pick) } }
    }

    // MARK: Typing [[ (item 5)

    /// Page A shows the suggestions when it's on screen; otherwise they go under the editor.
    private var pageAShows: Bool { posture.isRegular && !focusing }

    /// Opens, updates or closes the suggestions from the caret.
    private func trackInlineLink() {
        let text = note.body
        guard editing, bodyFocused, case .selection(let r)? = bodySelection?.indices, r.isEmpty,
              r.lowerBound <= text.endIndex,
              let open = openInlineLink(in: text, caret: text.utf16.distance(from: text.startIndex, to: r.lowerBound))
        else {
            if app.inlineLink?.noteId == note.id { app.inlineLink = nil }
            return
        }
        guard app.inlineLink?.open != open else { return }
        let opening = app.inlineLink == nil
        app.inlineLink = InlineLinkState(noteId: note.id, open: open)
        if opening {
            AccessibilityNotification.Announcement(String(localized: "Link suggestions. Pick a note to link.")).post()
        }
    }

    /// Writes the picked note's "[[id]]" where "[[" was typed. "New note" files a note after this one first.
    private func insert(_ pick: InlineLinkPick) {
        app.inlineLinkPick = nil
        guard let state = app.inlineLink, state.noteId == note.id else { return }
        let id: String
        switch pick {
        case .note(let target): id = target
        case .newNote(let title):
            id = store.createNote(nextChild(note.id, store.box.notes))
            store.setTitle(id, title)
            store.showToast("Created \(isolatedID(id)). It's in the sequence for later.")
        }
        let done = completeInlineLink(in: note.body, state.open, id: id)
        store.setBody(note.id, done.text)
        app.inlineLink = nil
        bodySelection = TextSelection(insertionPoint: String.Index(utf16Offset: done.caret, in: done.text))
        bodyFocused = true
    }

    /// ↑ ↓ Return and Escape from a hardware keyboard while suggestions are open.
    private func inlineLinkKey(_ press: KeyPress) -> KeyPress.Result {
        guard let state = app.inlineLink, state.noteId == note.id else { return .ignored }
        let rows = state.rows(in: store.box)
        switch press.key {
        case .downArrow: app.moveInlineLinkHighlight(1, count: rows.count); return .handled
        case .upArrow: app.moveInlineLinkHighlight(-1, count: rows.count); return .handled
        case .return:
            guard rows.indices.contains(state.highlight) else { return .ignored }
            app.inlineLinkPick = rows[state.highlight]; return .handled
        case .escape: app.inlineLink = nil; return .handled
        default: return .ignored
        }
    }

    private func focusNewNote() {
        if editing && note.title.isEmpty { titleFocused = true }
    }

    // MARK: Header

    private func header(liveById: [String: Note], done: Int) -> some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(spacing: 5) {
                Text("Slip-box")
                ForEach(lineage(note.id).dropFirst().reversed().filter { liveById[$0] != nil }, id: \.self) { id in
                    Text(verbatim: "/").accessibilityHidden(true)
                    Button { actions.open(id) } label: {
                        IDText(id, style: .listID, color: .ink4)
                            .frame(minWidth: 28, minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .typeStyle(.supporting)
            .foregroundStyle(.token(.ink4))
            .lineLimit(1)
            .layoutPriority(-1)
            Spacer(minLength: 4)
            Text(verbatim: "\(done)/5")
                .typeStyle(.badge)
                .foregroundStyle(.token(.ink3))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.token(.ink).opacity(0.06), in: .capsule)
                .accessibilityLabel(Text("\(done) of 5 checks"))
            Text("Permanent")
                .typeStyle(.sectionLabel)
                .foregroundStyle(.token(.ink))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(.token(.ink), lineWidth: 1) }
            if posture == .open || posture == .tabletop {
                Text("Edited \(Text(ago(note.edited, now: store.now).localized))")
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.ink4))
                    .lineLimit(1)
            }
        }
    }

    private func answering(_ prompt: String) -> some View {
        HStack(spacing: 12) {
            Rectangle().fill(.token(.accent)).frame(width: 2)
            Text("Answering: \(prompt)")
                .typeStyle(.prompt)
                .foregroundStyle(.token(.ink4))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Reading

    @ViewBuilder
    private func reading(liveById: [String: Note]) -> some View {
        Group {
            if jsTrim(note.title).isEmpty {
                Text("Untitled").typeStyle(titleStyle).foregroundStyle(.token(.ink))
            } else {
                UserText(text: jsTrim(note.title), style: titleStyle)
            }
        }
        .accessibilityAddTraits(.isHeader)

        let paras = paragraphs(note.body)
        if paras.isEmpty {
            EmptyStateText("No explanation yet.")
        } else {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(paras.enumerated()), id: \.offset) { _, p in
                    Text(paragraphText(p, liveById: liveById))
                        .typeStyle(bodyStyle)
                        .foregroundStyle(.token(.ink))
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .environment(\.layoutDirection, p.isRightToLeft ? .rightToLeft : .leftToRight)
                }
            }
            .environment(\.openURL, OpenURLAction { url in
                guard url.scheme == Self.linkScheme else { return .systemAction }
                actions.open(String(url.absoluteString.dropFirst(Self.linkScheme.count + 1)))
                return .handled
            })
        }

        if let src = store.source(note.source) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                SourceBadge()
                Text(sourceLine(src))
                    .foregroundStyle(.token(.ink4))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private static let linkScheme = "slipbox-note"

    private var category: UIContentSizeCategory { UIContentSizeCategory(dynamicTypeSize) }

    /// A paragraph with its inline `[[id]]` links as ID chips. A live target is a tappable link;
    /// a deleted or missing one is struck through and muted.
    private func paragraphText(_ p: String, liveById: [String: Note]) -> AttributedString {
        let mono = TypeStyle(family: .mono, weight: 600, size: bodyStyle.size * 0.8, textStyle: bodyStyle.textStyle)
        let monoFont = Font(mono.uiFont(for: category) as CTFont)
        var out = AttributedString()
        for seg in inlineSegments(p) {
            switch seg {
            case .text(let t):
                out += AttributedString(t)
            case .link(let id):
                var chip = AttributedString("\u{00A0}→\u{00A0}\u{2066}\(id)\u{2069}\u{00A0}")
                chip.font = monoFont
                if liveById[id] != nil {
                    chip.link = URL(string: "\(Self.linkScheme):\(id)")
                    chip.foregroundColor = .token(.accent)
                    chip.backgroundColor = .token(.accent).opacity(0.08)
                } else {
                    chip.foregroundColor = .token(.muted)
                    chip.strikethroughStyle = .single
                    chip.backgroundColor = .token(.ink).opacity(0.05)
                }
                out += chip
            }
        }
        return out
    }

    /// "Author, *Title* (year), p. n"
    private func sourceLine(_ src: Source) -> AttributedString {
        let sans = Font(TypeStyle.supporting.uiFont(for: category) as CTFont)
        let italic = TypeStyle(family: .serifItalic, weight: 400, size: 14, textStyle: .footnote)
        func plain(_ s: String) -> AttributedString {
            var a = AttributedString(s)
            a.font = sans
            return a
        }
        var title = AttributedString(src.title)
        title.font = Font(italic.uiFont(for: category) as CTFont)
        var line = plain("\(src.author), ") + title
        if !src.year.isEmpty { line += plain(" (\(src.year))") }
        if !note.page.isEmpty { line += plain(String(localized: ", p. \(note.page)")) }
        return line
    }

    // MARK: Editing

    @ViewBuilder
    private var editor: some View {
        TextField("State the idea as a claim", text: binding(\.title, store.setTitle), axis: .vertical)
            .typeStyle(titleStyle)
            .foregroundStyle(.token(.ink))
            .focused($titleFocused)
            .accessibilityLabel(Text("State the idea as a claim"))
        TextField("Explain it in your own words, as if to someone who hasn't read the source. Type [[2a]] to link inline.",
                  text: binding(\.body, store.setBody), selection: $bodySelection, axis: .vertical)
            .lineLimit(8...)
            .focused($bodyFocused)
            .onKeyPress(keys: [.downArrow, .upArrow, .return, .escape], action: inlineLinkKey)
            .typeStyle(bodyStyle)
            .foregroundStyle(.token(.ink))
            .padding(14)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.token(.surface).opacity(0.5))
                    .strokeBorder(.token(.rule), lineWidth: 1)
            }
            .accessibilityLabel(Text("Explain it in your own words"))
        HStack(spacing: 8) {
            SourceBadge()
            Picker("Source", selection: binding(\.source, store.setSource)) {
                Text("No source: my own thinking").tag("")
                ForEach(store.box.sources) { s in
                    Text(verbatim: "\(s.author) — \(trunc(s.title, 38))").tag(s.id)
                }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)
            .slipboxField()
            TextField("p.", text: binding(\.page, store.setPage))
                .frame(width: 64)
                .slipboxField()
                .accessibilityLabel(Text("Page"))
        }
    }

    private func binding(_ key: KeyPath<Note, String>, _ set: @escaping (String, String) -> Void) -> Binding<String> {
        let id = note.id
        return Binding(get: { store.note(id)?[keyPath: key] ?? "" }, set: { set(id, $0) })
    }
}

/// The blue "SRC" mark before a citation.
private struct SourceBadge: View {
    var body: some View {
        Text("SRC")
            .typeStyle(TypeStyle(family: .mono, weight: 500, size: 11, textStyle: .caption2))
            .foregroundStyle(.token(.blue))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.token(.blueBg), in: .rect(cornerRadius: 4))
            .accessibilityLabel(Text("Source"))
    }
}

// MARK: Checklist and prompt

/// The five checks (handover section 5) and, at strong coaching, the thinking prompt.
private struct ChecklistCard: View {
    let note: Note
    let checks: [NoteCheck]
    let showPrompt: Bool
    @Binding var promptIndex: Int
    let actions: BoxActions

    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        let done = checks.filter(\.done).count
        Card(radius: 14) {
            VStack(alignment: .leading, spacing: 12) {
                Text(done == 5 ? "Filed. This note can stand on its own." : "Before you file it")
                    .typeStyle(.controlStrong)
                    .foregroundStyle(.token(.ink))
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(checks, id: \.label) { check in row(check) }
                }
                if showPrompt { prompt }
            }
            .padding(6)
        }
    }

    @ViewBuilder
    private func row(_ check: NoteCheck) -> some View {
        if check.userToggles {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Toggle(isOn: Binding(get: { check.done }, set: { on in
                    if check.kind == .ownWords { store.setOwnWords(note.id, on) } else { store.setOneIdea(note.id, on) }
                })) {
                    CheckLabel(check: check)
                }
                .toggleStyle(CheckboxToggleStyle())
                if check.kind == .oneIdea && !check.done {
                    Spacer(minLength: 0)
                    Button("Split it") { actions.split(note.id) }
                        .buttonStyle(.slipboxGhost)
                }
            }
        } else {
            HStack(alignment: .top, spacing: 10) {
                CheckBox(done: check.done, computed: true)
                CheckLabel(check: check)
            }
            .frame(minHeight: 28, alignment: .top)
            .accessibilityElement(children: .combine)
            .accessibilityValue(check.done ? Text("Done") : Text("Not done"))
        }
    }

    private var prompt: some View {
        let i = promptIndex % localizedThinkingPrompts.count
        let continueId = nextChild(note.id, store.box.notes)
        return VStack(alignment: .leading, spacing: 10) {
            Divider().overlay(.token(.ink).opacity(0.08))
            Text(localizedThinkingPrompts[i])
                .typeStyle(.prompt)
                .foregroundStyle(.token(.ink3))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button("Another question") { promptIndex += 1 }
                    .buttonStyle(.slipboxGhost)
                Button {
                    let text = String(localized: localizedThinkingPrompts[i])
                    app.createAndOpen(continueId, prompt: "\(text) (on \(note.id))", in: store)
                } label: {
                    Text("Answer as \(isolatedID(continueId))")
                }
                .buttonStyle(.slipboxPrimary)
            }
        }
    }
}

/// A check's label and, while unmet, its hint (accent for the computed checks).
private struct CheckLabel: View {
    let check: NoteCheck

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(check.localizedLabel)
                .typeStyle(.control)
                .foregroundStyle(.token(.ink))
            if !check.done {
                Text(check.localizedHint)
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(check.userToggles ? .muted : .accent))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The small square: ink fill with a tick when done; a muted border for the user's ticks, an
/// accent border for computed checks that are unmet.
private struct CheckBox: View {
    let done: Bool
    let computed: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(done ? .token(.ink) : .clear)
            .strokeBorder(.token(done ? .ink : computed ? .accent : .muted), lineWidth: 1.5)
            .frame(width: 18, height: 18)
            .overlay {
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.token(.paper))
                }
            }
            .padding(.top, 1)
            .accessibilityHidden(true)
    }
}

/// The user's two checks: a real toggle drawn as the checklist's square.
private struct CheckboxToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(alignment: .top, spacing: 10) {
                CheckBox(done: configuration.isOn, computed: false)
                configuration.label
            }
            .frame(minHeight: 44, alignment: .top)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? Text("Done") : Text("Not done"))
    }
}
