import SwiftUI
import UniformTypeIdentifiers
import SlipboxCore

// Sort (build list item 7). The same slips as Process, for a different job: file fast. Page A lists the
// slips, page B is the slip-box outline. Hold a slip, drag it across the fold and drop it on a note, then
// choose "File under 2a" (it will continue that line) or "Link to 2a". Either way the slip opens in
// Process with that step already done: a slip never becomes a note without its own words.
// The twin without dragging: "File under…" and "Link to…" on every slip's menu, which pick a note first.

extension UTType {
    /// An inbox slip dragged inside Slipbox. Declared in the app's Info.plist.
    static let slipboxSlip = UTType(exportedAs: "app.slipbox.slip")
}

/// What a dragged slip carries: its ID.
struct SlipRef: Codable, Transferable, Hashable {
    let id: String
    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .slipboxSlip)
    }
}

/// What dropping or picking a note does with a slip.
enum SortChoice: Hashable { case file, link }

extension AppState {
    /// Starts processing the slip with its place or a link already chosen, and switches to Process.
    func sort(_ slipId: String, _ choice: SortChoice, to noteId: String) {
        var draft = processing?.fid == slipId ? processing! : ProcessDraft(fid: slipId)
        switch choice {
        case .file:
            draft.parent = noteId
            // So the chosen note shows among the places in step 2.
            draft.q = noteId
        case .link:
            if !draft.links.contains(where: { $0.to == noteId }) { draft.links.append(Link(to: noteId)) }
        }
        processing = draft
        inboxMode = .process
    }
}

/// Sort or Process, on top of the left page.
struct InboxModeSwitcher: View {
    @Environment(AppState.self) private var app

    var body: some View {
        @Bindable var app = app
        Picker("Inbox mode", selection: $app.inboxMode) {
            Text("Sort").tag(InboxMode.sort)
            Text("Process").tag(InboxMode.process)
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }
}

/// A slip waiting for a note to be picked from its menu.
struct SlipSortRequest: Identifiable {
    let slip: Fleeting
    let choice: SortChoice
    var id: String { slip.id + (choice == .file ? "/file" : "/link") }
}

// MARK: Page B: the slip-box outline

/// Every live note in ID order, indented by its place in the sequence. Each row takes a dropped slip.
struct SortOutline: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @State private var query = ""
    @State private var dropped: (slip: String, note: String)?

    var body: some View {
        let notes = matching
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                ViewTitle("Slip-box")
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.token(.ink3))
                        .accessibilityHidden(true)
                    TextField("Search the slip-box", text: $query, prompt: Placeholder("Search the slip-box"))
                        .typeStyle(.control)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 40)
                .background(.token(.card), in: .rect(cornerRadius: 10, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(.fieldBorder, lineWidth: 1)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 8)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(notes) { note in
                        SortOutlineRow(note: note, indent: query.isEmpty) { slipId in
                            dropped = (slipId, note.id)
                        }
                        // The choice points at the note the slip landed on.
                        .confirmationDialog(dialogTitle, isPresented: Binding { dropped?.note == note.id } set: { if !$0 { dropped = nil } },
                                            titleVisibility: .visible) {
                            if let d = dropped {
                                Button("File under \(isolatedID(d.note))") { app.sort(d.slip, .file, to: d.note) }
                                Button("Link to \(isolatedID(d.note))") { app.sort(d.slip, .link, to: d.note) }
                                Button("Cancel", role: .cancel) {}
                            }
                        }
                    }
                    if notes.isEmpty {
                        EmptyStateText(store.liveNotes.isEmpty ? "No notes yet. Process a slip to file the first one." : "No notes match.")
                            .padding(.vertical, 12)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 18)
            }
            SupportingText("Drop a slip on a note to file it under that note or link to it.")
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
        }
    }

    private var dialogTitle: Text {
        guard let d = dropped else { return Text(verbatim: "") }
        let title = store.note(d.note).map { jsTrim($0.title).isEmpty ? String(localized: "Untitled") : trunc($0.title, 48) } ?? ""
        return Text("\(isolatedID(d.note)) \(title)")
    }

    private var matching: [Note] {
        let q = fold(jsTrim(query))
        let live = store.liveNotes
        guard !q.isEmpty else { return live }
        return live.filter { $0.id.hasPrefix(q) || fold($0.title).contains(q) }
    }
}

