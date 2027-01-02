import SwiftUI
import SlipboxCore

/// Search across the box (handover sections 5 and 7, prototype `vOverlays` palette): a sheet with the
/// system search field, focused on appear. An empty query lists the five most recently opened notes;
/// otherwise results group under Notes, Sources, Literature and Index in the core's ranking.
/// Choosing a result opens its destination and closes the sheet.
struct SearchView: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @State private var query = ""
    @State private var fieldPresented = false

    var body: some View {
        let groups = searchGroups(query: query, in: store.box)
        NavigationStack {
            List {
                ForEach(groups) { group in
                    Section {
                        ForEach(group.rows) { row in
                            SearchRowButton(row: row) { run(row.target) }
                                .listRowBackground(Color.clear)
                        }
                    } header: {
                        Text(group.title)
                            .typeStyle(.sectionLabel)
                            .foregroundStyle(.token(.muted))
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                if groups.isEmpty, let empty = emptyMessage(query: query, in: store.box) {
                    Text(empty)
                        .typeStyle(.supporting)
                        .foregroundStyle(.token(.ink4))
                        .fixedSize(horizontal: false, vertical: true)
                        .listRowBackground(Color.clear)
                        .riseIn()
                }
            }
            // Grouped headers scroll with their rows, so results never show through a pinned header.
            .listStyle(.grouped)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .background { Backdrop() }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, isPresented: $fieldPresented,
                        placement: .navigationBarDrawer(displayMode: .always),
                        prompt: Text("Search notes, sources, index… or type an ID like 2a1"))
            .onSubmit(of: .search) {
                if let first = groups.first?.rows.first { run(first.target) }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { close() }
                        .barInk()
                        .keyboardShortcut(.cancelAction)
                }
            }
            .onAppear { fieldPresented = true }
            // The field's own dismiss button closes the whole sheet; search has no other state to show.
            .onChange(of: fieldPresented) { old, new in
                if old && !new { close() }
            }
        }
    }

    private func close() { app.searchPresented = false }

    /// Each group's destination (prototype: `go(id)`, `nav({ view: 'lit' | 'index' })`).
    private func run(_ target: SearchRow.Target) {
        switch target {
        case .note(let id):
            app.open(id, in: store)
        case .source(let id):
            app.librarySection = .lit
            app.litSource = id
            app.tab = .library
        case .lit(_, let source):
            app.librarySection = .lit
            if !source.isEmpty { app.litSource = source }
            app.tab = .library
        case .index:
            app.librarySection = .index
            app.tab = .library
        }
        close()
    }
}

/// One result: the ID (or a kind mark), the title, and a second line where there is one.
private struct SearchRowButton: View {
    let row: SearchRow
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Group {
                    switch row.mark {
                    case .id(let id): IDText(id, style: .listID, color: .accent)
                    case .symbol(let s):
                        Text(verbatim: s)
                            .typeStyle(.listID)
                            .foregroundStyle(.token(.accent))
                            .accessibilityHidden(true)
                    }
                }
                .frame(minWidth: 44, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    UserText(text: row.title, style: row.titleIsNote ? .slip : .control, color: .ink)
                        .lineLimit(2)
                    if let sub = row.subtitle {
                        UserText(text: sub, style: row.titleIsNote ? .reason : .supporting, color: .ink4)
                            .lineLimit(2)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(row.hint))
    }
}

// MARK: Result mapping

/// A row of search results, already turned into display values.
struct SearchRow: Identifiable, Equatable {
    enum Target: Equatable {
        case note(String)
        case source(String)
        /// A literature note and its source.
        case lit(String, source: String)
        case index(String)
    }
    enum Mark: Equatable { case id(String), symbol(String) }

    var target: Target
    var mark: Mark
    var title: String
    var subtitle: String?
    /// Note and literature text is set in the serif; source titles and index terms in the interface face.
    var titleIsNote: Bool

    var id: String {
        switch target {
        case .note(let id): "n:" + id
        case .source(let id): "s:" + id
        case .lit(let id, _): "l:" + id
        case .index(let term): "i:" + term
        }
    }

    var hint: LocalizedStringResource {
        switch target {
        case .note: "Opens the note."
        case .source: "Opens literature notes for this source."
        case .lit: "Opens literature notes."
        case .index: "Opens the index."
        }
    }
}

