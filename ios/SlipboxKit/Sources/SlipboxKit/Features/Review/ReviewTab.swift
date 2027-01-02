import SwiftUI
import SlipboxCore

/// The Review tab (handover sections 5 "Review" and 7 "Review"): the upkeep queues from `store.review`,
/// each with inline actions so the box can be tended without leaving the screen.
///
/// Regular width: page A holds the summary, the intro and the queue names as filters; page B the queues.
/// Compact: one scrolling page with the intro and then every queue, no filter.
struct ReviewTab: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture
    /// Links whose reason the user has typed into here. They stay listed until the user leaves Review.
    @State private var touched: Set<ReasonKey> = []
    /// The queue page B is filtered to, in regular width. nil shows every queue.
    @State private var filter: ReviewQueue?
    @State private var splitting: ReviewSplitTarget?
    @FocusState private var focusedReason: ReasonKey?

    var body: some View {
        NavigationStack {
            Group {
                if posture.isRegular {
                    TwoPage {
                        ScrollView { intro(showFilters: true).padding(16) }
                    } pageB: {
                        ScrollViewReader { proxy in
                            ScrollView { queues.padding(20) }
                                .onChange(of: app.showRevisitRequest, initial: true) { showRevisit(proxy) }
                        }
                    }
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 26) {
                                intro(showFilters: false)
                                queues
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                        }
                        .onChange(of: app.showRevisitRequest, initial: true) { showRevisit(proxy) }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .sheet(item: $splitting) { SplitSheet(noteId: $0.id).keyboardDismissControls() }
            .screenBackdrop()
            .toolbar { SearchToolbarItem() }
        }
        .barInk()
        .onChange(of: app.tab) {
            if app.tab != .review { touched = [] }
        }
        .onChange(of: posture.isRegular) {
            // The filter exists only in regular width.
            if !posture.isRegular { filter = nil }
        }
    }

    /// The Revisit widget's fallback ("Pick a note to revisit") lands on "Haven't seen these in a while".
    private func showRevisit(_ proxy: ScrollViewProxy) {
        guard app.showRevisitRequest else { return }
        app.showRevisitRequest = false
        filter = nil
        withAnimation { proxy.scrollTo(Self.revisitAnchor, anchor: .top) }
    }

    private static let revisitAnchor = "review.revisit"

    // MARK: Page A

    private func intro(showFilters: Bool) -> some View {
        let review = store.review
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Group {
                    if review.total > 0 {
                        Text("\(review.total) things to tend to")
                    } else {
                        Text("Nothing to tend to")
                    }
                }
                .typeStyle(.sectionLabel)
                .foregroundStyle(.token(.muted))
                ViewTitle("Review")
                SupportingText("A note's value is in its connections. Tend the box a little each day: give links their reasons, connect islands, make sure everything can be found.")
            }
            if showFilters {
                filters(review)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func filters(_ review: Review) -> some View {
        let counts: [(ReviewQueue, Int)] = [
            (.reasons, review.noReason.count), (.contradictions, review.contradictions.count), (.islands, review.islands.count),
            (.unreachable, review.unreachable.count), (.unchecked, review.unchecked.count)
        ].filter { $0.1 > 0 }
        return VStack(spacing: 2) {
            ForEach(counts, id: \.0) { queue, count in
                let current = filter == queue
                Button {
                    filter = current ? nil : queue
                } label: {
                    HStack(spacing: 10) {
                        Text(queue.title)
                            .typeStyle(current ? .controlStrong : .control)
                            .foregroundStyle(.token(.ink))
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        Text(verbatim: "\(count)")
                            .typeStyle(.badge)
                            .foregroundStyle(.token(.accentInk))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.token(.accent).opacity(0.14), in: .rect(cornerRadius: 5))
                    }
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44)
                    .background(current ? .token(.selRow) : .clear, in: .rect(cornerRadius: 8))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(current ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Review")
    }

    // MARK: Page B

    private var queues: some View {
        let notes = store.liveNotes
        let review = store.review
        let show = { (queue: ReviewQueue) in filter == nil || filter == queue }
        let reasons = reasonRows(notes)
        return VStack(alignment: .leading, spacing: 26) {
            if notes.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    EmptyStateText("Nothing to review until you've filed a few notes.")
                    Button("Process your inbox →") { app.tab = .inbox }
                        .typeStyle(.control)
                        .frame(minHeight: 44)
                }
            } else if review.total == 0 {
                Text("The box is in good shape. Every link has a reason and every note can be found.")
                    .typeStyle(.emptyState)
                    .foregroundStyle(.token(.ink3))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !reasons.isEmpty && show(.reasons) {
                QueueSection(queue: .reasons, count: review.noReason.count, more: reasons.count - 6) {
                    ForEach(reasons.prefix(6), id: \.key) { row in
                        reasonRow(row)
                    }
                }
            }
            if !review.contradictions.isEmpty && show(.contradictions) {
                QueueSection(queue: .contradictions, count: review.contradictions.count, more: review.contradictions.count - 5) {
                    ForEach(review.contradictions.prefix(5), id: \.self) { c in
                        contradictionRow(c)
                    }
                }
            }
            if !review.islands.isEmpty && show(.islands) {
                QueueSection(queue: .islands, count: review.islands.count, more: review.islands.count - 5) {
                    ForEach(review.islands.prefix(5)) { note in
                        islandRow(note, notes: notes)
                    }
                }
            }
            if !review.unreachable.isEmpty && show(.unreachable) {
                QueueSection(queue: .unreachable, count: review.unreachable.count, more: review.unreachable.count - 5) {
                    if store.box.index.isEmpty {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 4) { noIndexHint }
                            VStack(alignment: .leading, spacing: 0) { noIndexHint }
                        }
                    }
                    ForEach(review.unreachable.prefix(5)) { note in
                        unreachableRow(note)
                    }
                }
            }
            if !review.unchecked.isEmpty && show(.unchecked) {
                QueueSection(queue: .unchecked, count: review.unchecked.count, more: review.unchecked.count - 5) {
                    ForEach(review.unchecked.prefix(5)) { note in
                        uncheckedRow(note)
                    }
                }
            }
            if !review.resurface.isEmpty && filter == nil {
                resurface(review.resurface)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var noIndexHint: some View {
        SupportingText("You have no index entries yet.")
        Button("Create one →") {
            app.librarySection = .index
            app.tab = .library
        }
        .typeStyle(.control)
        .frame(minHeight: 44)
    }

    // MARK: Links without a reason

    /// Links to live notes with an empty reason, plus the ones the user has typed into while here.
    private func reasonRows(_ notes: [Note]) -> [ReasonRow] {
        let byId = store.liveById
        var rows: [ReasonRow] = []
        for n in notes {
            for l in n.links {
                guard let target = byId[l.to] else { continue }
                let key = ReasonKey(from: n.id, to: l.to)
                if jsTrim(l.reason).isEmpty || touched.contains(key) {
                    rows.append(ReasonRow(key: key, fromTitle: n.title, toTitle: target.title, reason: l.reason))
                }
            }
        }
        return rows
    }

    private func reasonRow(_ row: ReasonRow) -> some View {
        let reason = Binding(
            get: { store.note(row.key.from)?.links.first { $0.to == row.key.to }?.reason ?? "" },
            set: { value in
                touched.insert(row.key)
                // Return finishes the reason rather than starting a new line.
                if value.contains(where: \.isNewline) {
                    focusedReason = nil
                    store.setReason(from: row.key.from, to: row.key.to, reason: value.filter { !$0.isNewline })
                } else {
                    store.setReason(from: row.key.from, to: row.key.to, reason: value)
                }
            }
        )
        return VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) { reasonEnds(row) }
                VStack(alignment: .leading, spacing: 0) { reasonEnds(row) }
            }
            TextField("Why is this connection interesting?", text: reason, prompt: Placeholder("Why is this connection interesting?"), axis: .vertical)
                .slipboxField(.reason)
                .focused($focusedReason, equals: row.key)
                .submitLabel(.done)
                .accessibilityLabel("Why is this connection interesting?")
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.token(.surface).opacity(0.6))
                .strokeBorder(.cardEdge(light: .token(.rule).opacity(0.6)), lineWidth: 1)
        }
    }

    @ViewBuilder
    private func reasonEnds(_ row: ReasonRow) -> some View {
        Button {
            app.open(row.key.from, in: store)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                IDText(row.key.from, style: .openNoteID, color: .ink3)
                titleText(row.fromTitle, 64)
                    .typeStyle(.control)
                    .foregroundStyle(.token(.ink))
                    .multilineTextAlignment(.leading)
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "arrow.forward")
                .foregroundStyle(.token(.faint))
                .accessibilityHidden(true)
            IDText(row.key.to, style: .openNoteID, color: .ink3)
            titleText(row.toTitle, 64)
                .typeStyle(.control)
                .foregroundStyle(.token(.ink))
            if !jsTrim(row.reason).isEmpty {
                Image(systemName: "checkmark")
                    .fontWeight(.bold)
                    .foregroundStyle(.token(.green))
                    .accessibilityLabel("Done")
            }
        }
    }

    // MARK: Islands, unreachable, unchecked

    private func noteButton(_ note: Note) -> some View {
        Button {
            app.open(note.id, in: store)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                IDText(note.id, style: .openNoteID, color: .ink3)
                    .frame(minWidth: 34, alignment: .leading)
                titleText(note.title, 70)
                    .typeStyle(.control)
                    .foregroundStyle(.token(.ink))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    /// Two notes that contradict each other, and why. Opens the face-off.
    private func contradictionRow(_ c: Review.Contradiction) -> some View {
        let byId = store.liveById
        return Button {
            app.faceOff(c.from, c.to)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    IDText(c.from, style: .openNoteID, color: .ink3)
                    titleText(byId[c.from]?.title ?? "", 44).typeStyle(.control).foregroundStyle(.token(.ink))
                    Image(systemName: LinkType.contradicts.symbol)
                        .imageScale(.small)
                        .foregroundStyle(.token(.accent))
                        .accessibilityLabel(Text("contradicts"))
                    IDText(c.to, style: .openNoteID, color: .muted)
                    titleText(byId[c.to]?.title ?? "", 44).typeStyle(.control).foregroundStyle(.token(.ink))
                }
                .multilineTextAlignment(.leading)
                if !jsTrim(c.reason).isEmpty {
                    Text(verbatim: c.reason)
                        .typeStyle(.reason)
                        .foregroundStyle(.token(.ink3))
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func islandRow(_ note: Note, notes: [Note]) -> some View {
        AdaptiveRow {
            noteButton(note)
        } action: {
            Menu {
                ForEach(notes.filter { $0.id != note.id }) { other in
                    Button {
                        store.addLink(from: note.id, to: other.id)
                        store.showToast("Linked \(isolatedID(note.id)) → \(isolatedID(other.id)). Say why in the list above.")
                    } label: {
                        Text(verbatim: "\(other.id) · \(trunc(other.title, 40))")
                    }
                }
            } label: {
                AddMenuLabel(text: "+ Link to…")
            }
            .accessibilityLabel("+ Link to…")
        }
    }

    private func unreachableRow(_ note: Note) -> some View {
        AdaptiveRow {
            noteButton(note)
        } action: {
            if !store.box.index.isEmpty {
                Menu {
                    ForEach(store.box.index, id: \.term) { entry in
                        Button {
                            store.pin(note.id, to: entry.term)
                        } label: {
                            Text(verbatim: entry.term)
                        }
                    }
                } label: {
                    AddMenuLabel(text: "+ Add to entry…")
                }
                .accessibilityLabel("+ Add to entry…")
            }
        }
    }

    private func uncheckedRow(_ note: Note) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            noteButton(note)
            FlowButtons {
                if !note.ownWords {
                    Button("It's in my words") { store.editNote(note.id) { $0.ownWords = true } }
                        .buttonStyle(.slipboxGhost)
                }
                if !note.oneIdea {
                    Button("It's one idea") { store.editNote(note.id) { $0.oneIdea = true } }
                        .buttonStyle(.slipboxGhost)
                    Button("Split it") { splitting = ReviewSplitTarget(id: note.id) }
                        .buttonStyle(.slipboxGhost)
                }
            }
            .padding(.leading, 44)
        }
    }

    // MARK: Worth another look

    private func resurface(_ notes: [Note]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Color.clear.frame(height: 0).id(Self.revisitAnchor)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { resurfaceHeader }
                VStack(alignment: .leading, spacing: 0) { resurfaceHeader }
            }
            SupportingText("Re-reading old notes next to new ones is where surprise connections come from.")
            ForEach(notes) { note in
                Button {
                    app.open(note.id, in: store)
                } label: {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) { resurfaceRow(note) }
                        VStack(alignment: .leading, spacing: 2) { resurfaceRow(note) }
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.token(.surface).opacity(0.45))
                .strokeBorder(.cardEdge(light: .token(.rule).opacity(0.7)), lineWidth: 1)
        }
    }

    @ViewBuilder
    private func resurfaceRow(_ note: Note) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            IDText(note.id, style: .openNoteID, color: .ink3)
                .frame(minWidth: 34, alignment: .leading)
            titleText(note.title, 70)
                .typeStyle(.slip)
                .foregroundStyle(.token(.ink))
                .multilineTextAlignment(.leading)
        }
        Spacer(minLength: 0)
        Text("Last opened \(String(localized: ago(note.visited > 0 ? note.visited : note.edited, now: store.now).localized))")
            .typeStyle(.supporting)
            .foregroundStyle(.token(.muted))
    }

    @ViewBuilder
    private var resurfaceHeader: some View {
        Text("Haven't seen these in a while")
            .typeStyle(.stepTitle)
            .foregroundStyle(.token(.ink))
            .accessibilityAddTraits(.isHeader)
        Spacer(minLength: 8)
        Button {
            openRandomNote()
        } label: {
            Label("Random note", systemImage: "shuffle")
                .typeStyle(.control)
                .frame(minHeight: 44)
        }
    }

    /// Opens a random live note other than the one open in the Box tab.
    private func openRandomNote() {
        let others = store.liveNotes.filter { $0.id != app.currentNote }
        guard let pick = others.randomElement() else {
            store.showToast("You need a few more notes for that.")
            return
        }
        app.open(pick.id, in: store)
    }

    private func titleText(_ title: String, _ n: Int) -> Text {
        jsTrim(title).isEmpty ? Text("Untitled") : Text(verbatim: trunc(title, n))
    }
}

