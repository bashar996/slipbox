import SwiftUI
import SlipboxCore

/// The Inbox tab (handover sections 6 and 7, Inbox and processing).
///
/// Compact width shows the slip list; picking a slip pushes one scrolling page with the slip and the
/// three steps. Regular width shows two pages: page A is the list, or while processing the slip and
/// step 2; page B is "Pick a slip to process it.", or steps 1 and 3 with the new ID and File.
///
/// The draft lives in `app.processing`, so it survives leaving the tab, a posture change and the app
/// going to the background.
struct InboxTab: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture
    @State private var filed = 0
    @State private var sortRequest: SlipSortRequest?

    /// The slip being processed, if its draft still points at a slip in the inbox.
    private var slip: Fleeting? { app.processing.flatMap { store.slip($0.fid) } }

    var body: some View {
        NavigationStack {
            Group {
                if posture.isRegular {
                    TwoPage {
                        VStack(spacing: 0) {
                            InboxModeSwitcher()
                            if app.inboxMode == .sort {
                                SlipList(selected: nil, sorting: true, pick: pick, ask: ask)
                            } else if let slip {
                                ProcessPage(part: .a, slip: slip, file: file, discard: discard)
                            } else {
                                SlipList(selected: nil, sorting: false, pick: pick, ask: ask)
                            }
                        }
                    } pageB: {
                        if app.inboxMode == .sort {
                            SortOutline()
                        } else if let slip {
                            ProcessPage(part: .b, slip: slip, file: file, discard: discard)
                        } else {
                            EmptyStateText("Pick a slip to process it.")
                                .multilineTextAlignment(.center)
                                .padding(24)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                } else {
                    SlipList(selected: nil, sorting: false, pick: pick, ask: ask)
                        .page(.a)
                }
            }
            .screenBackdrop()
            .toolbar {
                if posture.isRegular, app.inboxMode == .process, let slip { SlipStepper { step(from: slip, by: $0) } }
                SearchToolbarItem()
            }
            .navigationDestination(isPresented: processingPushed) {
                if let slip {
                    ProcessPage(part: .compact, slip: slip, file: file, discard: discard)
                        .page(.b)
                        .screenBackdrop()
                        .namedBack()
                        .toolbar {
                            SlipStepper { step(from: slip, by: $0) }
                            SearchToolbarItem()
                        }
                }
            }
        }
        .barInk()
        .sheet(item: $sortRequest) { SlipSortSheet(request: $0) }
        .sensoryFeedback(.success, trigger: filed)
        .onChange(of: app.tab, initial: true) { startProcessingIfRegular() }
        .onChange(of: posture) { startProcessingIfRegular() }
        .onChange(of: app.inboxMode) { startProcessingIfRegular() }
        #if DEBUG
        .onAppear(perform: applyDebugLaunchArguments)
        #endif
    }

    /// In compact width, processing is a pushed page. Back (the system's) ends processing.
    private var processingPushed: Binding<Bool> {
        Binding {
            !posture.isRegular && slip != nil
        } set: { shown in
            // Only the compact Back clears the draft; a posture change leaves it alone.
            if !shown && !posture.isRegular { app.processing = nil }
        }
    }

    // MARK: Actions

    private func pick(_ slip: Fleeting) {
        app.process(slip.id)
        app.inboxMode = .process
    }

    private func ask(_ request: SlipSortRequest) { sortRequest = request }

    /// In regular width, opening the Inbox with slips and no draft starts processing the first slip.
    private func startProcessingIfRegular() {
        guard posture.isRegular, app.tab == .inbox, app.inboxMode == .process, slip == nil, let first = store.box.fleeting.first else { return }
        app.processing = ProcessDraft(fid: first.id)
    }

    /// Previous slip and Next slip, wrapping around. Moving starts a fresh draft, as the prototype does.
    private func step(from slip: Fleeting, by offset: Int) {
        let slips = store.box.fleeting
        guard let i = slips.firstIndex(where: { $0.id == slip.id }) else { return }
        let next = slips[(i + offset + slips.count) % slips.count]
        if next.id != slip.id { app.processing = ProcessDraft(fid: next.id) }
    }

    /// Files the note, opens it in the Box tab and offers the next slip.
    private func file(_ draft: ProcessDraft) {
        guard let id = store.fileSlip(draft) else { return }
        filed += 1
        app.processing = nil
        app.open(id, in: store)
        let remaining = store.box.fleeting.count
        if remaining > 0 {
            store.showToast("Filed as \(isolatedID(id)).", action: "Next slip (\(remaining))") { [app, store] in
                guard let first = store.box.fleeting.first else { return }
                app.processing = ProcessDraft(fid: first.id)
                app.tab = .inbox
            }
        } else {
            store.showToast("Filed as \(isolatedID(id)).")
        }
    }

    /// Removes the slip with an Undo that puts it back at the same position. In regular width the
    /// next slip comes up; in compact width the list returns.
    private func discard(_ slip: Fleeting) {
        guard let (removed, position) = store.discardSlip(slip.id) else { return }
        let slips = store.box.fleeting
        let next = !posture.isRegular ? nil : position < slips.count ? slips[position] : position > 0 ? slips[position - 1] : nil
        app.processing = next.map { ProcessDraft(fid: $0.id) }
        store.showToast("Slip discarded.", action: "Undo") { [store] in
            store.restoreSlip(removed, at: position)
        }
    }
}

/// Previous slip and Next slip on the toolbar.
private struct SlipStepper: ToolbarContent {
    let step: (Int) -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button("Previous slip", systemImage: "chevron.up") { step(-1) }
                .barInk()
        }
        ToolbarItem(placement: .primaryAction) {
            Button("Next slip", systemImage: "chevron.down") { step(1) }
                .barInk()
        }
    }
}