private struct SortOutlineRow: View {
    let note: Note
    let indent: Bool
    let drop: (String) -> Void
    @State private var targeted = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            IDText(note.id)
                .frame(minWidth: 34, alignment: .leading)
            Group {
                if jsTrim(note.title).isEmpty { Text("Untitled") } else { Text(verbatim: note.title) }
            }
            .typeStyle(.control)
            .foregroundStyle(.token(.ink))
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            if targeted {
                Text("Drop")
                    .typeStyle(.controlStrong)
                    .foregroundStyle(.token(.accent))
            }
        }
        .padding(.leading, indent ? CGFloat(max(0, segs(note.id).count - 1)) * 14 : 0)
        .padding(.horizontal, 8)
        .frame(minHeight: 44)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(targeted ? Color.token(.accent).opacity(0.1) : .clear)
                .strokeBorder(targeted ? Color.token(.accent) : .clear, style: StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
        }
        .contentShape(.rect)
        .dropDestination(for: SlipRef.self) { refs, _ in
            guard let ref = refs.first else { return false }
            drop(ref.id)
            return true
        } isTargeted: { targeted = $0 }
        .animation(.easeOut(duration: 0.12), value: targeted)
        .accessibilityElement(children: .combine)
    }
}

// MARK: Picking a note from a slip's menu

/// "File under…" or "Link to…" without dragging: search, then pick the note.
struct SlipSortSheet: View {
    let request: SlipSortRequest
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        let q = fold(jsTrim(query))
        let notes = store.liveNotes.filter { q.isEmpty || $0.id.hasPrefix(q) || fold($0.title).contains(q) }
        NavigationStack {
            List(notes) { note in
                Button {
                    app.sort(request.slip.id, request.choice, to: note.id)
                    dismiss()
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        IDText(note.id).frame(minWidth: 34, alignment: .leading)
                        Group {
                            if jsTrim(note.title).isEmpty { Text("Untitled") } else { Text(verbatim: note.title) }
                        }
                        .typeStyle(.control)
                        .foregroundStyle(.token(.ink))
                    }
                    .frame(minHeight: 44)
                }
                .accessibilityElement(children: .combine)
            }
            .listStyle(.plain)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search the slip-box"))
            .navigationTitle(request.choice == .file ? Text("File under…") : Text("Link to…"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                        .barInk()
                }
            }
        }
    }
}

extension View {
    /// The slip's menu: "File under…" and "Link to…", also as VoiceOver actions. Dragging is added in Sort.
    func slipSortActions(_ slip: Fleeting, draggable: Bool, ask: @escaping (SlipSortRequest) -> Void) -> some View {
        self
            .contextMenu {
                Button("File under…", systemImage: "arrow.turn.down.right") { ask(SlipSortRequest(slip: slip, choice: .file)) }
                Button("Link to…", systemImage: "link") { ask(SlipSortRequest(slip: slip, choice: .link)) }
            }
            .accessibilityAction(named: "File under…") { ask(SlipSortRequest(slip: slip, choice: .file)) }
            .accessibilityAction(named: "Link to…") { ask(SlipSortRequest(slip: slip, choice: .link)) }
            .modifier(SlipDrag(slip: slip, enabled: draggable))
    }
}

private struct SlipDrag: ViewModifier {
    let slip: Fleeting
    let enabled: Bool
    func body(content: Content) -> some View {
        if enabled {
            content.draggable(SlipRef(id: slip.id)) {
                Text(verbatim: trunc(slip.text, 60))
                    .typeStyle(.slip)
                    .foregroundStyle(.token(.ink))
                    .padding(12)
                    .frame(maxWidth: 280, alignment: .leading)
                    .background(.token(.slip), in: .rect(cornerRadius: 6))
            }
        } else {
            content
        }
    }
}
