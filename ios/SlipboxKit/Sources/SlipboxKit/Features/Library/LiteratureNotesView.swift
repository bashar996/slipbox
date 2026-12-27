import SwiftUI
import SlipboxCore

/// Literature notes (handover sections 5 and 7; prototype `vLit`): a composer while reading, then the
/// saved notes grouped by source, each with "Develop". The draft lives in `app.litSource`,
/// `app.litText` and `app.litPage` so it survives leaving the tab and the app going away.
struct LiteratureNotesView: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture
    @State private var importingHighlights = false

    var body: some View {
        let sources = store.box.sources
        let lit = store.box.lit
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    LibraryHeader(title: "Literature notes",
                                  intro: "Short, selective, in your own words, with the page. They stay with their source. The thinking happens when you develop them into permanent notes.")
                    Button("Bring in highlights…", systemImage: "square.and.arrow.down") { importingHighlights = true }
                        .buttonStyle(LibraryLinkStyle(style: .controlStrong, color: .accent))
                        .accessibilityHint(Text("From Kindle, Readwise or a PDF, into the inbox."))
                    if sources.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            EmptyStateText("Literature notes belong to a source.")
                            Button("Add what you're reading first →") { app.librarySection = .sources }
                                .buttonStyle(LibraryLinkStyle(style: .controlStrong, color: .accent))
                        }
                    } else {
                        LitComposer().id("composer")
                    }

                    ForEach(sources.filter { s in lit.contains { $0.src == s.id } }) { source in
                        group(source, notes: lit.filter { $0.src == source.id }) {
                            app.litSource = source.id
                            withAnimation { proxy.scrollTo("composer", anchor: .top) }
                        }
                    }

                    if lit.isEmpty {
                        EmptyStateText("No literature notes yet.")
                    }
                    let orphans = lit.filter { l in !sources.contains { $0.id == l.src } }.count
                    if orphans > 0 {
                        SupportingText("\(orphans) literature notes belong to a deleted source.")
                    }
                }
                .libraryPagePadding(posture.isRegular)
            }
        }
        .fullScreenCover(isPresented: $importingHighlights) { HighlightsImportFlow() }
    }

    private func group(_ source: Source, notes: [LitNote], add: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    UserText(text: source.title, style: .bookTitle)
                    UserText(text: jsTrim(source.year).isEmpty ? source.author : "\(source.author) · \(source.year)", style: .supporting, color: .ink4)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Button("+ Note", action: add)
                    .buttonStyle(.slipboxGhost)
                    .accessibilityLabel(Text("+ Note"))
            }
            .padding(.bottom, 8)
            .overlay(alignment: .bottom) { Rectangle().fill(.token(.rule)).frame(height: 1) }

            ForEach(notes) { note in
                LitRow(note: note)
            }
        }
        .riseIn()
    }
}

/// One saved literature note: its ID, text and page, and "Develop →".
private struct LitRow: View {
    let note: LitNote
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            IDText(note.id, color: .blue)
                .frame(minWidth: 40, alignment: .leading)
            (Text(verbatim: note.text)
             + Text(verbatim: note.page.isEmpty ? "" : "  p. \(note.page)").font(.custom("HankenGrotesk-Regular", size: 11, relativeTo: .caption2).weight(.semibold).monospacedDigit()).foregroundStyle(.token(.muted)))
                .typeStyle(.libraryText)
                .foregroundStyle(.token(.ink))
                .environment(\.layoutDirection, note.text.isRightToLeft ? .rightToLeft : .leftToRight)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Button("Develop →") { develop() }
                .buttonStyle(LibraryLinkStyle(style: .controlStrong, color: .accent))
                .accessibilityLabel(Text("Develop \(note.id)"))
        }
        .padding(.vertical, 2)
    }

    /// A slip "From L-21: …" goes to the inbox and opens in processing with the source pre-filled.
    private func develop() {
        guard let draft = store.developLitNote(note.id) else { return }
        app.processing = draft
        app.tab = .inbox
    }
}

/// The composer "While reading": source, text, page, the "n / 280" counter and the first warning.
private struct LitComposer: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @State private var photographing = false

    var body: some View {
        @Bindable var app = app
        let eval = evaluateLitDraft(source: app.litSource, text: app.litText, page: app.litPage)
        FormCard(fill: .blueBg, border: .blue) {
            HStack(spacing: 10) {
                Text("While reading")
                    .typeStyle(.sectionLabel)
                    .foregroundStyle(.token(.blue))
                Picker(selection: $app.litSource) {
                    Text("Choose a source…").tag("")
                    ForEach(store.box.sources) { s in
                        Text(verbatim: "\(s.author) — \(trunc(s.title, 38))").tag(s.id)
                    }
                } label: {
                    Text("Choose a source…")
                }
                .pickerStyle(.menu)
                .tint(.token(.ink))
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: 44)
                // Item 10: quote straight from the page, with its number.
                Button { photographing = true } label: {
                    Label("Photo of a page", systemImage: "doc.text.viewfinder")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 19))
                        .frame(minWidth: 44, minHeight: 44)
                }
                .tint(.token(.blue))
                .accessibilityLabel(Text("Photo of a page"))
                .accessibilityHint(Text("Quote lines from a photo of the page you're reading."))
            }
            .fullScreenCover(isPresented: $photographing) { PagePhotoFlow() }

            TextField("What does the author say, in your words? Two or three sentences.", text: $app.litText, prompt: Placeholder("What does the author say, in your words? Two or three sentences."), axis: .vertical)
                .lineLimit(3...12)
                .slipboxField(.libraryText)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { pageAndCounter(eval); Spacer(); save(eval) }
                VStack(alignment: .leading, spacing: 10) { pageAndCounter(eval); save(eval) }
            }

            if let warning = eval.warning {
                Text(warning.localized)
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(warning == .noPage ? .ink4 : .accent))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func pageAndCounter(_ eval: LitDraftEvaluation) -> some View {
        @Bindable var app = app
        return HStack(spacing: 10) {
            TextField("Page", text: $app.litPage, prompt: Placeholder("Page"))
                .frame(width: 64)
                .slipboxField()
            Text("\(eval.length) / 280")
                .typeStyle(.listID)
                .foregroundStyle(.token(eval.counterIsAccent ? .accent : .muted))
        }
    }

    private func save(_ eval: LitDraftEvaluation) -> some View {
        Button("Save literature note") {
            if store.saveLitNote(source: app.litSource, text: app.litText, page: app.litPage) != nil {
                app.litText = ""
                app.litPage = ""
            }
        }
        .buttonStyle(.slipboxPrimary)
        .disabled(!eval.canSave)
    }
}
