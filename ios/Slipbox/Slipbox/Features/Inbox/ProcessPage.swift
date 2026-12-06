import SwiftUI
import SlipboxCore

/// Processing a slip into a permanent note: the slip quoted and three numbered steps (handover
/// section 7). The same pieces make one scrolling page in compact width, or two pages in regular width:
/// page A holds the slip and step 2, page B steps 1 and 3 with the new ID and File.
struct ProcessPage: View {
    enum Part { case compact, a, b }

    let part: Part
    let slip: Fleeting
    let file: (ProcessDraft) -> Void
    let discard: (Fleeting) -> Void
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    private var draft: Binding<ProcessDraft> {
        let fid = slip.id
        let app = app
        return Binding { app.processing ?? ProcessDraft(fid: fid) } set: { app.processing = $0 }
    }

    var body: some View {
        let ev = evaluateProcess(draft.wrappedValue, slip: slip, box: store.box)
        switch part {
        case .compact:
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 12) { heading }
                    StepOne(draft: draft, done: ev.step1Done, copied: ev.copied)
                    StepTwo(draft: draft, candidates: ev.candidates, done: ev.step2Done, compactTitle: false)
                    linksStep(ev)
                    ProcessFooter(evaluation: ev, discard: { discard(slip) }, file: { file(draft.wrappedValue) }, showsDiscard: true)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 18)
            }
            .scrollDismissesKeyboard(.interactively)
        case .a:
            VStack(alignment: .leading, spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        heading
                        StepTwo(draft: draft, candidates: ev.candidates, done: ev.step2Done, compactTitle: true)
                            .padding(.top, 6)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 18)
                }
                .scrollDismissesKeyboard(.interactively)
                DiscardButton { discard(slip) }
                    .padding(16)
            }
        case .b:
            VStack(alignment: .leading, spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        StepOne(draft: draft, done: ev.step1Done, copied: ev.copied)
                        linksStep(ev)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 22)
                }
                .scrollDismissesKeyboard(.interactively)
                ProcessFooter(evaluation: ev, discard: { discard(slip) }, file: { file(draft.wrappedValue) }, showsDiscard: false)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 18)
            }
        }
    }

    /// "Processing 2 of 5", the slip quoted, and the source line when the slip came from a literature note.
    @ViewBuilder private var heading: some View {
        let slips = store.box.fleeting
        let position = (slips.firstIndex { $0.id == slip.id } ?? 0) + 1
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("Processing \(position) of \(slips.count)")
                .typeStyle(.sectionLabel)
                .foregroundStyle(.token(.muted))
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Text("\(LocalizedStringResource(stringLiteral: slip.origin)) · \(slipAgeText(slip, now: store.now))")
                .typeStyle(.listID)
                .foregroundStyle(.token(.ink4))
                .lineLimit(1)
        }
        UserText(text: slip.text, style: .processQuote)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(.token(.hl), in: .rect(cornerRadius: 6, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
        if let source = store.source(draft.wrappedValue.source) {
            SourceLine(source: source)
        }
    }

    @ViewBuilder private func linksStep(_ ev: ProcessEvaluation) -> some View {
        if ev.needsLinks {
            StepThree(draft: draft, done: ev.step3Done)
        } else {
            SupportingText("This will be your first permanent note, so there's nothing to link to yet. That's fine.")
        }
    }
}

// MARK: Steps

/// A step's number, filled when its condition is met, beside its title and hint.
private struct StepHeader: View {
    let number: Int
    let done: Bool
    let title: LocalizedStringKey
    let hint: LocalizedStringKey
    var small = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            StepNumber(number: number, done: done)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .typeStyle(small ? .processStepTitleSmall : .stepTitle)
                    .foregroundStyle(.token(.ink))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                SupportingText(hint)
            }
        }
    }
}

private struct StepNumber: View {
    let number: Int
    let done: Bool

    var body: some View {
        ZStack {
            Circle().fill(done ? .token(.ink) : .clear)
            Circle().strokeBorder(.token(.ink), lineWidth: 1.5)
            Text(verbatim: "\(number)")
                .typeStyle(.badge)
                .foregroundStyle(.token(done ? .paper : .ink))
        }
        .frame(width: 28, height: 28)
        .accessibilityElement()
        .accessibilityLabel(done ? Text("Step \(number) of 3, complete") : Text("Step \(number) of 3"))
    }
}

/// The content of a step, indented under its title past the number.
private struct StepBody<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .padding(.leading, 40)
    }
}

