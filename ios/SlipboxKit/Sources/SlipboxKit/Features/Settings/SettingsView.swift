import SwiftUI
import UIKit
import UniformTypeIdentifiers
import SlipboxCore

/// Settings and data (handover section 10, prototype settings sheet and `vOverlays`): language,
/// appearance, method coaching, and the user's data (backup, Markdown export, import, delete all).
/// "Account & sync" comes first when the build has Firebase settings (`AccountSection`).
struct SettingsView: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(FirebaseSync.self) private var sync
    @Environment(\.openURL) private var openURL
    @AppStorage(Preferences.appearanceKey) private var appearance: Appearance = .system
    @AppStorage(Preferences.coachingKey) private var coaching: CoachingLevel = .strong

    @State private var backup: BackupDocument?
    @State private var exportingBackup = false
    @State private var markdown: MarkdownDocument?
    @State private var exportingMarkdown = false
    @State private var importing = false
    @State private var importError: LocalizedStringResource?
    @State private var pendingImport: PendingImport?
    @State private var confirmingDelete = false
    @State private var typedConfirmation = ""

    /// A validated backup waiting for the user to confirm the replacement.
    private struct PendingImport: Identifiable {
        let id = UUID()
        var box: Box
        var fileName: String
    }

    var body: some View {
        NavigationStack {
            Form {
                AccountSection()
                languageSection
                appearanceSection
                coachingSection
                dataSection
                #if DEBUG
                Section {
                    Button("Load sample box") { loadSample() }
                        .typeStyle(.control)
                        .foregroundStyle(.token(.ink))
                } header: {
                    header("Debug")
                }
                #endif
            }
            .scrollContentBackground(.hidden)
            .background { Backdrop() }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { app.settingsPresented = false }
                        .barInk()
                        .keyboardShortcut(.cancelAction)
                }
            }
            .fileExporter(isPresented: $exportingBackup, document: backup, contentType: .json,
                          defaultFilename: backupFileName(on: .now)) { result in
                if case .success = result { store.showToast("Backup downloaded.") }
            }
            .alert("Replace your slip-box?", isPresented: isPresenting($pendingImport), presenting: pendingImport) { pending in
                Button("Replace", role: .destructive) { apply(pending) }
                Button("Cancel", role: .cancel) {}
            } message: { pending in
                let notes = pending.box.liveNotes.count, slips = pending.box.fleeting.count, sources = pending.box.sources.count
                Text("This replaces everything with \(notes) notes, \(slips) slips and \(sources) sources from \(pending.fileName). Download a backup first if you're unsure.")
            }
            .alert("Delete every note?", isPresented: $confirmingDelete) {
                TextField("Type delete to confirm", text: $typedConfirmation, prompt: Placeholder("Type delete to confirm"))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Delete everything", role: .destructive) { deleteAll() }
                    .disabled(!deleteConfirmed)
                Button("Cancel", role: .cancel) {}
            } message: {
                if sync.account != nil {
                    Text("This clears notes, slips, sources, literature notes, index and projects on every device signed in to this account. It can't be undone. Download a backup first.")
                } else {
                    Text("This clears notes, slips, sources, literature notes, index and projects. It can't be undone. Download a backup first.")
                }
            }
        }
        .fileExporter(isPresented: $exportingMarkdown, document: markdown,
                      contentType: MarkdownDocument.readableContentTypes[0], defaultFilename: "slipbox.md") { result in
            if case .success = result { store.showToast("Markdown downloaded.") }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { readImport($0) }
        .overlay { ToastOverlay() }
    }

    // MARK: Groups

    private var languageSection: some View {
        Section {
            LabeledContent {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .typeStyle(.control)
                .foregroundStyle(.token(.accent))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
                .buttonStyle(.borderless)
            } label: {
                // Language names are shown in their own script, as in the prototype.
                Text(verbatim: currentLanguageIsArabic ? "العربية" : "English")
                    .typeStyle(.controlStrong)
                    .foregroundStyle(.token(.ink))
            }
            .accessibilityElement(children: .contain)
        } header: {
            header("Language")
        } footer: {
            Text("Choose the language in Settings. Slipbox opens in it next time.")
                .typeStyle(.supporting)
                .foregroundStyle(.token(.ink4))
        }
    }

    private var appearanceSection: some View {
        Section {
            Picker("Appearance", selection: $appearance) {
                Text("System").tag(Appearance.system)
                Text("Light").tag(Appearance.light)
                Text("Dark").tag(Appearance.dark)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        } header: {
            header("Appearance")
        }
    }

    private var coachingSection: some View {
        Section {
            Picker("Method coaching", selection: $coaching) {
                coachingRow("Strong", "Checklist and a question on every note").tag(CoachingLevel.strong)
                coachingRow("Light", "Checklist only").tag(CoachingLevel.light)
                coachingRow("Off", "Just the tools").tag(CoachingLevel.off)
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } header: {
            header("Method coaching")
        }
    }

    private func coachingRow(_ label: LocalizedStringResource, _ sub: LocalizedStringResource) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .typeStyle(.controlStrong)
                .foregroundStyle(.token(.ink))
            Text(sub)
                .typeStyle(.supporting)
                .foregroundStyle(.token(.muted))
        }
        .frame(minHeight: 44, alignment: .leading)
    }

    private var dataSection: some View {
        Section {
            let box = store.box
            let notes = store.liveNotes.count, inbox = box.fleeting.count, sources = box.sources.count, lit = box.lit.count
            Text("\(notes) notes · \(inbox) in inbox · \(sources) sources · \(lit) literature notes")
                .typeStyle(.supporting)
                .foregroundStyle(.token(.ink4))
            Group {
                if sync.account != nil {
                    Text("Your notes are saved on this iPhone and sync to your account while you're signed in.")
                } else {
                    Text("Your notes are saved on this iPhone.")
                }
            }
            .typeStyle(.supporting)
            .foregroundStyle(.token(.ink4))
            Button("Download backup (.json)") {
                backup = BackupDocument(box: store.box)
                exportingBackup = true
            }
            .typeStyle(.control)
            .foregroundStyle(.token(.ink))
            Button("Export as Markdown") {
                markdown = MarkdownDocument(text: boxMarkdown(store.box))
                exportingMarkdown = true
            }
            .typeStyle(.control)
            .foregroundStyle(.token(.ink))
            Button("Import backup…") {
                importError = nil
                importing = true
            }
            .typeStyle(.control)
            .foregroundStyle(.token(.ink))
            if let importError {
                Label {
                    Text(importError)
                } icon: {
                    Image(systemName: "exclamationmark.circle")
                }
                .typeStyle(.supporting)
                .foregroundStyle(.token(.accent))
            }
            Button("Delete all notes", role: .destructive) {
                typedConfirmation = ""
                confirmingDelete = true
            }
            .typeStyle(.controlStrong)
            .foregroundStyle(.token(.accent))
        } header: {
            header("Your data")
        }
    }

    private func header(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .typeStyle(.sectionLabel)
            .foregroundStyle(.token(.muted))
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: Actions

    private var currentLanguageIsArabic: Bool {
        (Bundle.main.preferredLocalizations.first ?? "en").hasPrefix("ar")
    }

    /// The prototype asks for the word "delete" to be typed before deleting everything.
    private var deleteConfirmed: Bool {
        typedConfirmation.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "delete"
    }

    /// Mirrors the prototype's `importFile`: size check, read, validate, then ask before replacing.
    private func readImport(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        if size > 10 * 1024 * 1024 {
            importError = "That file is over 10 MB. Is it the right one?"
            return
        }
        guard let data = try? Data(contentsOf: url) else {
            importError = "Couldn't read that file."
            return
        }
        switch importBackup(data, now: store.now) {
        case .failure(let error):
            importError = error.localized
        case .success(let box):
            importError = nil
            pendingImport = PendingImport(box: box, fileName: url.lastPathComponent)
        }
    }

    private func apply(_ pending: PendingImport) {
        store.importBox(pending.box)
        resetNavigation()
        if let first = store.liveNotes.first?.id { app.open(first, in: store) } else { app.tab = .box }
        app.settingsPresented = false
        store.showToast("Imported.")
    }

    private func deleteAll() {
        guard deleteConfirmed else { return }
        store.deleteAll()
        resetNavigation()
        app.tab = .box
        app.settingsPresented = false
        store.showToast("Your slip-box is empty.")
    }

    #if DEBUG
    private func loadSample() {
        store.loadSample()
        resetNavigation()
        app.currentNote = store.liveNotes.first?.id
    }
    #endif

    /// The old box's note, project and processing draft no longer apply after a replacement.
    private func resetNavigation() {
        app.currentNote = nil
        app.editing = false
        app.focus = false
        app.processing = nil
        app.openProject = nil
    }

    private func isPresenting<T>(_ value: Binding<T?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }
}
