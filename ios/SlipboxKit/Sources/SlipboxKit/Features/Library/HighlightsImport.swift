import SwiftUI
import PDFKit
import Security
import UniformTypeIdentifiers
import SlipboxCore

// Highlights import (build list item 13). Kindle's exported notebook or My Clippings.txt, Readwise
// (a token kept in the Keychain, never in note data), PDF highlights, or a photo of a paper page.
// You pick which highlights go to the inbox; each book gets one literature note with the pages.
// Highlights already in the box are skipped. Parsing and the import itself are in SlipboxCore
// (Highlights.swift); this file reads files, talks to Readwise and shows the pages.

// MARK: Readwise token (Keychain)

enum ReadwiseToken {
    private static let service = "app.slipbox.readwise"
    private static let account = "token"

    static func read() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecAttrAccount as String: account, kSecReturnData as String: true]
        var out: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ token: String) {
        remove()
        let add: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                  kSecAttrAccount as String: account, kSecValueData as String: Data(token.utf8),
                                  kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        SecItemAdd(add as CFDictionary, nil)
    }

    static func remove() {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecAttrAccount as String: account]
        SecItemDelete(query as CFDictionary)
    }
}

enum HighlightImportError: Error {
    case unreadable, nothingFound, readwiseToken, readwiseNetwork

    var message: LocalizedStringKey {
        switch self {
        case .unreadable: "Slipbox couldn't read that file."
        case .nothingFound: "No highlights in that file. For Kindle, use Export notebook in the Kindle app, or My Clippings.txt from the Kindle itself."
        case .readwiseToken: "Readwise didn't accept that token. Copy it again from readwise.io/access_token."
        case .readwiseNetwork: "Couldn't reach Readwise. Check the connection and try again."
        }
    }
}

enum HighlightReaders {
    /// Kindle: the exported notebook (HTML) or My Clippings.txt.
    static func kindle(_ url: URL) throws -> [HighlightBook] {
        let text = try readText(url)
        let books = text.contains("noteHeading") ? parseKindleNotebook(text) : parseMyClippings(text)
        guard !books.isEmpty else { throw HighlightImportError.nothingFound }
        return books
    }

    /// Highlight annotations of a PDF, with the page's label.
    static func pdf(_ url: URL) throws -> [HighlightBook] {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let doc = PDFDocument(url: url) else { throw HighlightImportError.unreadable }
        var highlights: [Highlight] = []
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            for a in page.annotations where a.type == "Highlight" {
                let text = page.selection(for: a.bounds.insetBy(dx: 0, dy: a.bounds.height * 0.1))?.string ?? ""
                let clean = text.replacing(/-\s*\n\s*/, with: "").replacing(/\s+/, with: " ").trimmingCharacters(in: .whitespaces)
                guard !clean.isEmpty else { continue }
                highlights.append(Highlight(text: clean, page: page.label ?? "\(i + 1)", note: a.contents ?? ""))
            }
        }
        let attrs = doc.documentAttributes ?? [:]
        let title = (attrs[PDFDocumentAttribute.titleAttribute] as? String).flatMap { jsTrim($0).isEmpty ? nil : $0 }
            ?? url.deletingPathExtension().lastPathComponent
        let book = HighlightBook(title: title, author: attrs[PDFDocumentAttribute.authorAttribute] as? String ?? "",
                                 origin: "PDF", highlights: highlights)
        guard !highlights.isEmpty else { throw HighlightImportError.nothingFound }
        return [book]
    }

    /// Every page of Readwise's export.
    static func readwise(token: String) async throws -> [HighlightBook] {
        var books: [HighlightBook] = []
        var cursor: String?
        repeat {
            var parts = URLComponents(string: "https://readwise.io/api/v2/export/")!
            if let cursor { parts.queryItems = [URLQueryItem(name: "pageCursor", value: cursor)] }
            var request = URLRequest(url: parts.url!)
            request.setValue("Token \(token)", forHTTPHeaderField: "Authorization")
            let data: Data, response: URLResponse
            do { (data, response) = try await URLSession.shared.data(for: request) } catch { throw HighlightImportError.readwiseNetwork }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 401 || status == 403 { throw HighlightImportError.readwiseToken }
            guard status == 200, let page = try? parseReadwiseExport(data) else { throw HighlightImportError.readwiseNetwork }
            books += page.books
            cursor = page.next
        } while cursor != nil
        return books
    }

    private static func readText(_ url: URL) throws -> String {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { throw HighlightImportError.unreadable }
        if let s = String(data: data, encoding: .utf8) { return s }
        if let s = String(data: data, encoding: .utf16) { return s }
        throw HighlightImportError.unreadable
    }
}