// MARK: - Pieces

/// The four filterable queues, with their headings.
private enum ReviewQueue: Hashable {
    case reasons, contradictions, islands, unreachable, unchecked

    var title: LocalizedStringKey {
        switch self {
        case .reasons: "Links without a reason"
        case .contradictions: "Open contradictions"
        case .islands: "Islands: no links in or out"
        case .unreachable: "Not reachable from the index"
        case .unchecked: "Not yet confirmed"
        }
    }
}

private struct ReasonKey: Hashable {
    var from: String
    var to: String
}

private struct ReasonRow {
    var key: ReasonKey
    var fromTitle: String
    var toTitle: String
    var reason: String
}

private struct ReviewSplitTarget: Identifiable {
    var id: String
}

/// A queue: its heading with the full count, its rows, and "+ n more" past the cap.
private struct QueueSection<Rows: View>: View {
    let queue: ReviewQueue
    let count: Int
    let more: Int
    @ViewBuilder var rows: Rows

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(queue.title)
                    .typeStyle(.stepTitle)
                    .foregroundStyle(.token(.ink))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Text(verbatim: "\(count)")
                    .typeStyle(.badge)
                    .foregroundStyle(.token(.accent))
            }
            .padding(.bottom, 8)
            .overlay(alignment: .bottom) {
                Rectangle().fill(.token(.rule)).frame(height: 1)
            }
            rows
            if more > 0 {
                Text("+ \(more) more")
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.muted))
            }
        }
    }
}

