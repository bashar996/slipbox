import SwiftUI
import SlipboxCore

/// Sources (handover sections 5 and 7; prototype `vMisc`): an add form with inline errors, then a row
/// per source reading "Author · 2017 · 3 lit · 2 cited". Tapping a row opens Literature notes with that
/// source chosen. Swipe to remove, after a confirmation that states both counts.
struct SourcesView: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture

    @State private var title = ""
    @State private var author = ""
    @State private var year = ""
    @State private var kind = "Book"
    @State private var error: SourceError?
    @State private var removing: Source?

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
            }
            .listRowSeparatorTint(.token(.rule))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .onChange(of: [title, author, year]) { error = nil }
        .contentMargins(.horizontal, posture.isRegular ? 12 : 2, for: .scrollContent)
        .confirmationDialog(removeTitle, isPresented: removingBinding, titleVisibility: .visible, presenting: removing) { source in
            Button("Remove source", role: .destructive) { store.removeSource(source.id) }
        } message: { source in
            Text(removeMessage(source))
        }
    }

    private var form: some View {
        FormCard {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { titleField; authorField }
                VStack(spacing: 8) { titleField; authorField }
            }
            HStack(spacing: 8) {
                TextField("Year", text: $year)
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
            if let error {
                FieldError(text: error.localized)
            }
        }
        .padding(.bottom, 6)
    }

    private var titleField: some View {
        TextField("Title", text: $title)
            .slipboxField(invalid: error == .needsTitle || error == .duplicate)
            .submitLabel(.next)
    }

    private var authorField: some View {
        TextField("Author", text: $author)
            .slipboxField(invalid: error == .duplicate)
    }

    private func row(_ source: Source) -> some View {
        let (lc, cc) = store.box.sourceImpact(source.id)
        return Button {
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
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
    }

    private func add() {
        error = store.addSource(title: title, author: author, year: year, kind: kind)
        if error == nil { title = ""; author = ""; year = ""; kind = "Book" }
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