/// The system's document picker, handing back a copy of the file.
struct DocumentPicker: UIViewControllerRepresentable {
    let types: [UTType]
    let pick: (URL) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(pick: pick) }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let pick: (URL) -> Void
        init(pick: @escaping (URL) -> Void) { self.pick = pick }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let url = urls.first { pick(url) }
        }
    }
}

// MARK: The flow

struct HighlightsImportFlow: View {
    @Environment(BoxStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.posture) private var posture

    @State private var books: [HighlightBook] = []
    @State private var picks: [String: Set<String>] = [:]
    @State private var selected: String?
    @State private var importing: UTType?
    @State private var pickingFile = false
    @State private var error: HighlightImportError?
    @State private var working = false
    @State private var photographing = false
    @State private var origin = ""

    var body: some View {
        NavigationStack {
            Group {
                if books.isEmpty {
                    if posture.isRegular {
                        TwoPage {
                            sources
                        } pageB: {
                            EmptyStateText("Pick where your highlights are. You choose which ones become inbox slips before anything is added.")
                                .multilineTextAlignment(.center)
                                .padding(32)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    } else {
                        sources
                    }
                } else if posture.isRegular {
                    TwoPage {
                        bookList
                    } pageB: {
                        if let book = current { BookHighlights(book: book, picks: binding(book), sendCount: sendCount, send: send) }
                    }
                } else {
                    bookList
                        .navigationDestination(item: $selected) { id in
                            if let book = books.first(where: { $0.id == id }) {
                                BookHighlights(book: book, picks: binding(book), sendCount: sendCount, send: send)
                            }
                        }
                }
            }
            .background { Backdrop() }
            .navigationTitle(Text("Bring in highlights"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() }.barInk() }
                if !books.isEmpty {
                    ToolbarItem(placement: .navigation) {
                        Button("Other sources", systemImage: "chevron.backward") { books = []; picks = [:]; selected = nil }
                            .barInk()
                    }
                }
            }
            .overlay {
                if working {
                    ProgressView("Reading highlights…")
                        .padding(24)
                        .background(.token(.paper), in: .rect(cornerRadius: 16))
                }
            }
            .alert(isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Alert(title: Text("Nothing imported"), message: error.map { Text($0.message) }, dismissButton: .default(Text("OK")))
            }
            .fullScreenCover(isPresented: $photographing) { PagePhotoFlow() }
            #if DEBUG
            // Simulator checks: -SlipboxHighlights <path> reads a file as if picked (the Files picker can't be driven).
            .onAppear {
                let args = ProcessInfo.processInfo.arguments
                if let i = args.firstIndex(of: "-SlipboxHighlights"), args.indices.contains(i + 1) {
                    let url = URL(fileURLWithPath: args[i + 1])
                    load { url.pathExtension == "pdf" ? try HighlightReaders.pdf(url) : try HighlightReaders.kindle(url) }
                }
            }
            #endif
            // The system document picker, handing back a copy of the file (no security-scoped access to manage).
            .sheet(isPresented: $pickingFile) {
                let kind = importing
                DocumentPicker(types: kind == .pdf ? [.pdf] : [.text]) { url in
                    load { kind == .pdf ? try HighlightReaders.pdf(url) : try HighlightReaders.kindle(url) }
                }
                .ignoresSafeArea()
            }
        }
    }

    // MARK: Sources

