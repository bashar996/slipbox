import SwiftUI
import SlipboxCore

/// Page A of the Box tab: a segmented control choosing Sequence or Connections, bound to
/// `app.boxSide` (handover section 6, Box row). Pushed in compact width, beside the note in regular.
struct BoxSidePage: View {
    let note: Note
    let actions: BoxActions

    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @AppStorage(NotRelated.key) private var notRelated = ""

    private var suggestions: [LinkSuggestion] {
        suggestLinks(for: note.id, in: store.liveNotes, notRelated: NotRelated.pairs(notRelated))
    }

    var body: some View {
        @Bindable var app = app
        let backs = store.liveNotes.filter { $0.links.contains { $0.to == note.id } }
        if let state = app.inlineLink, state.noteId == note.id {
            // Typing "[[" on page B turns this page into the list of notes to link (item 5).
            ScrollView { InlineLinkSuggestionList(state: state) }
                .transition(.opacity)
        } else {
        VStack(spacing: 12) {
            // Four segments fit open flat at full length; narrower, a pop-up menu names the page instead.
            ViewThatFits(in: .horizontal) {
                sidePicker.pickerStyle(.segmented).fixedSize()
                HStack {
                    sidePicker.pickerStyle(.menu).labelsHidden().fixedSize()
                        .tint(.token(.ink))
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)

            switch app.boxSide {
            case .sequence: SequenceList(note: note, actions: actions)
            case .connections: ConnectionsList(note: note, backs: backs, actions: actions)
            case .map: MapSide(note: note, actions: actions)
            case .suggested: MightConnectList(note: note, suggestions: suggestions, backs: backs, actions: actions)
            }
        }
        }
    }

    private var sidePicker: some View {
        @Bindable var app = app
        let backs = store.liveNotes.filter { $0.links.contains { $0.to == note.id } }
        return Picker("This page shows", selection: $app.boxSide) {
            Text("Sequence").tag(BoxSide.sequence)
            Text("Connections · \(note.links.count + backs.count)").tag(BoxSide.connections)
            Text("Map").tag(BoxSide.map)
            // Suggested links (item 12): notes that share words with this one.
            Text("Might connect · \(suggestions.count)").tag(BoxSide.suggested)
        }
    }
}

// MARK: Sequence

/// The full tree of live notes, indented by depth, with the current note marked. Scrolls to the
/// current note when shown.
private struct SequenceList: View {
    let note: Note
    let actions: BoxActions

    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        let notes = store.liveNotes
        let continueId = nextChild(note.id, store.box.notes)
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel("Sequence")
                Spacer()
                Button(action: random) {
                    Label("Random", systemImage: "shuffle")
                        .labelStyle(TrailingIconLabelStyle())
                }
                .buttonStyle(.plain)
                .typeStyle(.control)
                .foregroundStyle(.token(.ink3))
                .frame(minHeight: 44)
            }
            .padding(.horizontal, 20)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 1) {
                        ForEach(notes) { n in
                            TreeRow(note: n, current: n.id == note.id, linkTo: n.id == note.id ? nil : note.id) { actions.open(n.id) }
                                .id(n.id)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                }
                .onAppear { proxy.scrollTo(note.id, anchor: .center) }
                .onChange(of: note.id) { withAnimation { proxy.scrollTo(note.id, anchor: .center) } }
            }

            Button {
                app.createAndOpen(continueId, in: store)
            } label: {
                // The page's main action, solid as drawn. The short form is for a narrow page A or a long ID.
                ViewThatFits(in: .horizontal) {
                    Label("Continue the thought as \(isolatedID(continueId))", systemImage: "plus").fixedSize()
                    Label("Continue as \(isolatedID(continueId))", systemImage: "plus")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.slipboxPrimary)
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
    }

    private func random() {
        let others = store.liveNotes.filter { $0.id != note.id }
        guard let pick = others.randomElement() else {
            store.showToast("You need a few more notes for that.")
            return
        }
        actions.open(pick.id)
    }
}

