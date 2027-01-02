import SwiftUI
import SlipboxCore

// Face-off (build list item 7). Not a mode: two notes that contradict each other, facing across the fold,
// with why you linked them. Opens from a Contradicts link in Connections or from Review's contradictions;
// Close returns you. Resolve asks what resolves it and files that as a new note after the first one,
// linked to both. Still open leaves them as they are.

/// Two notes in a face-off: `a` links to `b` as Contradicts (or the other way round).
struct FaceOffPair: Identifiable, Hashable {
    let a: String
    let b: String
    var id: String { "\(a)⇄\(b)" }
}

struct FaceOffView: View {
    let pair: FaceOffPair

    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture
    @Environment(\.dismiss) private var dismiss
    @State private var resolving = false
    @State private var resolution = ""
    @FocusState private var resolutionFocused: Bool

    /// Why they're linked: the reason on the link, whichever way it points.
    private var reason: String {
        let ab = store.note(pair.a)?.links.first { $0.to == pair.b }?.reason
        let ba = store.note(pair.b)?.links.first { $0.to == pair.a }?.reason
        return jsTrim(ab ?? "").isEmpty ? (ba ?? "") : (ab ?? "")
    }

    var body: some View {
        NavigationStack {
            Group {
                if let a = store.note(pair.a), let b = store.note(pair.b) {
                    if posture.isRegular {
                        TwoPage(balanced: true) {
                            ScrollView { side(a, other: b, first: true).padding(24) }
                        } pageB: {
                            ScrollView { side(b, other: a, first: false).padding(24) }
                        }
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 24) {
                                side(a, other: b, first: true)
                                Divider()
                                side(b, other: a, first: false)
                            }
                            .padding(20)
                        }
                    }
                } else {
                    EmptyStateText("One of these notes is gone.")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background { Backdrop() }
            .safeAreaInset(edge: .bottom) {
                if resolving { resolveCard }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .barInk()
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Still open") {
                        dismiss()
                        store.showToast("Left open. It stays in Review under Open contradictions.")
                    }
                    .barInk()
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Resolve") {
                        resolving = true
                        resolutionFocused = true
                    }
                    .disabled(resolving)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .accessibilityAction(.escape) { dismiss() }
    }

    // MARK: One side

    private func side(_ note: Note, other: Note, first: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                if !parentOf(note.id).isEmpty {
                    Text(verbatim: parentOf(note.id)).typeStyle(.listID).foregroundStyle(.token(.ink4))
                }
                Text("Permanent")
                    .typeStyle(.sectionLabel)
                    .foregroundStyle(.token(.ink3))
                Spacer(minLength: 8)
                Label {
                    Text(LinkType.contradicts.label)
                } icon: {
                    Image(systemName: LinkType.contradicts.symbol)
                }
                .typeStyle(.controlStrong)
                .foregroundStyle(.token(.accent))
                .accessibilityLabel(Text("Contradicts \(isolatedID(other.id))"))
            }
            IDText(note.id, style: .openNoteID, color: .ink3)
            Group {
                if jsTrim(note.title).isEmpty { Text("Untitled") } else { Text(verbatim: note.title) }
            }
            .typeStyle(.noteTitle)
            .foregroundStyle(.token(.ink))
            .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(paragraphs(note.body).enumerated()), id: \.offset) { _, p in
                    MarkdownParagraph(text: p, style: .readingBody, liveById: store.liveById, linkScheme: "slipbox-note")
                }
            }
            if first {
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel("Why you linked them")
                    if jsTrim(reason).isEmpty {
                        Text("No reason written yet.")
                            .typeStyle(.reason)
                            .foregroundStyle(.token(.ink4))
                    } else {
                        Text(verbatim: reason)
                            .typeStyle(.reason)
                            .foregroundStyle(.token(.ink2))
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.token(.hl).opacity(0.5), in: .rect(cornerRadius: 12, style: .continuous))
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    step(1, "Read both")
                    step(2, "Write what resolves it")
                }
                .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func step(_ n: Int, _ text: LocalizedStringKey) -> some View {
        HStack(spacing: 10) {
            Text(verbatim: "\(n)")
                .typeStyle(.badge)
                .foregroundStyle(.token(.ink))
                .frame(width: 24, height: 24)
                .overlay { Circle().strokeBorder(.token(.ink), lineWidth: 1) }
                .accessibilityHidden(true)
            Text(text)
                .typeStyle(.control)
                .foregroundStyle(.token(.ink2))
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Resolving

    private var newId: String { nextChild(pair.a, store.box.notes) }

    private var resolveCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("What resolves it?")
            TextField("State it as a claim", text: $resolution, prompt: Placeholder("State it as a claim"), axis: .vertical)
                .typeStyle(.slip)
                .focused($resolutionFocused)
                .padding(12)
                .background(.token(.card), in: .rect(cornerRadius: 10, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(.fieldBorder, lineWidth: 1)
                }
            HStack {
                SupportingText("It becomes \(isolatedID(newId)), after \(isolatedID(pair.a)), linked to both.")
                Spacer(minLength: 8)
                Button("Cancel") { resolving = false; resolution = "" }
                    .frame(minHeight: 44)
                Button("File as \(isolatedID(newId))", action: resolve)
                    .buttonStyle(.borderedProminent)
                    .disabled(jsTrim(resolution).isEmpty)
            }
        }
        .padding(16)
        .background(.token(.paper), in: .rect(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.token(.hairlineB), lineWidth: 1)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .keepsKeyboard()
    }

    /// Files the resolution after the first note, linked to both, and opens it to explain.
    private func resolve() {
        let title = jsTrim(resolution)
        guard !title.isEmpty else { return }
        let id = store.createNote(newId)
        store.setTitle(id, title)
        let why = String(localized: "Resolves the contradiction between \(pair.a) and \(pair.b).")
        let now = store.now
        store.update { box in
            for target in [pair.a, pair.b] {
                box.addLink(from: id, to: target, now: now)
                box.setReason(from: id, to: target, reason: why, now: now)
            }
        }
        dismiss()
        app.open(id, in: store)
        app.tab = .box
        app.editing = true
        store.showToast("Filed as \(isolatedID(id)). Explain it in your own words.")
    }
}

extension AppState {
    /// Opens the face-off for two notes that contradict each other.
    func faceOff(_ a: String, _ b: String) { faceOffPair = FaceOffPair(a: a, b: b) }
}
