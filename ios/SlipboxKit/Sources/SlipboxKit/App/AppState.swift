import Foundation
import Observation
import SlipboxCore
import SlipboxShared

/// The five destinations (handover section 6).
enum AppTab: String, Codable, Hashable {
    case capture, inbox, box, review, library
}

/// Library's sections (handover section 6, Library row).
enum LibrarySection: String, Codable, Hashable {
    case lit, sources, index, graph, projects
}

/// What page A of the Box tab shows.
enum BoxSide: String, Codable, Hashable { case sequence, connections, map, suggested }

/// The Inbox's two jobs on two pages (item 7): Sort files slips fast by dropping them on the slip-box;
/// Process writes one slip properly. One page always processes.
enum InboxMode: String, Codable, Hashable { case sort, process }

/// Where the graph was opened from, so Back returns there and the right tab stays selected.
enum GraphOrigin: String, Codable, Hashable { case box, library }

/// Everything about where the user is and what they have not sent yet. Restored per scene
/// (handover section 10, State restoration): the selected tab, the open note and whether it was being
/// edited, the Sequence or Connections choice, the graph mode and depth, the open project, and any
/// unsent text (the capture field, a slip's processing draft, a literature note in progress).
@MainActor
@Observable
final class AppState {
    struct Snapshot: Codable {
        var tab: AppTab = .capture
        var currentNote: String?
        var editing = false
        var boxSide: BoxSide = .sequence
        var librarySection: LibrarySection?
        var graphMode: GraphMode = .local
        var graphDepth = 1
        var openProject: String?
        var captureText = ""
        var processing: ProcessDraft?
        var litSource = ""
        var litText = ""
        var litPage = ""
    }

    var tab: AppTab = .capture
    /// The note open in the Box tab.
    var currentNote: String?
    var editing = false
    var boxSide: BoxSide = .sequence
    /// Focus mode: open flat only. Turned off when the posture changes.
    var focus = false
    var librarySection: LibrarySection?
    var graphMode: GraphMode = .local
    var graphDepth = 1
    /// Set while the graph is showing, from the Box tab or from Library.
    var graphOrigin: GraphOrigin?
    var openProject: String?
    var captureText = ""
    /// The slip being processed, with the user's draft. Must survive leaving the tab, a posture
    /// change and the app going to the background.
    var processing: ProcessDraft?
    var litSource = ""
    var litText = ""
    var litPage = ""
    /// Sheets owned by the root.
    var searchPresented = false
    var settingsPresented = false
    /// The quick slip sheet, opened by the Action button, Control Center, the Lock Screen or Shortcuts.
    var quickSlip: QuickSlipRequest?
    /// A link being made on page B ("Why are they linked?"), after a drop or a pick.
    var linkDraft: LinkDraft?
    /// A "[[" being typed in the note's body, and a suggestion picked for it (item 5).
    var inlineLink: InlineLinkState?
    var inlineLinkPick: InlineLinkPick?
    /// The note editor whose formatting goes in the bar above the keyboard (item 6); nil when the page
    /// shows its own rail.
    var barEditor: MarkdownEditorController?
    var inboxMode: InboxMode = .process
    var faceOffPair: FaceOffPair?
    /// The draft item (a bridge) being written, and one to focus next (item 8).
    var draftFocus: Int?
    var draftFocusRequest: Int?
    /// A note to open "Link to…" for, from the Revisit widget's Link it (item 9).
    var linkPickerRequest: String?
    /// Review scrolls to "Haven't seen these in a while" (the Revisit widget with nothing to show).
    var showRevisitRequest = false
    /// The graph's filters (item 11). Not saved: the graph opens showing everything.
    var graphFilter = GraphFilter()

    var snapshot: Snapshot {
        Snapshot(tab: tab, currentNote: currentNote, editing: editing, boxSide: boxSide, librarySection: librarySection,
                 graphMode: graphMode, graphDepth: graphDepth, openProject: openProject, captureText: captureText,
                 processing: processing, litSource: litSource, litText: litText, litPage: litPage)
    }

    func restore(_ s: Snapshot) {
        tab = s.tab; currentNote = s.currentNote; editing = s.editing; boxSide = s.boxSide
        librarySection = s.librarySection; graphMode = s.graphMode; graphDepth = s.graphDepth
        openProject = s.openProject; captureText = s.captureText; processing = s.processing
        litSource = s.litSource; litText = s.litText; litPage = s.litPage
    }

    var encoded: Data { (try? JSONEncoder().encode(snapshot)) ?? Data() }

    func restore(from data: Data) {
        if let s = try? JSONDecoder().decode(Snapshot.self, from: data) { restore(s) }
    }
}

// MARK: Navigation shared across tabs

extension AppState {
    /// Opens a note in the Box tab, removing the note being left if it was left empty, and stamps the visit.
    func open(_ id: String, in store: BoxStore) {
        leaveCurrentNote(in: store, unless: id)
        currentNote = id
        editing = false
        graphOrigin = nil
        tab = .box
        store.visit(id)
    }

    /// Creates a note and opens it for editing ("Continue the thought", answering a prompt, the first note).
    func createAndOpen(_ id: String, prompt: String? = nil, in store: BoxStore) {
        leaveCurrentNote(in: store, unless: nil)
        let used = store.createNote(id, prompt: prompt)
        currentNote = used
        editing = true
        tab = .box
    }

    /// A note with no title, body or links is removed outright when the user navigates away from it.
    func leaveCurrentNote(in store: BoxStore, unless next: String?) {
        guard let cur = currentNote, cur != next else { return }
        store.removeIfEmpty(cur)
    }

    /// Starts processing a slip, keeping the draft if it is already the one being processed.
    func process(_ slipId: String, source: String = "") {
        if processing?.fid != slipId { processing = ProcessDraft(fid: slipId, source: source) }
        tab = .inbox
    }

    /// Shows the graph from the Box tab or from Library.
    func showGraph(from origin: GraphOrigin) {
        graphOrigin = origin
        if origin == .library { librarySection = .graph; tab = .library }
    }
}

// MARK: Links from widgets

extension AppState {
    /// Opens a `slipbox://` link from a widget or control. Returns false for any other link.
    func handle(_ url: URL, in store: BoxStore) -> Bool {
        guard url.scheme == AppLink.scheme else { return false }
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { query.first { $0.name == name }?.value }
        switch url.host() {
        case "capture":
            let source = value("from").flatMap(SlipSource.init(rawValue:)) ?? .shortcuts
            quickSlip = QuickSlipRequest(source: source, listen: value("listen") == "1")
        case "inbox":
            tab = .inbox
        case "note":
            let id = url.lastPathComponent
            if store.note(id) != nil {
                open(id, in: store)
                if value("link") == "1" { linkPickerRequest = id }
            }
        case "revisit":
            tab = .review
            showRevisitRequest = true
        default:
            break
        }
        return true
    }
}