/// A row of the tree: the ID, then the title, indented by depth.
private struct TreeRow: View {
    let note: Note
    let current: Bool
    /// The note on page B, which this row can be linked with by dragging it across the fold or from its menu.
    let linkTo: String?
    let action: () -> Void
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                IDText(note.id, style: .listID, color: current ? .accent : .muted)
                    .frame(minWidth: 30, alignment: .leading)
                Text(verbatim: jsTrim(note.title).isEmpty ? String(localized: "Untitled") : jsTrim(note.title))
                    .typeStyle(current ? .controlStrong : .control)
                    .foregroundStyle(.token(.ink))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, CGFloat(8 + (segs(note.id).count - 1) * 11))
            .padding(.trailing, 8)
            .frame(minHeight: 44)
            .background {
                if current {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.token(.selRow))
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(current ? .isSelected : [])
        .modifier(LinkableRow(note: note, linkTo: linkTo))
    }
}

/// Lifts a row to drag it onto page B, with "Link with 2a1…" on its menu and as a VoiceOver action.
private struct LinkableRow: ViewModifier {
    let note: Note
    let linkTo: String?
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    func body(content: Content) -> some View {
        if let linkTo {
            content
                .draggable(NoteRef(id: note.id)) {
                    HStack(spacing: 8) {
                        IDText(note.id, style: .badge, color: .ink3)
                        Text(verbatim: trunc(note.title, 40)).typeStyle(.controlStrong).foregroundStyle(.token(.ink))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(.token(.slip), in: .rect(cornerRadius: 8, style: .continuous))
                }
                .contextMenu {
                    Button("Link with \(isolatedID(linkTo))…", systemImage: "link") {
                        app.proposeLink(from: linkTo, to: note.id, in: store)
                    }
                }
                .accessibilityAction(named: Text("Link with \(isolatedID(linkTo))")) {
                    app.proposeLink(from: linkTo, to: note.id, in: store)
                }
        } else {
            content
        }
    }
}

/// Text first, icon after: "Random" followed by its symbol.
private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.title
            configuration.icon.imageScale(.small)
        }
    }
}

// MARK: Connections

/// In the sequence, links out with their reasons, backlinks, index entries and projects.
private struct ConnectionsList: View {
    let note: Note
    let backs: [Note]
    let actions: BoxActions

    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                inSequence
                linksOut
                backlinks
                indexEntries
                usedIn
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    // In the sequence: parent ↑, children ↳, next sibling ↓.
    private var inSequence: some View {
        let live = store.liveNotes
        let byId = store.liveById
        let parent = byId[parentOf(note.id)]
        let kids = live.filter { parentOf($0.id) == note.id }
        let sibs = live.filter { parentOf($0.id) == parentOf(note.id) }
        let next = sibs.firstIndex { $0.id == note.id }.flatMap { sibs.indices.contains($0 + 1) ? sibs[$0 + 1] : nil }
        var rows: [(symbol: String, note: Note)] = []
        if let parent { rows.append(("arrow.up", parent)) }
        rows += kids.map { ("arrow.turn.down.right", $0) }
        if let next { rows.append(("arrow.down", next)) }

        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel("In the sequence")
                Spacer()
                Button("See in graph") { app.showGraph(from: .box) }
                    .buttonStyle(.plain)
                    .typeStyle(.control)
                    .foregroundStyle(.token(.ink3))
                    .frame(minHeight: 44)
            }
            ForEach(rows, id: \.note.id) { row in
                Button { actions.open(row.note.id) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        HStack(spacing: 4) {
                            Image(systemName: row.symbol)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.token(.muted))
                                .frame(width: 16)
                                .accessibilityHidden(true)
                            IDText(row.note.id)
                        }
                        .frame(width: 56, alignment: .leading)
                        Text(verbatim: trunc(row.note.title, 52))
                            .typeStyle(.control)
                            .foregroundStyle(.token(.ink))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var linksOut: some View {
        let byId = store.liveById
        let options = store.liveNotes.filter { n in n.id != note.id && !note.links.contains { $0.to == n.id } }
        return VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Links out · \(note.links.count)")
            ForEach(note.links, id: \.to) { link in
                LinkCard(from: note.id, link: link, target: byId[link.to], state: store.box.linkTargetState(link.to), actions: actions)
            }
            Menu {
                ForEach(options) { n in
                    Button { store.addLink(from: note.id, to: n.id) } label: {
                        Text(verbatim: "\(n.id) · \(trunc(n.title, 40))")
                    }
                }
            } label: {
                AddMenuLabel("+ Link to another note…")
            }
            .disabled(options.isEmpty)
        }
    }

