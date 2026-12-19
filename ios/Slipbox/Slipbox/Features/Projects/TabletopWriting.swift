import SwiftUI
import UniformTypeIdentifiers
import SlipboxCore

// Tabletop writing (build list item 8). Half folded on a table, the draft sits on the upper half and the
// lower half is at your hands. While you write a bridge, the lower half is a shelf of the notes that come
// next, above the keyboard: tap one to put it into the draft after the bridge, with a fresh bridge after it
// so you keep writing. With the keyboard down, the lower half is the outline board: every note and bridge
// as a numbered card, dragged to reorder. Every drag has a twin on the card's menu and in VoiceOver.

extension UTType {
    /// An item of a draft, dragged on the outline board. Declared in the app's Info.plist.
    static let slipboxDraftItem = UTType(exportedAs: "app.slipbox.draft-item")
}

/// What a dragged outline card carries: the project and the item's position.
struct DraftItemRef: Codable, Transferable, Hashable {
    let project: String
    let item: Int
    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .slipboxDraftItem)
    }
}

extension BoxStore {
    /// Puts a note into a draft at `position`, then an empty bridge after it. Returns the bridge's position.
    @discardableResult
    func insertNoteWithBridge(_ noteId: String, in projectId: String, at position: Int) -> Int {
        update { box in
            var at = 0
            box.editProject(projectId) { p in
                at = max(0, min(position, p.items.count))
                p.items.insert(.note(id: noteId), at: at)
                p.items.insert(.bridge(text: ""), at: at + 1)
            }
            return at + 1
        }
    }
}

/// The lower half in tabletop: the shelf while a bridge is being written, the board otherwise.
struct TabletopTools: View {
    let projectId: String
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @State private var keyboardUp = false

    var body: some View {
        Group {
            if let p = store.project(projectId) {
                if keyboardUp, let focus = app.draftFocus, p.items.indices.contains(focus) {
                    WritingShelf(project: p, focus: focus)
                } else {
                    OutlineBoard(project: p)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardUp = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardUp = false }
        .animation(.easeOut(duration: 0.2), value: keyboardUp)
    }
}

// MARK: The shelf

/// "Outline · 2 of 7", then the notes that come next as cards. Tapping one inserts it after the bridge.
private struct WritingShelf: View {
    let project: Project
    let focus: Int
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        let notes = nextNotesForDraft(project, at: focus + 1, liveNotes: store.liveNotes)
        let total = project.items.count
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                SectionLabel("Outline")
                Text("\(focus + 1) of \(total)")
                    .typeStyle(.listID)
                    .foregroundStyle(.token(.ink3))
                Spacer()
                Button("Hide keyboard", systemImage: "keyboard.chevron.compact.down") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
                .labelStyle(.iconOnly)
                .foregroundStyle(.token(.accent))
                .frame(minWidth: 44, minHeight: 44)
            }
            if notes.isEmpty {
                SupportingText("Every nearby note is already in the draft.")
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(Array(notes.enumerated()), id: \.element.id) { i, n in
                            Button {
                                let bridge = store.insertNoteWithBridge(n.id, in: project.id, at: focus + 1)
                                app.draftFocusRequest = bridge
                            } label: {
                                ShelfCard(note: n, next: i == 0)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("Insert note \(isolatedID(n.id)) into the draft"))
                            .accessibilityValue(Text(verbatim: n.title))
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .keepsKeyboard()
    }
}

private struct ShelfCard: View {
    let note: Note
    let next: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                IDText(note.id)
                if next {
                    Text("Next")
                        .typeStyle(.badge)
                        .foregroundStyle(.token(.accent))
                }
            }
            Group {
                if jsTrim(note.title).isEmpty { Text("Untitled") } else { Text(verbatim: note.title) }
            }
            .typeStyle(.control)
            .foregroundStyle(.token(.ink))
            .lineLimit(2)
            .multilineTextAlignment(.leading)
        }
        .padding(10)
        .frame(width: 200, alignment: .topLeading)
        .frame(minHeight: 64, alignment: .topLeading)
        .background(.token(.card), in: .rect(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(next ? Color.token(.accent) : .token(.hairlineB), lineWidth: next ? 1.5 : 1)
        }
    }
}

// MARK: The outline board

