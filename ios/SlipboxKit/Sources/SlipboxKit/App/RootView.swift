import SwiftUI
import SlipboxCore

/// The app's root: a system `TabView` with the five tabs. The system places the tabs on the trailing
/// strip on the outer display and the open inner display, and in a horizontal bar in inner portrait.
/// The app draws no bar of its own and does not opt into sidebar placement.
///
/// Search is a toolbar button on every screen (`SearchToolbarItem`) rather than a search-role tab: on
/// iPhone the tab bar holds five items, so a sixth search tab pushes Review and Library behind "More".
struct RootView: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.posture) private var posture
    @SceneStorage("app.state") private var savedState = Data()
    @AppStorage(Preferences.appearanceKey) private var appearance: Appearance = .system
    @Environment(\.slipboxIsFront) private var isFront
    @State private var restored = false
    @State private var exportingBackup = false

    /// The design's tab glyphs are outlines, so the system's filled tab symbols are turned off.
    private func tabLabel(_ title: LocalizedStringKey, _ symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .environment(\.symbolVariants, .none)
    }

    var body: some View {
        @Bindable var app = app
        TabView(selection: $app.tab) {
            Tab(value: AppTab.capture) {
                CaptureTab()
            } label: {
                tabLabel("Capture", "pencil")
            }
            Tab(value: AppTab.inbox) {
                InboxTab()
            } label: {
                tabLabel("Inbox", "rectangle")
            }
            .badge(store.box.fleeting.count)
            Tab(value: AppTab.box) {
                BoxTab()
            } label: {
                tabLabel("Box", "rectangle.grid.1x3")
            }
            Tab(value: AppTab.review) {
                ReviewTab()
            } label: {
                tabLabel("Review", "checkmark")
            }
            .badge(store.review.total)
            Tab(value: AppTab.library) {
                LibraryTab()
            } label: {
                tabLabel("Library", "line.3.horizontal")
            }
        }
        .keyboardDismissControls()
        .overlay { ToastOverlay() }
        .safeAreaInset(edge: .top) {
            if store.saveState == .failed {
                SaveErrorBanner { exportingBackup = true }
            }
        }
        .sheet(isPresented: $app.searchPresented) {
            SearchView().keyboardDismissControls()
        }
        .sheet(isPresented: $app.settingsPresented) {
            SettingsView().keyboardDismissControls()
        }
        .fullScreenCover(item: $app.faceOffPair) { pair in
            FaceOffView(pair: pair).keyboardDismissControls()
        }
        .sheet(item: $app.quickSlip) { request in
            QuickSlipSheet(request: request)
        }
        .fileExporter(isPresented: $exportingBackup, document: BackupDocument(box: store.box),
                      contentType: .json, defaultFilename: backupFileName(on: .now)) { _ in }
        // Off while another app or the shelf is in front, so Command K doesn't open Slipbox's search over it.
        .background { KeyboardShortcuts().disabled(!isFront) }
        // Slipbox's own light or dark setting, only while Slipbox is in front (the shelf follows the iPhone).
        .preferredColorScheme(isFront ? appearance.colorScheme : nil)
        .onAppear {
            guard !restored else { return }
            restored = true
            app.restore(from: savedState)
            #if DEBUG
            applyDebugLaunchArguments()
            #endif
            if app.currentNote == nil || store.note(app.currentNote) == nil { app.currentNote = store.liveNotes.first?.id }
            store.drainCaptureQueue()
        }
        .onChange(of: app.snapshot.encodedForComparison) { savedState = app.encoded }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                store.flush()
                savedState = app.encoded
            } else {
                store.drainCaptureQueue()
            }
        }
        .onChange(of: posture) { app.focus = false }
        .onChange(of: store.syncRevision) { followSyncedNote() }
    }
}

private extension RootView {
    /// A synced box may have renamed or removed the open note: follow a rename, else open the first live note.
    func followSyncedNote() {
        if let cur = app.currentNote, let rename = store.lastRenamed.first(where: { $0.from == cur }) {
            app.currentNote = rename.to
        } else if store.note(app.currentNote) == nil {
            app.currentNote = store.liveNotes.first?.id
            app.editing = false
        }
    }
}

#if DEBUG
private extension RootView {
    /// Debug-only launch arguments for checking screens in the simulator, applied after restoration so
    /// they win: `-SlipboxSample` loads the sample box, `-SlipboxTab inbox` selects a tab,
    /// `-SlipboxNote 2a1` opens a note, `-SlipboxLibrary lit` opens a Library section.
    func applyDebugLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        func value(after flag: String) -> String? {
            args.firstIndex(of: flag).flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil }
        }
        if args.contains("-SlipboxSample") { store.replace(with: Box.sample(now: store.now)) }
        if let tab = value(after: "-SlipboxTab").flatMap(AppTab.init(rawValue:)) { app.tab = tab }
        if let note = value(after: "-SlipboxNote") { app.currentNote = note; app.tab = .box }
        if let section = value(after: "-SlipboxLibrary").flatMap(LibrarySection.init(rawValue:)) {
            app.librarySection = section
            app.tab = .library
        }
    }
}
#endif

private extension AppState.Snapshot {
    /// A cheap value to notice changes by.
    var encodedForComparison: Data { (try? JSONEncoder().encode(self)) ?? Data() }
}

/// Hardware keyboard shortcuts that work on every screen (handover section 9): Command K for search,
/// Command N for a new capture. Command Return and Escape belong to the screens and sheets.
private struct KeyboardShortcuts: View {
    @Environment(AppState.self) private var app

    var body: some View {
        Group {
            Button("Search") { app.searchPresented = true }
                .keyboardShortcut("k", modifiers: .command)
            Button("New capture") { app.tab = .capture }
                .keyboardShortcut("n", modifiers: .command)
        }
        .opacity(0)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }
}
