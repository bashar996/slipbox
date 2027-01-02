import SwiftUI
import SlipboxCore

/// What the Box tab's pages ask of the tab: open a note, show Connections, open Split.
/// The tab owns these so compact width can pop back to the note after a pick.
@MainActor
struct BoxActions {
    var open: (String) -> Void
    var showConnections: () -> Void
    var split: (String) -> Void
}

/// The Box tab (handover sections 6 and 7, "Box: the note"). Page A is Sequence or Connections,
/// page B is the note. Compact width shows the note first and pushes page A from the toolbar.
/// Regular width shows both pages, or the note alone in focus mode (open flat only).
struct BoxTab: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture
    @State private var path: [BoxRoute] = []
    @State private var deleting: String?
    @State private var splitting: SplitTarget?
    @State private var linkingFrom: SplitTarget?

    enum BoxRoute: Hashable { case pageA }

    /// The note shown: the current one if live, else the first live note.
    private var current: Note? { store.note(app.currentNote) ?? store.liveNotes.first }

    private var focusing: Bool { app.focus && posture == .open }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if app.graphOrigin == .box {
                    GraphScreen(origin: .box)
                } else if let note = current {
                    noteLayout(note)
                } else {
                    emptyLayout
                }
            }
            .screenBackdrop()
            .navigationDestination(for: BoxRoute.self) { _ in
                if let note = current {
                    BoxSidePage(note: note, actions: actions)
                        .page(.a)
                        .screenBackdrop()
                        .namedBack()
                        .toolbar { SearchToolbarItem() }
                }
            }
        }
        .barInk()
        .alert(LocalizedStringKey("Delete \(isolatedID(deleting ?? ""))?"), item: $deleting) { id in
            Button("Delete note", role: .destructive) { delete(id) }
            Button("Cancel", role: .cancel) {}
        } message: { id in
            let impact = store.box.deleteImpact(id)
            Text(deleteMessage(id: id, follow: impact.follow, linking: impact.linking))
        }
        .sheet(item: $splitting) { target in
            SplitSheet(noteId: target.id).keyboardDismissControls()
        }
        .sheet(item: $linkingFrom) { target in
            LinkPickerSheet(from: target.id)
        }
        .onChange(of: app.linkPickerRequest, initial: true) { _, id in
            guard let id else { return }
            app.linkPickerRequest = nil
            linkingFrom = SplitTarget(id: id)
        }
        .onAppear(perform: syncCurrent)
        .onChange(of: current?.id) { syncCurrent() }
        // Any change of note (Continue, Answer, a pick on page A) returns compact width to the note.
        .onChange(of: app.currentNote) {
            path = []
            if app.linkDraft?.from != app.currentNote { app.linkDraft = nil }
        }
        // A link started on the pushed page A (Might connect's "Link…") is finished on the note.
        .onChange(of: app.linkDraft?.id) { _, id in if id != nil && !posture.isRegular { path = [] } }
        .onChange(of: app.graphOrigin) { if app.graphOrigin == .box { path = [] } }
        .onChange(of: app.tab) { old, new in
            // Leaving the Box tab counts as navigating away from an empty new note.
            if old == .box, new != .box, let id = app.currentNote, store.note(id) != nil {
                app.leaveCurrentNote(in: store, unless: nil)
                if store.note(id) == nil { app.editing = false }
            }
        }
    }

    // MARK: Layouts

    @ViewBuilder
    private func noteLayout(_ note: Note) -> some View {
        if !posture.isRegular {
            NotePage(note: note, actions: actions)
                .page(.b)
                .toolbar { compactToolbar(note) }
        } else if focusing {
            NotePage(note: note, actions: actions)
                .page(.b)
                .toolbar { regularToolbar(note) }
        } else {
            TwoPage {
                BoxSidePage(note: note, actions: actions)
            } pageB: {
                NotePage(note: note, actions: actions)
            }
            .toolbar { regularToolbar(note) }
        }
    }

    @ViewBuilder
    private var emptyLayout: some View {
        if posture.isRegular {
            TwoPage {
                EmptySequence()
            } pageB: {
                BoxWelcome()
            }
            .toolbar { SearchToolbarItem() }
        } else {
            BoxWelcome()
                .page(.b)
                .toolbar { SearchToolbarItem() }
        }
    }

    // MARK: Toolbars (handover section 6, Note row)

    @ToolbarContentBuilder
    private func compactToolbar(_ note: Note) -> some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button("Show the sequence", systemImage: "list.bullet.indent") {
                app.boxSide = .sequence
                path = [.pageA]
            }
            .barInk()
        }
        editItem(note)
        ToolbarItem(placement: .primaryAction) {
            Button {
                app.boxSide = .connections
                path = [.pageA]
            } label: {
                Label("Connections · \(connectionCount(note))", systemImage: "link")
            }
            .barInk()
            .accessibilityLabel(Text("Connections"))
            .accessibilityValue(Text("\(connectionCount(note))"))
        }
        moreItem(note)
        SearchToolbarItem()
    }

    @ToolbarContentBuilder
    private func regularToolbar(_ note: Note) -> some ToolbarContent {
        editItem(note)
        if posture == .open {
            ToolbarItem(placement: .primaryAction) {
                // The symbol alone: on the Duo a label with words leaves the rail for a horizontal bar. The
                // title still names it in the overflow menu and to VoiceOver.
                Button(app.focus ? "Exit focus" : "Focus",
                       systemImage: app.focus ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right") {
                    app.focus.toggle()
                }
                .barInk()
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Button("See in graph", systemImage: "point.3.connected.trianglepath.dotted") { app.showGraph(from: .box) }
                .barInk()
        }
        moreItem(note)
        SearchToolbarItem()
    }

    private func editItem(_ note: Note) -> some ToolbarContent {
        let editing = NotePage.isEditing(note, app: app)
        return ToolbarItem(placement: .primaryAction) {
            if editing {
                // The one prominent button on the rail: the accent fill, with `on-accent` on it.
                Button {
                    store.finishEditing(note.id)
                    app.editing = false
                } label: {
                    DoneLabel()
                }
                .buttonStyle(.glassProminent)
                .tint(.token(.accent))
                .keyboardShortcut(.return, modifiers: .command)
            } else {
                Button("Edit", systemImage: "pencil") { app.editing = true }
                    .barInk()
            }
        }
        .visibilityPriority(.high)
    }

    /// Audit: secondary actions go in the system's overflow menu, not a custom "…" button.
    private func moreItem(_ note: Note) -> some ToolbarContent {
        ToolbarItemGroup(placement: .secondaryAction) {
            Button("Link to…", systemImage: "link.badge.plus") { linkingFrom = SplitTarget(id: note.id) }
            Button("Split note", systemImage: "square.split.1x2") { splitting = SplitTarget(id: note.id) }
            Button("Delete", systemImage: "trash", role: .destructive) { deleting = note.id }
        }
    }

    // MARK: Actions

    private var actions: BoxActions {
        BoxActions(
            open: { id in
                app.open(id, in: store)
                path = []
            },
            showConnections: {
                app.boxSide = .connections
                if !posture.isRegular { path = [.pageA] }
            },
            split: { id in splitting = SplitTarget(id: id) }
        )
    }

    private func connectionCount(_ note: Note) -> Int {
        note.links.count + store.liveNotes.filter { $0.links.contains { $0.to == note.id } }.count
    }

    /// Keeps `currentNote` pointing at a live note.
    private func syncCurrent() {
        if app.currentNote != current?.id { app.currentNote = current?.id }
    }

    /// After deleting, open the parent if live, else the first live note; the toast offers Undo.
    private func delete(_ id: String) {
        let next = store.deleteNote(id)
        app.editing = false
        app.focus = false
        // The deleted note is no longer "current", so leaving it must not remove it outright.
        app.currentNote = nil
        if let next { app.open(next, in: store) } else { app.currentNote = nil }
        path = []
        store.showToast("Deleted \(isolatedID(id)).", action: "Undo") { [store, app] in
            store.undeleteNote(id)
            app.open(id, in: store)
        }
    }
}

/// Done's check in `on-accent`. The prominent glass button picks its own label colour, white in both modes,
/// and ignores `foregroundStyle`; a symbol that carries its colour (`.alwaysOriginal`) keeps it.
private struct DoneLabel: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Label {
            Text("Done")
        } icon: {
            if let check { Image(uiImage: check) } else { Image(systemName: "checkmark") }
        }
    }

    private var check: UIImage? {
        let traits = UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light)
        guard let color = UIColor(named: ColorToken.onAccent.rawValue)?.resolvedColor(with: traits) else { return nil }
        return UIImage(systemName: "checkmark")?.withTintColor(color, renderingMode: .alwaysOriginal)
    }
}

/// The note being split, as a sheet item.
struct SplitTarget: Identifiable, Hashable {
    let id: String
}

/// Page A of an empty box in regular width.
private struct EmptySequence: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Sequence")
            Text("Your first permanent note will appear here as \(isolatedID("1")).")
                .typeStyle(.supporting)
                .foregroundStyle(.token(.ink4))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