/// A note row with an action beside it, wrapping the action underneath when there is no room.
private struct AdaptiveRow<Lead: View, Action: View>: View {
    @ViewBuilder var lead: Lead
    @ViewBuilder var action: Action

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                lead
                action.fixedSize()
            }
            VStack(alignment: .leading, spacing: 4) {
                lead
                action
            }
        }
    }
}

/// The dashed label of an add menu ("+ Link to…").
private struct AddMenuLabel: View {
    let text: LocalizedStringKey

    var body: some View {
        HStack(spacing: 8) {
            Text(text)
            Image(systemName: "chevron.down").imageScale(.small)
        }
        .typeStyle(.control)
        .foregroundStyle(.token(.ink3))
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.token(.rule2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
    }
}

/// Buttons in a row that stack when they do not fit.
private struct FlowButtons<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { content }
            VStack(alignment: .leading, spacing: 8) { content }
        }
    }
}

#Preview("Compact") {
    let store = BoxStore(persistence: MemoryBoxPersistence(initial: Box.sample(now: systemClock())))
    ReviewTab()
        .environment(store)
        .environment(AppState())
}

#Preview("Open") {
    let store = BoxStore(persistence: MemoryBoxPersistence(initial: Box.sample(now: systemClock())))
    ReviewTab()
        .environment(store)
        .environment(AppState())
        .environment(\.posture, .open)
}
