import SwiftUI
import SlipboxCore

/// A row of a project's outline with a stable identity, for the draft list and the outline page.
struct DraftRow: Identifiable {
    let row: OutlineRow

    var id: String {
        switch row {
        case .note(_, let id): "n-\(id)"
        case .bridge(let item, _): "b-\(item)"
        case .gap(let a, let b, _): "g-\(a)-\(b)"
        case .gone(let item, let id): "x-\(item)-\(id)"
        }
    }

    /// The row's position in `project.items`; gaps are not items.
    var item: Int? {
        switch row {
        case .note(let i, _), .bridge(let i, _), .gone(let i, _): i
        case .gap: nil
        }
    }

    static func rows(_ outline: Outline) -> [DraftRow] { outline.rows.map(DraftRow.init) }
}

/// The draft (handover section 7, Projects; prototype `vMisc`): editable title, kind, the meta line,
/// then the items in order. Notes read-only with move up, move down and remove; bridges editable in
/// the user's voice inside a gold border; gaps with "Write a bridge"; deleted notes as removable
/// placeholders. Drag to reorder as well as the buttons. At the end, pull in a note or add a bridge.
struct ProjectDraftView: View {
    let projectId: String
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture

    var body: some View {
        if let p = store.project(projectId) {
            let byId = store.liveById
            let outline = outline(p, liveById: byId)
            let rows = DraftRow.rows(outline)
            ScrollViewReader { proxy in
            List {
                header(p, outline: outline)
                    .draftRowStyle()

                ForEach(rows) { r in
                    rowView(r, project: p, byId: byId)
                        .draftRowStyle()
                        .moveDisabled(r.item == nil)
                }
                .onMove { source, destination in move(rows: rows, source: source, destination: destination) }

                if p.items.isEmpty {
                    EmptyStateText("No notes yet. Pull some in below, or from any note's side panel.")
                        .draftRowStyle()
                }

                ProjectAddBar(project: p)
                    .padding(.top, 6)
                    .draftRowStyle()
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .contentMargins(.horizontal, posture.isRegular ? 16 : 4, for: .scrollContent)
            // A bridge asked for from the outline board or the shelf (item 8) may not be built yet: bring it in.
            .onChange(of: app.draftFocusRequest) { _, request in
                guard let request else { return }
                withAnimation { proxy.scrollTo("b-\(request)", anchor: .center) }
            }
            }
        }
    }

    private func header(_ p: Project, outline: Outline) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Picker("Kind", selection: Binding { p.kind } set: { store.setProjectKind(p.id, $0) }) {
                    ForEach(Project.kinds, id: \.self) { k in Text(localizedKind(k)).tag(k) }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(.token(.ink))
                .frame(minHeight: 44)
                .fixedSize()
                Text(outline.localizedMeta)
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.ink4))
            }
            TextField("Working title", text: Binding { p.title } set: { store.setProjectTitle(p.id, $0) }, prompt: Placeholder("Working title"), axis: .vertical)
                .typeStyle(posture.isRegular ? .noteTitleOpen : .noteTitle)
                .foregroundStyle(.token(.ink))
                .accessibilityLabel(Text("Working title"))
        }
        .padding(.top, 8)
    }

    @ViewBuilder
    private func rowView(_ r: DraftRow, project p: Project, byId: [String: Note]) -> some View {
        switch r.row {
        case .note(let item, let id):
            if let n = byId[id] {
                DraftNoteRow(note: n, projectId: p.id, item: item, count: p.items.count)
            }
        case .bridge(let item, let text):
            DraftBridgeRow(projectId: p.id, item: item, text: text)
        case .gap(let a, let b, let at):
            GapRow(after: a, before: b) { store.insertBridge(in: p.id, at: at) }
                .padding(.top, 8)
                .overlay(alignment: .top) { DashedRule(color: .accent) }
        case .gone(let item, let id):
            HStack(spacing: 10) {
                Text("\(isolatedID(id)) was deleted from the slip-box.")
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.ink4))
                Spacer()
                Button("Remove") { store.removeProjectItem(in: p.id, at: item) }
                    .buttonStyle(LibraryLinkStyle(style: .controlStrong, color: .accent))
            }
            .padding(.horizontal, 12)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(.token(.rule2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
        }
    }

    /// Maps a drag in list rows (which include gap rows) onto item positions.
    private func move(rows: [DraftRow], source: IndexSet, destination: Int) {
        let from = IndexSet(source.compactMap { rows[$0].item })
        let to = rows.prefix(destination).filter { $0.item != nil }.count
        guard !from.isEmpty else { return }
        store.moveProjectItems(in: projectId, fromOffsets: from, toOffset: to)
    }
}