/// Step 1: the claim and the explanation, with the inline warning when they copy the slip.
private struct StepOne: View {
    @Binding var draft: ProcessDraft
    let done: Bool
    let copied: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            StepHeader(number: 1, done: done, title: "What's the idea, in your own words?",
                       hint: "Write it for someone who hasn't read the source. One idea per note.")
            StepBody {
                TextField("State it as a claim", text: $draft.title, axis: .vertical)
                    .slipboxField(.processClaim)
                    .environment(\.layoutDirection, FieldDirection.of(draft.title))
                TextField("Explain it. Why is it true? What does it change about what you already know?",
                          text: $draft.body, axis: .vertical)
                    .lineLimit(4...)
                    .slipboxField(.readingBody, invalid: copied)
                    .environment(\.layoutDirection, FieldDirection.of(draft.body))
                if copied {
                    Text("This repeats the slip word for word. Say it differently; that's where the understanding happens.")
                        .typeStyle(.supporting)
                        .foregroundStyle(.token(.accent))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// Step 2: where the note goes in the sequence. Candidates read "after 2a · becomes 2a3".
private struct StepTwo: View {
    @Binding var draft: ProcessDraft
    let candidates: [PlacementCandidate]
    let done: Bool
    let compactTitle: Bool
    @Environment(BoxStore.self) private var store

    var body: some View {
        let byId = store.liveById
        VStack(alignment: .leading, spacing: 8) {
            StepHeader(number: 2, done: done, title: "Which note does this follow?",
                       hint: "File it behind the note it builds on. It takes the next ID in that sequence, permanently.",
                       small: compactTitle)
            StepBody {
                TextField("Search by ID or words…", text: $draft.q)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .slipboxField()
                ForEach(candidates, id: \.parent) { candidate in
                    CandidateCard(candidate: candidate,
                                  title: candidate.isNewLine
                                      ? (byId.isEmpty ? "Your first note" : "Start a new line of thought")
                                      : nil,
                                  noteTitle: byId[candidate.parent].map { trunc($0.title, 56) },
                                  selected: draft.parent == candidate.parent) {
                        draft.parent = candidate.parent
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: draft.parent)
    }
}

private struct CandidateCard: View {
    let candidate: PlacementCandidate
    /// The wording for the new-line row; nil for a note.
    let title: LocalizedStringKey?
    let noteTitle: String?
    let selected: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    // The prototype writes the new-line row as "after —".
                    Text("after \(isolatedID(candidate.isNewLine ? "—" : candidate.parent))")
                    .typeStyle(.listID)
                    .foregroundStyle(.token(.muted))
                    Spacer(minLength: 8)
                    Text("becomes \(isolatedID(candidate.becomes))")
                        .typeStyle(.badge)
                        .foregroundStyle(.token(selected ? .accent : .muted))
                }
                if let title {
                    Text(title).typeStyle(.slip).foregroundStyle(.token(.ink))
                } else if let noteTitle {
                    UserText(text: noteTitle, style: .slip)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background {
                let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
                if selected {
                    shape.fill(.token(.surface)).strokeBorder(.token(.ink), lineWidth: 2)
                } else if candidate.isNewLine {
                    shape.strokeBorder(.token(.rule2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                } else {
                    shape.fill(.token(.surface).opacity(0.5)).strokeBorder(.token(.rule), lineWidth: 1)
                }
            }
            .contentShape(.rect(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Step 3: the linked notes, each with its reason, and a picker to add one.
private struct StepThree: View {
    @Binding var draft: ProcessDraft
    let done: Bool
    @Environment(BoxStore.self) private var store

    var body: some View {
        let byId = store.liveById
        let options = store.liveNotes.filter { note in !draft.links.contains { $0.to == note.id } }
        VStack(alignment: .leading, spacing: 8) {
            StepHeader(number: 3, done: done, title: "What else does it connect to, and why?",
                       hint: "At least one link. A sentence on why it's interesting turns a link into a thought.")
            StepBody {
                ForEach(draft.links, id: \.to) { link in
                    LinkCard(id: link.to, title: byId[link.to].map { trunc($0.title, 50) } ?? "",
                             reason: reason(for: link.to)) {
                        draft.links.removeAll { $0.to == link.to }
                    }
                }
                Menu {
                    ForEach(options) { note in
                        Button {
                            draft.links.append(Link(to: note.id))
                        } label: {
                            Text(verbatim: "\(isolatedID(note.id)) · \(trunc(note.title, 44))")
                        }
                    }
                } label: {
                    HStack {
                        Text("+ Link to a note…")
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.down").accessibilityHidden(true)
                    }
                    .typeStyle(.control)
                    .foregroundStyle(.token(.ink4))
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(.token(.surface).opacity(0.45))
                            .strokeBorder(.token(.ink).opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    }
                    .contentShape(.rect(cornerRadius: 8))
                }
                .disabled(options.isEmpty)
            }
        }
    }

    private func reason(for to: String) -> Binding<String> {
        Binding {
            draft.links.first { $0.to == to }?.reason ?? ""
        } set: { value in
            if let i = draft.links.firstIndex(where: { $0.to == to }) { draft.links[i].reason = value }
        }
    }
}

private struct LinkCard: View {
    let id: String
    let title: String
    @Binding var reason: String
    let remove: () -> Void

    var body: some View {
        let missing = reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                IDText(id, style: .listID, color: .accent)
                UserText(text: title, style: .processLinkTitle)
                Button("Remove link", systemImage: "xmark", action: remove)
                    .labelStyle(.iconOnly)
                    .font(.footnote)
                    .foregroundStyle(.token(.ink3))
                    .frame(minWidth: 44, minHeight: 44)
            }
            TextField("Why is this link interesting?", text: $reason, axis: .vertical)
                .typeStyle(.reason)
                .foregroundStyle(.token(.ink3))
                .environment(\.layoutDirection, FieldDirection.of(reason))
                .frame(minHeight: 32)
        }
        .padding(.leading, 12)
        .padding(.trailing, 2)
        .padding(.bottom, 10)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.token(.surface).opacity(0.58))
                .strokeBorder(missing ? .token(.accent).opacity(0.45) : .token(.surface).opacity(0.75), lineWidth: 1)
        }
    }
}

/// "SRC  Author, Title (2017)": the source a literature note's slip was developed from.
private struct SourceLine: View {
    let source: Source

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: "SRC")
                .typeStyle(.listID)
                .foregroundStyle(.token(.blue))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(.token(.blueBg), in: .rect(cornerRadius: 4, style: .continuous))
                .accessibilityHidden(true)
            Text(verbatim: source.year.isEmpty ? "\(source.author), \(source.title)" : "\(source.author), \(source.title) (\(source.year))")
                .typeStyle(.supporting)
                .foregroundStyle(.token(.ink4))
        }
    }
}

// MARK: Footer

/// The status line, "Discard: not useful" in compact width, and "File as 2a3".
private struct ProcessFooter: View {
    let evaluation: ProcessEvaluation
    let discard: () -> Void
    let file: () -> Void
    let showsDiscard: Bool
    @Environment(AppState.self) private var app
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Rectangle().fill(.token(.ink).opacity(0.08)).frame(height: 1)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    status.frame(maxWidth: .infinity, alignment: .leading)
                    buttons
                }
                VStack(alignment: .leading, spacing: 12) {
                    status
                    HStack(spacing: 12) { buttons }
                }
            }
        }
        .onChange(of: evaluation.status) { _, status in
            AccessibilityNotification.Announcement(String(localized: status.localized)).post()
        }
    }