    private var sources: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SupportingText("They land in your inbox as slips. Nothing becomes a permanent note until you write it.")
                SourceRow(symbol: "book.closed", title: "Kindle", detail: "Kindle app › Export notebook, or My Clippings file") {
                    importing = .html; pickingFile = true
                }
                ReadwiseRow { token in
                    working = true
                    Task {
                        do { show(try await HighlightReaders.readwise(token: token)) } catch let e as HighlightImportError { error = e } catch { self.error = .readwiseNetwork }
                        working = false
                    }
                }
                SourceRow(symbol: "doc.richtext", title: "PDF", detail: "Its highlights, with page numbers") { importing = .pdf; pickingFile = true }
                SourceRow(symbol: "doc.text.viewfinder", title: "Paper book", detail: "Photo of a page") { photographing = true }
                SupportingText("Already imported highlights are skipped.")
            }
            .padding(20)
        }
    }

    // MARK: Books

    private var current: HighlightBook? { books.first { $0.id == selected } ?? books.first }

    private var bookList: some View {
        let known = store.box.knownQuotes
        let total = books.reduce(0) { $0 + newCount($1, known) }
        return List(selection: posture.isRegular ? Binding(get: { current?.id }, set: { selected = $0 }) : $selected) {
            Section {
                ForEach(books) { book in
                    let fresh = newCount(book, known)
                    VStack(alignment: .leading, spacing: 3) {
                        UserText(text: book.title, style: .controlStrong)
                        (Text(verbatim: (book.author.isEmpty ? book.origin : book.author) + " · ") + Text("\(book.highlights.count) highlights"))
                            .typeStyle(.supporting).foregroundStyle(.token(.ink4))
                        Group { if fresh == 0 { Text("Up to date") } else { Text("\(fresh) new") } }
                            .typeStyle(.listID)
                            .foregroundStyle(.token(fresh == 0 ? .muted : .accent))
                    }
                    .padding(.vertical, 4)
                    .tag(book.id)
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("\(books.count) books") + Text(verbatim: " · ") + Text("\(total) new")
            } footer: {
                Text("From \(origin)")
            }
        }
        .scrollContentBackground(.hidden)
    }

    private func newCount(_ book: HighlightBook, _ known: Set<String>) -> Int {
        book.highlights.filter { !store.box.hasHighlight($0, known: known) }.count
    }

    private func binding(_ book: HighlightBook) -> Binding<Set<String>> {
        Binding(get: { picks[book.id] ?? [] }, set: { picks[book.id] = $0 })
    }

    private var sendCount: Int { picks.values.reduce(0) { $0 + $1.count } }

    private func load(_ read: () throws -> [HighlightBook]) {
        do { show(try read()) } catch let e as HighlightImportError { error = e } catch { self.error = .unreadable }
    }

    /// Shows the books, with every new highlight picked.
    private func show(_ found: [HighlightBook]) {
        guard !found.isEmpty else { error = .nothingFound; return }
        let known = store.box.knownQuotes
        books = found
        origin = Array(Set(found.map(\.origin))).sorted().joined(separator: ", ")
        picks = Dictionary(uniqueKeysWithValues: found.map { b in
            (b.id, Set(b.highlights.filter { !store.box.hasHighlight($0, known: known) }.map(\.id)))
        })
        selected = posture.isRegular ? found.first?.id : nil
    }

    private func send() {
        var sent = 0
        store.update { box in
            for book in books {
                let chosen = book.highlights.filter { picks[book.id]?.contains($0.id) == true }
                sent += box.importHighlights(book, picked: chosen, now: systemClock() + Millis(sent * 10))
            }
        }
        store.showToast("Sent \(sent) highlights to your inbox.")
        dismiss()
    }
}

private struct SourceRow: View {
    let symbol: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 22))
                    .foregroundStyle(.token(.accent))
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).typeStyle(.controlStrong).foregroundStyle(.token(.ink))
                    Text(detail).typeStyle(.supporting).foregroundStyle(.token(.ink4))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward").foregroundStyle(.token(.muted)).accessibilityHidden(true)
            }
            .padding(14)
            .frame(minHeight: 64)
            .background(.token(.surface).opacity(0.7), in: .rect(cornerRadius: 14, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// Readwise: paste the token once (kept in the Keychain), then Sync.
private struct ReadwiseRow: View {
    let sync: (String) -> Void
    @State private var saved = ReadwiseToken.read() != nil
    @State private var token = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Image(systemName: "highlighter")
                    .font(.system(size: 22))
                    .foregroundStyle(.token(.accent))
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Readwise").typeStyle(.controlStrong).foregroundStyle(.token(.ink))
                    Group { if saved { Text("Token saved on this iPhone") } else { Text("Paste your access token once") } }
                        .typeStyle(.supporting).foregroundStyle(.token(.ink4))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            if saved {
                HStack(spacing: 8) {
                    Button("Sync from Readwise") { if let t = ReadwiseToken.read() { sync(t) } }
                        .buttonStyle(.slipboxPrimary)
                        .fixedSize()
                    Button("Forget token") { ReadwiseToken.remove(); saved = false }
                        .buttonStyle(.slipboxGhost)
                }
            } else {
                SecureField("Access token", text: $token, prompt: Placeholder("Access token"))
                    .textContentType(.password)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .slipboxField()
                HStack(spacing: 8) {
                    Button("Save and sync") {
                        let t = jsTrim(token)
                        ReadwiseToken.save(t)
                        token = ""
                        saved = true
                        sync(t)
                    }
                    .buttonStyle(.slipboxPrimary)
                    .fixedSize()
                    .disabled(jsTrim(token).isEmpty)
                    Link("Get your token", destination: URL(string: "https://readwise.io/access_token")!)
                        .typeStyle(.control)
                        .foregroundStyle(.token(.accent))
                        .frame(minHeight: 44)
                }
            }
        }
        .padding(14)
        .background(.token(.surface).opacity(0.7), in: .rect(cornerRadius: 14, style: .continuous))
    }
}