/// A note in the draft: its ID (opens the note), title and body, read-only, with move and remove.
private struct DraftNoteRow: View {
    let note: Note
    let projectId: String
    let item: Int
    let count: Int
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                Button { app.open(note.id, in: store) } label: {
                    IDText(note.id, style: .openNoteID, color: .ink3)
                        .frame(minHeight: 32, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Open note"))
                UserText(text: trunc(note.title, 500), style: .draftNoteTitle)
                ForEach(Array(paragraphs(plain(note.body)).enumerated()), id: \.offset) { _, para in
                    UserText(text: para, style: posture == .open ? .readingBodyOpen : .readingBody, color: .ink1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 0) {
                iconButton("Move up", symbol: "chevron.up", disabled: item == 0) { store.moveProjectItem(in: projectId, at: item, by: -1) }
                iconButton("Move down", symbol: "chevron.down", disabled: item >= count - 1) { store.moveProjectItem(in: projectId, at: item, by: 1) }
                iconButton("Remove from draft", symbol: "xmark") { store.removeProjectItem(in: projectId, at: item) }
            }
        }
        .padding(.vertical, 6)
        .accessibilityActions {
            Button("Move up") { store.moveProjectItem(in: projectId, at: item, by: -1) }
            Button("Move down") { store.moveProjectItem(in: projectId, at: item, by: 1) }
        }
    }

    private func iconButton(_ label: LocalizedStringKey, symbol: String, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.token(.muted))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1)
        .accessibilityLabel(Text(label))
    }
}

/// A bridge: draft text in the user's voice, not a note. Gold dashed border on highlighter yellow.
private struct DraftBridgeRow: View {
    let projectId: String
    let item: Int
    let text: String
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @FocusState private var focused: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Bridge · draft text, not a note")
                    .typeStyle(.sectionLabel)
                    .foregroundStyle(.token(.ink3))
                TextField("Write the sentence that gets the reader from one note to the next.",
                          text: Binding { text } set: { store.setBridgeText(in: projectId, at: item, $0) }, prompt: Placeholder("Write the sentence that gets the reader from one note to the next."), axis: .vertical)
                    .typeStyle(.readingBody)
                    .foregroundStyle(.token(.ink1))
                    .environment(\.layoutDirection, text.isRightToLeft ? .rightToLeft : .leftToRight)
                    .focused($focused)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { store.removeProjectItem(in: projectId, at: item) } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.token(.muted))
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Remove bridge"))
        }
        .padding(.leading, 14)
        .padding(.vertical, 8)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.token(.hl).opacity(0.28))
                .strokeBorder(.token(.gold).opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [5, 3]))
        }
        .padding(.vertical, 4)
        // Tabletop (item 8): the lower half follows the bridge being written, and can ask for one.
        .onChange(of: focused) { _, now in
            if now { app.draftFocus = item } else if app.draftFocus == item { app.draftFocus = nil }
        }
        .onChange(of: app.draftFocusRequest, initial: true) { _, request in
            guard request == item else { return }
            app.draftFocusRequest = nil
            focused = true
        }
    }
}

/// "Nothing connects 1a2 and 2a yet." with "Write a bridge".
struct GapRow: View {
    let after: String
    let before: String
    let addBridge: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { message; Spacer(minLength: 0); button }
            VStack(alignment: .leading, spacing: 0) { message; button }
        }
    }

    private var message: some View {
        Text("Nothing connects \(isolatedID(after)) and \(isolatedID(before)) yet.")
            .typeStyle(.supporting)
            .foregroundStyle(.token(.accent))
            .fixedSize(horizontal: false, vertical: true)
    }

    private var button: some View {
        Button("Write a bridge", action: addBridge)
            .buttonStyle(LibraryLinkStyle(style: .controlStrong, color: .accent))
    }
}

/// A dashed hairline, for gap rows.
struct DashedRule: View {
    var color: ColorToken
    var body: some View {
        Line()
            .stroke(.token(color).opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { p in p.move(to: CGPoint(x: rect.minX, y: rect.midY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
        }
    }
}

/// "+ Pull in a note…" and "+ Bridge", at the end of the draft and the outline.
struct ProjectAddBar: View {
    let project: Project
    @Environment(BoxStore.self) private var store

    var body: some View {
        let inDraft = Set(project.items.compactMap(\.noteId))
        let options = store.liveNotes.filter { !inDraft.contains($0.id) }
        HStack(spacing: 8) {
            Menu {
                ForEach(options) { n in
                    Button { store.addNote(n.id, toProject: project.id) } label: {
                        Text(verbatim: "\(n.id) · \(trunc(n.title, 44))")
                    }
                }
            } label: {
                HStack {
                    Text("+ Pull in a note…").typeStyle(.control).foregroundStyle(.token(.ink3))
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").foregroundStyle(.token(.muted)).accessibilityHidden(true)
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(.token(.rule2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
                .contentShape(.rect)
            }
            .disabled(options.isEmpty)
            Button("+ Bridge") { store.appendBridge(in: project.id) }
                .buttonStyle(.slipboxGhost)
        }
    }
}

private extension View {
    /// A draft row sits on the page: no row background, no separator.
    func draftRowStyle() -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 8))
    }
}

#Preview("Draft, compact") {
    let store = BoxStore(persistence: MemoryBoxPersistence())
    store.replace(with: Box.sample(now: store.now))
    return NavigationStack { ProjectDraftView(projectId: "p1").background { Backdrop() } }
        .environment(store)
        .environment(AppState())
}