/// Every note and bridge as a numbered card, in order; gaps offer a bridge. Drag a card onto another to
/// move it there. Keyboard brings the keyboard back to the bridge you were writing (or a new one).
private struct OutlineBoard: View {
    let project: Project
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        let byId = store.liveById
        let rows = DraftRow.rows(outline(project, liveById: byId))
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionLabel("Outline · drag to reorder")
                Spacer()
                Button("Keyboard", systemImage: "keyboard") { bringKeyboard() }
                    .typeStyle(.control)
                    .foregroundStyle(.token(.accent))
                    .frame(minHeight: 44)
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 10)], alignment: .leading, spacing: 10) {
                    ForEach(rows) { r in
                        card(r, byId: byId)
                    }
                }
                .padding(.bottom, 12)
            }
            if project.items.isEmpty {
                EmptyStateText("No notes yet. Pull some in below, or from any note's side panel.")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

    @ViewBuilder
    private func card(_ r: DraftRow, byId: [String: Note]) -> some View {
        switch r.row {
        case .note(let item, let id):
            BoardCard(project: project, item: item) {
                VStack(alignment: .leading, spacing: 4) {
                    IDText(id)
                    Text(verbatim: byId[id]?.title ?? "")
                        .typeStyle(.control)
                        .foregroundStyle(.token(.ink))
                        .lineLimit(2)
                }
            } open: { app.open(id, in: store) }
        case .bridge(let item, let text):
            BoardCard(project: project, item: item, bridge: true) {
                UserText(text: jsTrim(text).isEmpty ? String(localized: "Empty bridge") : trunc(text, 70), style: .reason, color: .ink3)
                    .lineLimit(2)
            } open: {
                app.draftFocusRequest = item
            }
        case .gap(let a, let b, let at):
            Button {
                store.insertBridge(in: project.id, at: at)
                app.draftFocusRequest = at
            } label: {
                Label {
                    Text("Bridge \(isolatedID(a)) → \(isolatedID(b))")
                } icon: {
                    Image(systemName: "plus")
                }
                .typeStyle(.control)
                .foregroundStyle(.token(.accent))
                .padding(10)
                .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(.token(.accent), style: StrokeStyle(lineWidth: 1, dash: [5, 3]))
                }
            }
            .buttonStyle(.plain)
        case .gone(let item, let id):
            BoardCard(project: project, item: item) {
                Text("\(isolatedID(id)) was deleted from the slip-box.")
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.ink4))
            } open: {}
        }
    }

    /// Focuses the bridge last written, else the last bridge, else a new one at the end.
    private func bringKeyboard() {
        let bridges = project.items.indices.filter { if case .bridge = project.items[$0] { true } else { false } }
        if let f = app.draftFocus, bridges.contains(f) {
            app.draftFocusRequest = f
        } else if let last = bridges.last {
            app.draftFocusRequest = last
        } else {
            store.appendBridge(in: project.id)
            app.draftFocusRequest = project.items.count
        }
    }
}

/// A numbered card that can be dragged onto another card, with Move earlier, Move later and Remove as twins.
private struct BoardCard<Content: View>: View {
    let project: Project
    let item: Int
    var bridge = false
    @ViewBuilder var content: Content
    let open: () -> Void
    @Environment(BoxStore.self) private var store
    @State private var targeted = false

    var body: some View {
        let count = project.items.count
        Button(action: open) {
            HStack(alignment: .top, spacing: 10) {
                Text(verbatim: "\(item + 1)")
                    .typeStyle(.listID)
                    .foregroundStyle(.token(.ink4))
                    .frame(minWidth: 18, alignment: .trailing)
                    .accessibilityHidden(true)
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(bridge ? Color.token(.hl).opacity(0.28) : .token(.card))
                    .strokeBorder(targeted ? Color.token(.accent) : bridge ? Color.token(.gold).opacity(0.6) : .token(.hairlineB),
                                  style: StrokeStyle(lineWidth: targeted ? 2 : 1, dash: bridge && !targeted ? [5, 3] : []))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .draggable(DraftItemRef(project: project.id, item: item))
        .dropDestination(for: DraftItemRef.self) { refs, _ in
            guard let ref = refs.first, ref.project == project.id, ref.item != item else { return false }
            store.moveProjectItems(in: project.id, fromOffsets: IndexSet(integer: ref.item),
                                   toOffset: ref.item < item ? item + 1 : item)
            return true
        } isTargeted: { targeted = $0 }
        .contextMenu {
            Button("Move earlier", systemImage: "arrow.up") { store.moveProjectItem(in: project.id, at: item, by: -1) }
                .disabled(item == 0)
            Button("Move later", systemImage: "arrow.down") { store.moveProjectItem(in: project.id, at: item, by: 1) }
                .disabled(item >= count - 1)
            Button("Remove from draft", systemImage: "minus.circle", role: .destructive) {
                store.removeProjectItem(in: project.id, at: item)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text("\(item + 1) of \(count)"))
        .accessibilityAction(named: "Move earlier") { store.moveProjectItem(in: project.id, at: item, by: -1) }
        .accessibilityAction(named: "Move later") { store.moveProjectItem(in: project.id, at: item, by: 1) }
    }
}