// MARK: One book's highlights

private struct BookHighlights: View {
    let book: HighlightBook
    @Binding var picks: Set<String>
    let sendCount: Int
    let send: () -> Void
    @Environment(BoxStore.self) private var store
    @State private var showAll = false

    var body: some View {
        let known = store.box.knownQuotes
        let fresh = book.highlights.filter { !store.box.hasHighlight($0, known: known) }
        let shown = showAll ? book.highlights : fresh
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    UserText(text: book.title, style: .bookTitle)
                        .accessibilityAddTraits(.isHeader)
                    Group {
                        let had = book.highlights.count - fresh.count
                        if had > 0 { Text("\(fresh.count) new · \(had) already in your box") } else { Text("\(fresh.count) new") }
                    }
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.ink4))
                    Picker("Show highlights", selection: $showAll) {
                        Text("New · \(fresh.count)").tag(false)
                        Text("All · \(book.highlights.count)").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                    if shown.isEmpty {
                        EmptyStateText("Every highlight from this book is already in your box.")
                    }
                    ForEach(shown) { h in
                        HighlightRow(highlight: h, inBox: !fresh.contains(h), kept: picks.contains(h.id)) {
                            if picks.contains(h.id) { picks.remove(h.id) } else { picks.insert(h.id) }
                        }
                    }
                    SupportingText("One literature note per book keeps the source and page.")
                        .padding(.top, 4)
                }
                .padding(20)
            }
            HStack(spacing: 10) {
                Button(sendCount == 1 ? "Send 1 to inbox" : "Send \(sendCount) to inbox", action: send)
                    .buttonStyle(.slipboxPrimary)
                    .disabled(sendCount == 0)
                Button("Skip all") { picks = [] }
                    .buttonStyle(.slipboxGhost)
                    .disabled(picks.isEmpty)
                    .accessibilityHint(Text("Leaves every highlight from this book out."))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.token(.paper).opacity(0.9))
        }
    }
}

private struct HighlightRow: View {
    let highlight: Highlight
    let inBox: Bool
    let kept: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: inBox ? "checkmark.circle" : kept ? "checkmark.square.fill" : "square")
                    .font(.system(size: 22))
                    .foregroundStyle(.token(inBox ? .muted : kept ? .accent : .ink4))
                    .frame(width: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    UserText(text: "“\(highlight.text)”", style: .reason, color: inBox ? .muted : .ink)
                    HStack(spacing: 8) {
                        if !highlight.page.isEmpty { Text("p. \(highlight.page)") }
                        if inBox { Text("In your box") }
                    }
                    .typeStyle(.listID)
                    .foregroundStyle(.token(.muted))
                    if !jsTrim(highlight.note).isEmpty {
                        Text("Your note: \(highlight.note)")
                            .typeStyle(.supporting)
                            .foregroundStyle(.token(.ink4))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .background(.token(.surface).opacity(kept ? 0.85 : 0.5), in: .rect(cornerRadius: 12, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(inBox)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(highlight.page.isEmpty ? Text(verbatim: highlight.text)
                            : Text(verbatim: highlight.text) + Text(verbatim: ", ") + Text("p. \(highlight.page)"))
        .accessibilityValue(inBox ? Text("Already in your box") : kept ? Text("Kept") : Text("Left out"))
        .accessibilityHint(inBox ? Text("") : Text("Keep it to send it to the inbox."))
        .accessibilityAddTraits(kept ? [.isSelected, .isToggle] : [.isToggle])
    }
}