    private var backlinks: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionLabel("Backlinks · \(backs.count)")
            if backs.isEmpty {
                Text("Nothing points here yet.")
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.muted))
            }
            ForEach(backs) { b in
                let reason = b.links.first { $0.to == note.id }?.reason ?? ""
                Button { actions.open(b.id) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            IDText(b.id)
                            Text(verbatim: trunc(b.title, 46))
                                .typeStyle(.control)
                                .foregroundStyle(.token(.ink))
                        }
                        if !reason.isEmpty {
                            UserText(text: reason, style: .reason, color: .ink4)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var indexEntries: some View {
        let index = store.box.index
        let mine = index.filter { $0.ids.contains(note.id) }
        let others = index.filter { !$0.ids.contains(note.id) }
        return VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Index entries")
            FlowLayout(spacing: 6) {
                ForEach(mine, id: \.term) { e in
                    Button { openLibrary(.index) } label: {
                        Chip { Text(verbatim: e.term).typeStyle(.control).foregroundStyle(.token(.ink)) }
                    }
                    .buttonStyle(.plain)
                    .frame(minHeight: 44)
                }
                if index.isEmpty {
                    Button("Create your first index entry →") { openLibrary(.index) }
                        .buttonStyle(.plain)
                        .typeStyle(.control)
                        .foregroundStyle(.token(.accent))
                        .frame(minHeight: 44)
                }
                if !others.isEmpty {
                    Menu {
                        ForEach(others, id: \.term) { e in
                            Button { store.pin(note.id, to: e.term) } label: { Text(verbatim: e.term) }
                        }
                    } label: {
                        Text("+ Add")
                            .typeStyle(.control)
                            .foregroundStyle(.token(.ink4))
                            .padding(.horizontal, 10)
                            .frame(minHeight: 32)
                            .background {
                                Capsule().strokeBorder(.token(.ink).opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            }
                            .frame(minHeight: 44)
                    }
                    .accessibilityLabel(Text("+ Add"))
                }
            }
        }
    }

    private var usedIn: some View {
        let projects = store.box.projects
        let mine = projects.filter { $0.items.contains(.note(id: note.id)) }
        let others = projects.filter { !$0.items.contains(.note(id: note.id)) }
        return VStack(alignment: .leading, spacing: 6) {
            SectionLabel("Used in")
            ForEach(mine) { p in
                Button {
                    app.openProject = p.id
                    openLibrary(.projects)
                } label: {
                    Text("\(Text(localizedKind(p.kind))): \(Text(verbatim: p.title).italic())")
                        .typeStyle(.control)
                        .foregroundStyle(.token(.ink))
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
            Menu {
                ForEach(others) { p in
                    Button { store.addNote(note.id, toProject: p.id) } label: {
                        Text("\(Text(localizedKind(p.kind))): \(Text(verbatim: trunc(p.title, 34)))")
                    }
                }
            } label: {
                AddMenuLabel("+ Add to a project…")
            }
            .disabled(others.isEmpty)
        }
    }

    private func openLibrary(_ section: LibrarySection) {
        app.librarySection = section
        app.tab = .library
    }
}

/// One link out: the target's ID and title, remove, and the reason field. A deleted or missing
/// target is struck through with "The note this pointed to was deleted."
private struct LinkCard: View {
    let from: String
    let link: SlipboxCore.Link
    let target: Note?
    let state: Box.LinkTarget
    let actions: BoxActions

    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        let gone = target == nil
        let weak = !gone && jsTrim(link.reason).isEmpty
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Button { actions.open(link.to) } label: {
                    IDText(link.to, style: .badge, color: gone ? .muted : .ink3)
                        .frame(minHeight: 32)
                }
                .buttonStyle(.plain)
                .disabled(gone)
                Group {
                    if let target {
                        Text(verbatim: trunc(target.title, 48))
                    } else {
                        Text(state == .deleted ? "Deleted note" : "Missing note").strikethrough()
                    }
                }
                .typeStyle(.controlStrong)
                .foregroundStyle(.token(gone ? .muted : .ink))
                .frame(maxWidth: .infinity, alignment: .leading)
                Button("Remove link", systemImage: "xmark") { store.removeLink(from: from, to: link.to) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .imageScale(.small)
                    .foregroundStyle(.token(.ink4))
                    .frame(minWidth: 44, minHeight: 44)
            }
            if gone {
                Text("The note this pointed to was deleted.")
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.muted))
            } else {
                TextField("Why is this link interesting?", text: Binding(
                    get: { store.note(from)?.links.first { $0.to == link.to }?.reason ?? "" },
                    set: { store.setReason(from: from, to: link.to, reason: $0) }), prompt: Placeholder("Why is this link interesting?"), axis: .vertical)
                    .typeStyle(.reason)
                    .foregroundStyle(.token(.ink))
                    .frame(minHeight: 32)
                HStack(spacing: 12) {
                    LinkTypeMenu(type: link.type) { store.setLinkType(from: from, to: link.to, type: $0) }
                    if link.type == .contradicts {
                        Button("Face-off", systemImage: "arrow.left.arrow.right") { app.faceOff(from, link.to) }
                            .buttonStyle(.plain)
                            .typeStyle(.control)
                            .foregroundStyle(.token(.accent))
                            .frame(minHeight: 44)
                            .accessibilityHint(Text("Shows both notes side by side."))
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.token(.surface))
                .strokeBorder(weak ? AnyShapeStyle(.token(.accent).opacity(0.45))
                              : gone ? AnyShapeStyle(.token(.ink).opacity(0.12)) : AnyShapeStyle(.cardEdge),
                              lineWidth: 1)
        }
    }
}

/// The dashed "+ Link to another note…" style of an add picker.
private struct AddMenuLabel: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        HStack {
            Text(text)
            Spacer()
            Image(systemName: "chevron.down").imageScale(.small)
        }
        .typeStyle(.control)
        .foregroundStyle(.token(.ink4))
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 44)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.token(.surface).opacity(0.3))
                .strokeBorder(.token(.ink).opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
    }
}