    private var status: some View {
        Text(evaluation.status.localized)
            .typeStyle(.supporting)
            .foregroundStyle(.token(evaluation.canFile ? .ink1 : .muted))
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var buttons: some View {
        if showsDiscard { DiscardButton(fills: false, action: discard) }
        Button(action: file) {
            Text("File as \(Text(verbatim: isolatedID(evaluation.newId ?? "…")).font(idFont))")
                .lineLimit(1)
                .padding(.horizontal, 4)
                .frame(minHeight: 48)
        }
        .buttonStyle(.slipboxPrimary)
        .disabled(!evaluation.canFile)
        .keyboardShortcut(app.tab == .inbox ? KeyboardShortcut(.return, modifiers: .command) : nil)
    }

    private var idFont: Font {
        Font(TypeStyle.openNoteID.uiFont(for: UIContentSizeCategory(dynamicTypeSize)) as CTFont)
    }
}

/// "Discard: not useful", in the destructive style.
private struct DiscardButton: View {
    var fills = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Discard: not useful")
                .typeStyle(.control)
                .foregroundStyle(.token(.accent))
                .padding(.horizontal, 14)
                .frame(maxWidth: fills ? .infinity : nil, minHeight: 44)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.token(.accent).opacity(0.4), lineWidth: 1)
                }
                .contentShape(.rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

private extension TypeStyle {
    /// The claim field: Newsreader Medium 18.
    static let processClaim = TypeStyle(family: .serif, weight: 500, size: 18, lineHeight: 23, textStyle: .body)
    /// The slip being processed: Newsreader 17.
    static let processQuote = TypeStyle(family: .serif, weight: 400, size: 17, lineHeight: 24, textStyle: .body)
    /// Step titles on the narrower page A.
    static let processStepTitleSmall = TypeStyle(family: .serif, weight: 500, size: 19, lineHeight: 24, textStyle: .title3)
    /// A linked note's title.
    static let processLinkTitle = TypeStyle(family: .serif, weight: 500, size: 15, lineHeight: 20, textStyle: .subheadline)
}
