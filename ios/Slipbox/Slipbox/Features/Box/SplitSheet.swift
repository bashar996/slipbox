import SwiftUI
import SlipboxCore

/// Split a note into two (handover section 5, "Split"; prototype `openSplit`/`doSplit`). "Stays here"
/// starts with every paragraph but the last, "moves out" with the last. The two text areas sit side
/// by side when there is room and stack in compact width and book posture. Presented as a sheet from
/// the note and from Review.
struct SplitSheet: View {
    let noteId: String

    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture
    @Environment(\.dismiss) private var dismiss
    @State private var stays = ""
    @State private var moves = ""
    @State private var title = ""
    @State private var newId = ""
    @State private var loaded = false

    private var canSplit: Bool { !jsTrim(title).isEmpty && !jsTrim(moves).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Split into two notes")
                        .typeStyle(.stepTitle)
                        .foregroundStyle(.token(.ink))
                        .accessibilityAddTraits(.isHeader)
                    SupportingText("Keep one idea per note. The second becomes the next note in this sequence and links back.")
                }
                columns
                HStack(spacing: 8) {
                    Spacer()
                    Button("Cancel") { dismiss() }
                        .buttonStyle(.slipboxGhost)
                        .keyboardShortcut(.cancelAction)
                    Button("Split", action: split)
                        .buttonStyle(.slipboxPrimary)
                        .disabled(!canSplit)
                        .keyboardShortcut(.return, modifiers: .command)
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { Backdrop() }
        .presentationDetents([.large])
        .onAppear(perform: load)
    }

    @ViewBuilder
    private var columns: some View {
        let stacked = posture == .compact || posture == .book
        if stacked {
            VStack(alignment: .leading, spacing: 12) { keeps; newNote }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    keeps.frame(minWidth: 240)
                    newNote.frame(minWidth: 240)
                }
                VStack(alignment: .leading, spacing: 12) { keeps; newNote }
            }
        }
    }

    private var keeps: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(isolatedID(noteId)) keeps")
                .typeStyle(.sectionLabel)
                .foregroundStyle(.token(.muted))
            prose($stays, placeholder: "", label: "keeps")
        }
    }

    private var newNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(isolatedID(newId)) new")
                .typeStyle(.sectionLabel)
                .foregroundStyle(.token(.muted))
            TextField("State the second idea as a claim", text: $title, prompt: Placeholder("State the second idea as a claim"), axis: .vertical)
                .slipboxField(.stepTitle)
                .accessibilityLabel(Text("State the second idea as a claim"))
            prose($moves, placeholder: "Move the second idea here.", label: "Move the second idea here.")
        }
    }

    private func prose(_ text: Binding<String>, placeholder: LocalizedStringKey, label: LocalizedStringKey) -> some View {
        TextField(placeholder, text: text, axis: .vertical)
            .lineLimit(6...)
            .typeStyle(.readingBody)
            .foregroundStyle(.token(.ink))
            .environment(\.layoutDirection, text.wrappedValue.isRightToLeft ? .rightToLeft : .leftToRight)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.token(.surface))
                    .strokeBorder(.fieldBorder, lineWidth: 1)
            }
            .accessibilityLabel(Text(label))
    }

    private func load() {
        guard !loaded, let draft = store.box.splitDraft(noteId) else { return }
        loaded = true
        stays = draft.stays
        moves = draft.moves
        newId = draft.newId
    }

    private func split() {
        guard canSplit, let made = store.splitNote(noteId, stays: stays, newTitle: title, moves: moves) else { return }
        let id = noteId
        dismiss()
        store.showToast("Split into \(isolatedID(id)) and \(isolatedID(made)).", action: "Open \(isolatedID(made))") { [store, app] in
            app.open(made, in: store)
        }
    }
}