// MARK: Might connect (item 12)

/// "Not related" answers, kept on this device (UserDefaults): pairs, one per line.
enum NotRelated {
    static let key = "notRelatedPairs"
    static func pairs(_ stored: String) -> Set<String> { Set(stored.split(separator: "\n").map(String.init)) }
}

/// Notes that share words with this one, each with what both mention, "Link…" and "Not related".
/// Only offered: a link is made only when you write why, on page B as for any other link.
private struct MightConnectList: View {
    let note: Note
    let suggestions: [LinkSuggestion]
    let backs: [Note]
    let actions: BoxActions

    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture
    @AppStorage(NotRelated.key) private var notRelated = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Only you link. These notes share words with \(isolatedID(note.id)); nothing is linked until you say why.")
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.ink4))
                if suggestions.isEmpty {
                    EmptyStateText("Nothing else shares enough words with this note yet.")
                        .padding(.vertical, 12)
                }
                ForEach(suggestions) { s in
                    if let target = store.note(s.id) {
                        SuggestionCard(suggestion: s, target: target, from: note.id,
                                       link: { link(to: s.id) }, dismiss: { dismiss(s.id) }, open: { actions.open(s.id) })
                            .modifier(LinkableRow(note: target, linkTo: posture.isRegular ? note.id : nil))
                    }
                }
                linked
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    /// "Linked · 5": what this note is already linked with, either way.
    @ViewBuilder private var linked: some View {
        let ids = sortedIds(Set(note.links.map(\.to)).union(backs.map(\.id)).filter { store.note($0) != nil })
        if !ids.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel("Linked · \(ids.count)")
                FlowLayout(spacing: 6) {
                    ForEach(ids, id: \.self) { id in
                        Button { actions.open(id) } label: {
                            Chip { IDText(id) }
                        }
                        .buttonStyle(.plain)
                        .frame(minHeight: 44)
                        .accessibilityLabel(Text(verbatim: "\(id), \(store.note(id)?.title ?? "")"))
                    }
                }
            }
            .padding(.top, 10)
        }
    }

    private func link(to id: String) {
        app.proposeLink(from: note.id, to: id, in: store)
    }

    private func dismiss(_ id: String) {
        let key = notRelatedKey(note.id, id)
        notRelated = (NotRelated.pairs(notRelated).union([key])).sorted().joined(separator: "\n")
        store.showToast("Won't suggest \(isolatedID(id)) for \(isolatedID(note.id)) again.", action: "Undo") {
            notRelated = NotRelated.pairs(notRelated).subtracting([key]).sorted().joined(separator: "\n")
        }
    }
}