// MARK: The list

/// Yellow slips, newest first, each with its text, origin and age.
private struct SlipList: View {
    let selected: String?
    /// Sort mode: slips can be dragged across the fold.
    let sorting: Bool
    let pick: (Fleeting) -> Void
    let ask: (SlipSortRequest) -> Void
    @Environment(BoxStore.self) private var store

    var body: some View {
        let slips = store.box.fleeting
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 12) {
                        ViewTitle("Inbox")
                        if !slips.isEmpty {
                            Text(verbatim: "\(slips.count)")
                                .typeStyle(.badge)
                                .foregroundStyle(.token(.ink))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(.token(.hl), in: .rect(cornerRadius: 4, style: .continuous))
                                .accessibilityHidden(true)
                        }
                    }
                    if sorting {
                        SupportingText("Hold a slip and drag it across to the note it belongs with.")
                    } else {
                        SupportingText("Fleeting notes are reminders, not knowledge. Process each within a day or two, or let it go.")
                    }
                }
                .padding(.horizontal, 4)
                .padding(.top, 2)
                .padding(.bottom, 6)

                ForEach(Array(slips.enumerated()), id: \.element.id) { i, slip in
                    SlipRow(slip: slip, now: store.now, selected: slip.id == selected) { pick(slip) }
                        .slipSortActions(slip, draggable: sorting, ask: ask)
                        .riseIn(delay: Double(min(i, 8)) * 0.035)
                }

                if slips.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        EmptyStateText("Inbox zero.")
                        SupportingText("Go read something. Capture is one tap away.")
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 8)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
        }
    }
}

private struct SlipRow: View {
    let slip: Fleeting
    let now: Millis
    let selected: Bool
    let pick: () -> Void

    var body: some View {
        let stale = slipAge(slip, now: now).stale
        Button(action: pick) {
            SlipCard(selected: selected) {
                VStack(alignment: .leading, spacing: 6) {
                    UserText(text: slip.text, style: .slip)
                    HStack(spacing: 6) {
                        OriginIcon(origin: slip.origin, size: 11)
                            .foregroundStyle(.token(selected ? .ink3 : .ink4))
                        Text(LocalizedStringResource(stringLiteral: slip.origin))
                            .foregroundStyle(.token(selected ? .ink3 : .ink4))
                            .accessibilityHidden(true)
                        Spacer(minLength: 8)
                        // "going stale" is in the words as well as the accent, so colour is not the only signal.
                        Text(slipAgeText(slip, now: now))
                            .foregroundStyle(.token(selected ? .ink3 : stale ? .accent : .ink4))
                    }
                    .typeStyle(.listID)
                }
            }
            .shadow(color: .black.opacity(selected ? 0.12 : 0.06), radius: selected ? 10 : 1, y: selected ? 8 : 1)
            .contentShape(.rect(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: Debug

#if DEBUG
private extension InboxTab {
    /// `-SlipboxProcess <stage>` starts processing the first slip with a draft at that stage, for checking
    /// the status line in the simulator: blank, copy, claim, explain, place, link, reason, ready.
    func applyDebugLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-SlipboxProcess"), let first = store.box.fleeting.first else { return }
        let stage = args.indices.contains(i + 1) ? args[i + 1] : "blank"
        var draft = ProcessDraft(fid: first.id)
        let stages = ["blank", "copy", "claim", "explain", "place", "link", "reason", "ready"]
        let reached = stages.firstIndex(of: stage) ?? 0
        if stage == "copy" { draft.body = first.text }
        if reached >= 2 { draft.title = "Diversity pays early and costs late" }
        if reached >= 3 { draft.body = "Wider at first." }
        if reached >= 4 { draft.body = "Different framings widen the search at the start, but the same spread slows the team down once it has to converge on one answer." }
        if reached >= 5 { draft.parent = "2a" }
        if reached >= 6 { draft.links = [Link(to: "2a1")] }
        if reached >= 7 { draft.links = [Link(to: "2a1", reason: "The phase effect this builds on.")] }
        app.processing = draft
        app.tab = .inbox
    }
}
#endif

#Preview("Compact") {
    let store = BoxStore()
    store.replace(with: Box.sample(now: store.now))
    let app = AppState()
    app.tab = .inbox
    return InboxTab()
        .environment(store)
        .environment(app)
}

#Preview("Open, processing") {
    let store = BoxStore()
    store.replace(with: Box.sample(now: store.now))
    let app = AppState()
    app.tab = .inbox
    return InboxTab()
        .environment(store)
        .environment(app)
        .environment(\.posture, .open)
}
