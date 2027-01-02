import SwiftUI
import UniformTypeIdentifiers
import SlipboxCore

// Linking two notes by dragging one across the fold (build list item 3). A note from page A's list is lifted
// and dropped on the note on page B; the drop opens "Why are they linked?" on page B, and the link is made
// only once a reason is written. Every way in has a twin without dragging: "Link with…" on each row's
// context menu and VoiceOver actions, and "Link to…" in the note's More actions, which picks a note first.

extension UTType {
    /// A note dragged inside Slipbox. Declared in the app's Info.plist.
    static let slipboxNote = UTType(exportedAs: "app.slipbox.note")
}

/// What a dragged note carries: its ID.
struct NoteRef: Codable, Transferable, Hashable {
    let id: String
    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .slipboxNote)
    }
}

/// A link being made: from the note on page B to the note dropped or picked, with its reason.
struct LinkDraft: Equatable, Identifiable {
    let from: String
    let to: String
    var reason = ""
    /// Optional (item 4). Most links have none.
    var type: LinkType? = nil
    var id: String { "\(from)→\(to)" }
}

extension BoxStore {
    /// Makes a link with its reason in one change. An existing link keeps its place and takes the new reason.
    func link(_ draft: LinkDraft) {
        update { box in
            box.addLink(from: draft.from, to: draft.to, now: now)
            box.setReason(from: draft.from, to: draft.to, reason: jsTrim(draft.reason), now: now)
            box.setLinkType(from: draft.from, to: draft.to, type: draft.type, now: now)
        }
        showToast("Linked \(isolatedID(draft.from)) to \(isolatedID(draft.to)).")
    }
}

extension AppState {
    /// Starts a link from `from` to `to`, unless they're the same note. An existing link starts with its reason.
    func proposeLink(from: String, to: String, in store: BoxStore) {
        guard from != to, store.note(from) != nil, store.note(to) != nil else { return }
        let existing = store.note(from)?.links.first { $0.to == to }
        linkDraft = LinkDraft(from: from, to: to, reason: existing?.reason ?? "", type: existing?.type)
    }
}

// MARK: The drop target on page B

/// Makes page B accept a note dropped from page A, with a frame and "Drop to link with 2a1" while one hovers.
struct LinkDropTarget: ViewModifier {
    let noteId: String
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @State private var targeted = false

    func body(content: Content) -> some View {
        content
            .dropDestination(for: NoteRef.self) { refs, _ in
                guard let ref = refs.first, ref.id != noteId else { return false }
                app.proposeLink(from: noteId, to: ref.id, in: store)
                return true
            } isTargeted: { targeted = $0 }
            .overlay {
                if targeted {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(.token(.accent), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .padding(6)
                        .overlay(alignment: .bottom) {
                            Text("Drop to link with \(isolatedID(noteId))")
                                .typeStyle(.controlStrong)
                                .foregroundStyle(.token(.surface))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(.token(.accent), in: .capsule)
                                .padding(.bottom, 24)
                        }
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.15), value: targeted)
    }
}

extension View {
    func linkDropTarget(for noteId: String) -> some View { modifier(LinkDropTarget(noteId: noteId)) }
}

// MARK: The reason card

/// "Why are they linked?": the two IDs, a reason (required) and Link. Sits at the bottom of page B.
struct LinkReasonCard: View {
    @Binding var draft: LinkDraft
    let cancel: () -> Void
    let confirm: () -> Void
    @Environment(BoxStore.self) private var store
    @FocusState private var focused: Bool

    private var canLink: Bool { !jsTrim(draft.reason).isEmpty }
    @Environment(\.keyboardBarHeight) private var keyboardBarHeight

    private var linkButton: some View {
        Button("Link", action: confirm)
            .buttonStyle(.slipboxPrimary)
            .disabled(!canLink)
            .keyboardShortcut(.return, modifiers: .command)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                IDText(draft.from, style: .badge, color: .ink3)
                Image(systemName: "arrow.forward").imageScale(.small).foregroundStyle(.token(.ink4)).accessibilityHidden(true)
                IDText(draft.to, style: .badge, color: .ink3)
                Text(verbatim: trunc(store.note(draft.to)?.title ?? "", 40))
                    .typeStyle(.control)
                    .foregroundStyle(.token(.ink3))
                    .lineLimit(1)
                Spacer(minLength: 4)
                // Link is up here, not under the chips: with the keyboard up on page B there is no room below.
                linkButton
                Button("Cancel link", systemImage: "xmark", action: cancel)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.token(.ink3))
                    .frame(minWidth: 44, minHeight: 44)
                    .keyboardShortcut(.cancelAction)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("New link from \(isolatedID(draft.from)) to \(isolatedID(draft.to))"))

            Text("Why are they linked?")
                .typeStyle(.stepTitle)
                .foregroundStyle(.token(.ink))
                .accessibilityAddTraits(.isHeader)
            TextField("Reason", text: $draft.reason, prompt: Text("Why is this link interesting?"), axis: .vertical)
                .typeStyle(.reason)
                .lineLimit(2...5)
                .focused($focused)
                .slipboxField(.reason)
                .accessibilityLabel(Text("Why the link is interesting"))
            LinkTypePicker(type: $draft.type)
            if keyboardBarHeight == 0 {
                SupportingText("A link without a reason is hard to use later.")
            }
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.token(.paper))
                .shadow(color: .black.opacity(0.14), radius: 18, y: 8)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
        .onAppear { focused = true }
    }
}

// MARK: Link to… (no drag)

/// Picks the note to link to, for "Link to…" in More actions. Notes already linked show a check and open
/// their reason for editing.
struct LinkPickerSheet: View {
    let from: String
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        let note = store.note(from)
        let linked = Set(note?.links.map(\.to) ?? [])
        let q = fold(jsTrim(query))
        let notes = store.liveNotes.filter { $0.id != from }
            .filter { q.isEmpty || fold($0.id).hasPrefix(q) || fold($0.title).contains(q) }
        NavigationStack {
            List(notes) { n in
                Button {
                    app.proposeLink(from: from, to: n.id, in: store)
                    dismiss()
                } label: {
                    HStack(spacing: 10) {
                        IDText(n.id, style: .listID, color: .ink3).frame(minWidth: 36, alignment: .leading)
                        Text(verbatim: jsTrim(n.title).isEmpty ? String(localized: "Untitled") : n.title)
                            .typeStyle(.control)
                            .foregroundStyle(.token(.ink))
                            .lineLimit(2)
                        Spacer(minLength: 4)
                        if linked.contains(n.id) {
                            Image(systemName: "checkmark").foregroundStyle(.token(.ink3))
                                .accessibilityLabel(Text("Already linked"))
                        }
                    }
                    .frame(minHeight: 44)
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search or jump to ID"))
            .navigationTitle(Text("Link \(isolatedID(from)) to…"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel) { dismiss() }.barInk() }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