private struct SuggestionCard: View {
    let suggestion: LinkSuggestion
    let target: Note
    let from: String
    let link: () -> Void
    let dismiss: () -> Void
    let open: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: open) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    IDText(target.id, style: .badge, color: .ink3)
                    Group {
                        if jsTrim(target.title).isEmpty { Text("Untitled") } else { Text(verbatim: target.title) }
                    }
                    .typeStyle(.controlStrong)
                    .foregroundStyle(.token(.ink))
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    StrengthMarks(strength: suggestion.strength)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens the note."))
            mentions
            HStack(spacing: 8) {
                Button("Link…", action: link)
                    .buttonStyle(.slipboxPrimary)
                    .accessibilityLabel(Text("Link \(isolatedID(from)) to \(isolatedID(target.id))…"))
                Button("Not related", action: dismiss)
                    .buttonStyle(.slipboxGhost)
            }
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.token(.surface).opacity(0.58))
                .strokeBorder(.token(.ink).opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        }
        .accessibilityElement(children: .contain)
    }

    /// "Both mention framing, shared frame".
    private var mentions: some View {
        let words = suggestion.shared.map { Text(verbatim: $0).italic().foregroundStyle(Color.token(.ink2)) }
        let list = words.dropFirst().reduce(words.first ?? Text(verbatim: "")) { $0 + Text(verbatim: ", ") + $1 }
        return Text("Both mention \(list)")
            .typeStyle(.supporting)
            .foregroundStyle(.token(.ink4))
    }
}

/// Three short bars, as many filled as the match is strong.
private struct StrengthMarks: View {
    let strength: Int
    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(1...3, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1)
                    .fill(i <= strength ? Color.token(.ink3) : Color.token(.ink).opacity(0.18))
                    .frame(width: 4, height: CGFloat(5 + i * 3))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Match strength \(strength) of 3"))
    }
}

// MARK: Map (item 7)

/// The note's neighbourhood as a small graph, coloured by link type. The note stays on page B;
/// tapping a dot reads that note there. Every dot is also a button with its ID, title and links.
private struct MapSide: View {
    let note: Note
    let actions: BoxActions

    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        @Bindable var app = app
        let model = GraphModel(notes: store.liveNotes, byId: store.liveById, mode: .local,
                               center: note.id, depth: app.graphDepth, picked: nil)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                Text("Around \(isolatedID(note.id))")
                    .typeStyle(.sectionLabel)
                    .foregroundStyle(.token(.muted))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Picker("Map depth", selection: $app.graphDepth) {
                    Text("1 step").tag(1)
                    Text("2 steps").tag(2)
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            GeometryReader { proxy in
                GraphCanvas(model: model, glideFrom: [:], phase: 1, generation: 1, fades: false,
                            region: CGRect(origin: .zero, size: proxy.size).insetBy(dx: 28, dy: 28),
                            zoom: 1, pan: .zero, showTitles: false,
                            select: actions.open, open: actions.open, recenter: actions.open)
                    .overlay {
                        if model.graph.count == 1 {
                            EmptyStateText("No connections yet. Link it to something, or continue the thought.")
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                        }
                    }
            }
            .frame(minHeight: 220)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.token(.paper).opacity(0.5))
                    .strokeBorder(.cardEdge, lineWidth: 1)
            }
            legend(model)
            Text("Tap a dot to read it here.")
                .typeStyle(.supporting)
                .foregroundStyle(.token(.ink4))
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }

    private func legend(_ model: GraphModel) -> some View {
        let present = Set(model.graph.edges.compactMap(\.type))
        let hasSequence = model.graph.edges.contains { $0.kind == .sequence }
        let hasPlain = model.graph.edges.contains { $0.kind == .link && $0.type == nil }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { legendItems(present, hasSequence, hasPlain) }
            VStack(alignment: .leading, spacing: 2) { legendItems(present, hasSequence, hasPlain) }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func legendItems(_ present: Set<LinkType>, _ sequence: Bool, _ plain: Bool) -> some View {
        ForEach(LinkType.allCases.filter(present.contains), id: \.self) { t in
            LegendRow(kind: .typed(t)) { Text(t.label) }
        }
        if plain { LegendRow(kind: .reason) { Text("Link") } }
        if sequence { LegendRow(kind: .sequence) { Text("Sequence") } }
    }
}
