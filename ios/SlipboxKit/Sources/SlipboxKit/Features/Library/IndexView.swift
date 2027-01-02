import SwiftUI
import SlipboxCore

/// The index (handover sections 5 and 7; prototype `vMisc`): an add-term field, then each entry with
/// its live notes as chips that open the note and can be unpinned. Removing an entry that has notes
/// asks first.
struct IndexView: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture

    @State private var term = ""
    /// The term that was refused, for "“term” is already an entry."
    @State private var refused: String?
    @State private var removing: IndexEntry?

    var body: some View {
        let byId = store.liveById
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                LibraryHeader(title: "Index", intro: "Entry points, not categories. A keyword points to one or two notes; the links and sequences do the rest.")
                addField
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(store.box.index, id: \.term) { entry in
                        entryRow(entry, byId: byId)
                        Rectangle().fill(.token(.rule)).frame(height: 1)
                    }
                }
                if store.box.index.isEmpty {
                    EmptyStateText("No entries yet. Add a keyword you'd think to look up.")
                }
            }
            .libraryPagePadding(posture.isRegular)
        }
        .confirmationDialog(Text("Remove \"\(removing?.term ?? "")\"?"), isPresented: removingBinding, titleVisibility: .visible, presenting: removing) { entry in
            Button("Remove entry", role: .destructive) { store.removeIndexEntry(entry.term) }
        } message: { entry in
            Text("The notes stay; only this entry point goes. \(liveIds(entry, byId: byId).count) notes may become unreachable from the index.")
        }
    }

    private var addField: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                TextField("New keyword…", text: $term, prompt: Placeholder("New keyword…"))
                    .slipboxField(invalid: refused != nil)
                    .submitLabel(.done)
                    .onSubmit(add)
                    .onChange(of: term) { refused = nil }
                Button("Add entry", action: add)
                    .buttonStyle(.slipboxPrimary)
            }
            if let refused {
                FieldError(text: "\"\(refused)\" is already an entry.")
            }
        }
    }

    private func entryRow(_ entry: IndexEntry, byId: [String: Note]) -> some View {
        let ids = liveIds(entry, byId: byId)
        return HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                UserText(text: entry.term, style: .indexTerm)
                    .accessibilityAddTraits(.isHeader)
                ForEach(ids, id: \.self) { id in
                    HStack(spacing: 4) {
                        Button {
                            app.open(id, in: store)
                        } label: {
                            Chip {
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    IDText(id, color: .accent)
                                    Text(verbatim: trunc(byId[id]?.title ?? "", 60))
                                        .typeStyle(.control)
                                        .foregroundStyle(.token(.ink))
                                        .multilineTextAlignment(.leading)
                                }
                                .padding(.vertical, 6)
                            }
                            .frame(minHeight: 44)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        removeButton("Remove from entry") { store.unpin(id, from: entry.term) }
                    }
                }
                if ids.isEmpty {
                    SupportingText("No notes yet. Add one from a note's side panel.")
                }
                if indexEntryHasTooMany(entry, liveById: byId) {
                    Text("More than four notes here. Point to one entry note and let it link the rest.")
                        .typeStyle(.supporting)
                        .foregroundStyle(.token(.accent))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            removeButton("Remove entry") {
                if ids.isEmpty { store.removeIndexEntry(entry.term) } else { removing = entry }
            }
        }
        .padding(.vertical, 10)
    }

    private func removeButton(_ label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.token(.muted))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    private func liveIds(_ entry: IndexEntry, byId: [String: Note]) -> [String] {
        entry.ids.filter { byId[$0] != nil }.sorted { cmpId($0, $1) < 0 }
    }

    private func add() {
        let t = jsTrim(term)
        guard !t.isEmpty else { return }
        if store.addIndexTerm(t) { term = "" } else { refused = t }
    }

    private var removingBinding: Binding<Bool> {
        Binding { removing != nil } set: { if !$0 { removing = nil } }
    }
}
