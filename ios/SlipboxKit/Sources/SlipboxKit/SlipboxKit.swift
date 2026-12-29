import SwiftUI
import GoogleSignIn
import SlipboxCore
import SlipboxShared

/// Slipbox as a module: what an app needs to host it. The Slipbox app shows `SlipboxRootView` as its
/// whole window; the Quarto shelf keeps it in the window behind the shelf and brings it to the front.
///
/// One session per process. It owns the box (saved where it always was: slipbox.json in Application
/// Support), the Firebase sync and the screen state (restored from the scene, as before).
@MainActor
public final class SlipboxSession {
    public let store: BoxStore
    let sync: FirebaseSync
    let app: AppState
    private var started = false

    public init() {
        let s = BoxStore()
        let a = AppState()
        store = s
        sync = FirebaseSync(store: s)
        app = a
        QuickSlipRouter.handler = { request in a.quickSlip = request }
        // Segments as wide as their words, so "Sequence · Connections · Map" fits page A without truncating.
        UISegmentedControl.appearance().apportionsSegmentWidthsByContent = true
    }

    /// Starts the sync once. Safe to call again.
    public func start() {
        guard !started else { return }
        started = true
        sync.start()
    }

    /// A link the app was opened with: slipbox://…, Google sign-in's return, or an email sign-in link.
    /// Returns false when it isn't Slipbox's.
    @discardableResult
    public func open(_ url: URL) -> Bool {
        if app.handle(url, in: store) { return true }
        if GIDSignIn.sharedInstance.handle(url) { return true }
        let link = url.absoluteString
        guard sync.isSignInLink(link) else { return false }
        Task {
            do { try await sync.completeEmailLink(link) }
            catch { store.showToast(FirebaseSync.message(for: error)) }
        }
        return true
    }

    /// Saves now (the app is leaving the screen).
    public func flush() { store.flush() }

    // MARK: What the shelf shows on Slipbox's panel

    public var slipsWaiting: Int { store.box.fleeting.count }
    public var noteCount: Int { store.liveNotes.count }
    /// The newest slip in the inbox.
    public var newestSlip: String? { store.box.fleeting.first?.text }

    // MARK: The shelf's buttons

    /// New slip: the Capture tab.
    public func showCapture() {
        app.tab = .capture
    }

    /// Dictate: the quick slip sheet, listening at once.
    public func startDictation() {
        app.quickSlip = QuickSlipRequest(source: .shelfDictate, listen: true)
    }
}

/// Slipbox's whole interface. `allApps` adds the "All apps" button to every tab's toolbar (Quarto);
/// without it the button isn't there (the Slipbox app). `isFront` is false while the shelf covers it, so
/// Slipbox's own light or dark setting applies only while Slipbox is showing.
public struct SlipboxRootView: View {
    private let session: SlipboxSession
    private let allApps: AllAppsMenu?
    private let isFront: Bool
    private let handlesLinks: Bool

    public init(session: SlipboxSession, isFront: Bool = true, handlesLinks: Bool = true, allApps: AllAppsMenu? = nil) {
        self.session = session
        self.isFront = isFront
        self.handlesLinks = handlesLinks
        self.allApps = allApps
    }

    public var body: some View {
        PostureReader {
            RootView()
        }
        .environment(session.store)
        .environment(session.sync)
        .environment(session.app)
        .environment(\.allAppsAction, allApps)
        .environment(\.slipboxIsFront, isFront)
        .tint(.token(.accent))
        .task { session.start() }
        .modifier(OpenLinks(session: session, enabled: handlesLinks))
    }
}

/// Opens links here unless the host opens them itself (Quarto, which brings Slipbox to the front first).
private struct OpenLinks: ViewModifier {
    let session: SlipboxSession
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.onOpenURL { session.open($0) }
        } else {
            content
        }
    }
}

/// The host's other apps (the Quarto shelf): the All apps button goes to all of them, and holding it
/// shows a menu that goes straight to one.
public struct AllAppsMenu {
    public struct Item: Identifiable {
        public let id: Int
        public let title: String
        public let detail: String
        /// The app you are in.
        public let isHere: Bool
        public let open: () -> Void

        public init(id: Int, title: String, detail: String, isHere: Bool, open: @escaping () -> Void) {
            self.id = id
            self.title = title
            self.detail = detail
            self.isHere = isHere
            self.open = open
        }
    }

    public let items: [Item]
    public let open: () -> Void

    public init(items: [Item], open: @escaping () -> Void) {
        self.items = items
        self.open = open
    }
}

extension EnvironmentValues {
    @Entry var allAppsAction: AllAppsMenu? = nil
    /// False while another screen (the shelf) covers Slipbox.
    @Entry var slipboxIsFront = true
}
