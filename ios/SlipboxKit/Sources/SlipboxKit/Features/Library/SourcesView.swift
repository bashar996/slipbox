import SwiftUI
import SlipboxCore

/// Sources (handover sections 5 and 7; prototype `vMisc`): an add form with inline errors, then a row
/// per source reading "Author · 2017 · 3 lit · 2 cited". Tapping a row opens Literature notes with that
/// source chosen. Swipe to remove, after a confirmation that states both counts.
///
/// Each source can carry an optional web link. It shows under the row as its site's name and opens in
/// the browser. Add, change or remove it from the row's long-press menu or a swipe from the leading edge.
struct SourcesView: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture

    @State private var title = ""
    @State private var author = ""
    @State private var year = ""
    @State private var kind = "Book"
    @State private var link = ""
    @State private var error: SourceError?
    @State private var removing: Source?
    /// The source whose link is being edited, and the text in the dialog's field.
    @State private var editingLink: Source?
    @State private var linkDraft = ""
    @State private var linkRefused = false
    @State private var refusedSource: Source?

    var body: some View {
        List {
            Group {
                LibraryHeader(title: "Sources", intro: "Your reference manager. Every literature note and permanent note can point back here.")
                    .padding(.bottom, 4)
                form
                if store.box.sources.isEmpty {
                    EmptyStateText("No sources yet. Add the book or paper you're reading.")
                }
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            ForEach(store.box.sources) { source in
                row(source)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Remove source", systemImage: "trash") { removing = source }
                            .tint(.token(.accent))
                    }
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        Button(source.url == nil ? "Add link" : "Edit link", systemImage: "link") { editLink(source) }
                            .tint(.token(.blue))
                    }
                    .contextMenu {
                        Button(source.url == nil ? "Add link" : "Edit link", systemImage: "link") { editLink(source) }
                        if source.url != nil {
                            Button("Remove link", systemImage: "link.badge.minus") { _ = store.setSourceLink(source.id, "") }
                        }
                        Button("Remove source", systemImage: "trash", role: .destructive) { removing = source }
                    }
            }
            .listRowSeparatorTint(.token(.rule))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .onChange(of: [title, author, year, link]) { error = nil }
        .contentMargins(.horizontal, posture.isRegular ? 12 : 2, for: .scrollContent)
        .confirmationDialog(removeTitle, isPresented: removingBinding, titleVisibility: .visible, presenting: removing) { source in
            Button("Remove source", role: .destructive) { store.removeSource(source.id) }
        } message: { source in
            Text(removeMessage(source))
        }
        .alert(editingLink?.url == nil ? "Add link" : "Edit link", isPresented: editingLinkBinding, presenting: editingLink) { source in
            TextField("Link", text: $linkDraft, prompt: Placeholder("Link"))
                .keyboardType(.URL)
                .textContentType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Save") { saveLink(source) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Paste a web address or a DOI. Leave it empty to remove the link.")
        }
        .alert("That doesn't look like a web address.", isPresented: $linkRefused) {
            Button("Try again") { if let s = refusedSource { editLink(s, keeping: true) } }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var form: some View {
        FormCard {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { titleField; authorField }
                VStack(spacing: 8) { titleField; authorField }
            }
            HStack(spacing: 8) {
                TextField("Year", text: $year, prompt: Placeholder("Year"))
                    .keyboardType(.numberPad)
                    .frame(width: 76)
                    .slipboxField(invalid: error == .badYear)
                Picker("Kind", selection: $kind) {
                    ForEach(Source.kinds, id: \.self) { k in Text(localizedKind(k)).tag(k) }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(.token(.ink))
                .frame(minHeight: 44)
                Spacer(minLength: 0)
                Button("Add source", action: add)
                    .buttonStyle(.slipboxPrimary)
                    .fixedSize()
            }
            linkField
            if let error {
                FieldError(text: error.localized)
            }
        }
        .padding(.bottom, 6)
    }

    private var titleField: some View {
        TextField("Title", text: $title, prompt: Placeholder("Title"))
            .slipboxField(invalid: error == .needsTitle || error == .duplicate)
            .submitLabel(.next)
    }

    private var linkField: some View {
        TextField("Link (optional)", text: $link, prompt: Placeholder("Link (optional)"))
            .keyboardType(.URL)
            .textContentType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .onSubmit(add)
            .slipboxField(invalid: error == .badLink)
    }

    private var authorField: some View {
        TextField("Author", text: $author, prompt: Placeholder("Author"))
            .slipboxField(invalid: error == .duplicate)
    }

    private func row(_ source: Source) -> some View {
        let (lc, cc) = store.box.sourceImpact(source.id)
        let url = source.url.flatMap(URL.init(string:))
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                app.litSource = source.id
                app.librarySection = .lit
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: source.title)
                            .typeStyle(.sourceTitle)
                            .foregroundStyle(.token(.ink))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(localizedKind(source.kind))
                            .typeStyle(.sectionLabel)
                            .foregroundStyle(.token(.muted))
                    }
                    Group {
                        if source.year.isEmpty {
                            Text("\(source.author) · n.d. · \(lc) lit · \(cc) cited")
                        } else {
                            Text("\(source.author) · \(source.year) · \(lc) lit · \(cc) cited")
                        }
                    }
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.ink4))
                }
                .padding(.top, 8)
                .padding(.bottom, url == nil ? 8 : 2)
                .frame(maxWidth: .infinity, minHeight: url == nil ? 44 : 34, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            if let url {
                // A separate button from the row, so it opens the browser instead of the literature notes.
                Link(destination: url) {
                    Label(sourceLinkLabel(url.absoluteString), systemImage: "arrow.up.right.square")
                        .labelStyle(.titleAndIcon)
                        .typeStyle(.supporting)
                        .foregroundStyle(.token(.blue))
                        .lineLimit(1)
                        .frame(minHeight: 32)
                        .contentShape(.rect)
                }
                .buttonStyle(.borderless)
                .padding(.bottom, 4)
                .accessibilityLabel(Text("Open link, \(sourceLinkLabel(url.absoluteString))"))
            }
        }
        .listRowBackground(Color.clear)
    }

    private func add() {
        error = store.addSource(title: title, author: author, year: year, kind: kind, link: link)
        if error == nil { title = ""; author = ""; year = ""; kind = "Book"; link = "" }
    }

    // MARK: Link

    private func editLink(_ source: Source, keeping: Bool = false) {
        if !keeping { linkDraft = source.url ?? "" }
        editingLink = source
    }

    private func saveLink(_ source: Source) {
        if store.setSourceLink(source.id, linkDraft) != nil {
            refusedSource = source
            // The edit alert is closing; show the explanation once it has gone.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                linkRefused = true
            }
        }
    }

    private var editingLinkBinding: Binding<Bool> {
        Binding { editingLink != nil } set: { if !$0 { editingLink = nil } }
    }

    // MARK: Removing

    private var removingBinding: Binding<Bool> {
        Binding { removing != nil } set: { if !$0 { removing = nil } }
    }

    private var removeTitle: Text {
        Text("Remove \"\(trunc(removing?.title ?? "", 40))\"?")
    }

    private func removeMessage(_ source: Source) -> LocalizedStringResource {
        let (lc, cc) = store.box.sourceImpact(source.id)
        if lc == 0 && cc == 0 { return "Nothing references this source yet." }
        return "\(lc) literature notes will be deleted with it. \(cc) permanent notes keep their text but lose the citation."
    }
}