/// A titled group of rows: Recent, Notes, Sources, Literature, Index.
struct SearchGroup: Identifiable {
    enum Kind: String { case recent, notes, sources, lit, index }
    var kind: Kind
    var rows: [SearchRow]
    var id: Kind { kind }

    var title: LocalizedStringResource {
        switch kind {
        case .recent: "Recent"
        case .notes: "Notes"
        case .sources: "Sources"
        case .lit: "Literature"
        case .index: "Index"
        }
    }
}

/// Maps the core's `search` results onto groups of rows, as the prototype's palette does.
func searchGroups(query: String, in box: Box) -> [SearchGroup] {
    let r = search(query, in: box)
    let byId = box.liveById
    var groups: [SearchGroup] = []
    func noteRow(_ id: String, snippet: String?) -> SearchRow? {
        guard let n = byId[id] else { return nil }
        return SearchRow(target: .note(id), mark: .id(id), title: trunc(n.title, 70), subtitle: snippet, titleIsNote: true)
    }
    let recent = r.recent.compactMap { noteRow($0, snippet: nil) }
    if !recent.isEmpty { groups.append(.init(kind: .recent, rows: recent)) }
    let notes = r.notes.compactMap { noteRow($0.id, snippet: $0.snippet) }
    if !notes.isEmpty { groups.append(.init(kind: .notes, rows: notes)) }
    let sources = r.sources.compactMap { id -> SearchRow? in
        guard let s = box.sources.first(where: { $0.id == id }) else { return nil }
        let sub = s.author + (s.year.isEmpty ? "" : " · " + s.year)
        return SearchRow(target: .source(id), mark: .symbol("SRC"), title: trunc(s.title, 60), subtitle: sub, titleIsNote: false)
    }
    if !sources.isEmpty { groups.append(.init(kind: .sources, rows: sources)) }
    let lit = r.lit.compactMap { id -> SearchRow? in
        guard let l = box.lit.first(where: { $0.id == id }) else { return nil }
        return SearchRow(target: .lit(id, source: l.src), mark: .id(id), title: trunc(l.text, 70), subtitle: nil, titleIsNote: true)
    }
    if !lit.isEmpty { groups.append(.init(kind: .lit, rows: lit)) }
    let index = r.indexTerms.compactMap { term -> SearchRow? in
        guard let e = box.index.first(where: { $0.term == term }) else { return nil }
        let count = e.ids.filter { byId[$0] != nil }.count
        return SearchRow(target: .index(term), mark: .symbol("#"), title: term,
                         subtitle: String(localized: "\(count) notes"), titleIsNote: false)
    }
    if !index.isEmpty { groups.append(.init(kind: .index, rows: index)) }
    return groups
}

/// The copy when a query finds nothing: an ID-shaped query explains how IDs are given.
func emptyMessage(query: String, in box: Box) -> LocalizedStringResource? {
    let trimmed = jsTrim(query)
    guard !trimmed.isEmpty else { return nil }
    let q = fold(trimmed)
    if isValidId(q) && box.liveById[q] == nil {
        return "No note \(isolatedID(q)) yet. IDs are given when you file a note behind its neighbour."
    }
    return "Nothing matches \"\(trimmed)\"."
}

#Preview("Search mapping") {
    // M2/M9: "2a" gives 2a, 2a1, 2a2; "divers" gives 1, 1a, 1a1, 1a2, 1b, 2a1 by title, then 2a2, 3 by body.
    let box = Box.sample(now: 1_764_201_600_000)
    List {
        ForEach(["", "2a", "divers", "page", "9z"], id: \.self) { q in
            Section(q.isEmpty ? "(empty)" : q) {
                ForEach(searchGroups(query: q, in: box)) { g in
                    Text(verbatim: "\(g.kind.rawValue): " + g.rows.map { row in
                        switch row.target {
                        case .note(let id), .source(let id), .lit(let id, _), .index(let id): id
                        }
                    }.joined(separator: ", "))
                }
                if searchGroups(query: q, in: box).isEmpty, let e = emptyMessage(query: q, in: box) { Text(e) }
            }
        }
    }
}
