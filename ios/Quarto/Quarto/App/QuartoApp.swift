import SwiftUI
import SlipboxKit
import SlipboxShared

/// Quarto: one iPhone app with a shelf of apps. Build 1 holds Slipbox, which runs exactly as it does on
/// its own (same box, settings, sign-in, widgets, controls and shortcuts), plus the shelf.
@main
struct QuartoApp: App {
    @State private var session: SlipboxSession
    @State private var state: QuartoState

    init() {
        let session = SlipboxSession()
        let state = QuartoState()
        _session = State(initialValue: session)
        _state = State(initialValue: state)
        // Intents that run in the app (Siri, Shortcuts, the Action button, controls) reach the box here.
        IntentStore.store = session.store
        // A quick slip from the Action button, Control Center or Shortcuts opens over Slipbox.
        let slipboxHandler = QuickSlipRouter.handler
        QuickSlipRouter.handler = { request in
            state.show(.slipbox)
            slipboxHandler?(request)
        }
    }

    var body: some Scene {
        WindowGroup {
            QuartoRoot(session: session, state: state)
        }
    }
}

/// Which app is in front, kept between launches. Its own keys: nothing of Slipbox's is moved or renamed.
@MainActor
@Observable
final class QuartoState {
    private static let lastAppKey = "quarto.lastApp"
    private static let pulledOutKey = "quarto.pulledOut"

    /// The app last opened from the shelf; nil until the first one is opened.
    private(set) var lastApp: ShelfApp?
    /// The app pulled out on the shelf.
    var pulledOut: Int {
        didSet { UserDefaults.standard.set(pulledOut, forKey: Self.pulledOutKey) }
    }
    /// The shelf is showing: on first launch, or when you go to it.
    var shelfShowing: Bool

    init() {
        let defaults = UserDefaults.standard
        let last = defaults.object(forKey: Self.lastAppKey) == nil ? nil
            : ShelfApp(rawValue: defaults.integer(forKey: Self.lastAppKey))
        lastApp = last
        pulledOut = defaults.object(forKey: Self.pulledOutKey) == nil ? ShelfApp.slipbox.rawValue
            : defaults.integer(forKey: Self.pulledOutKey)
        // Launch reopens the last app where you left it. `-QuartoShelf YES` opens on the shelf (screenshots).
        shelfShowing = last == nil || defaults.bool(forKey: "QuartoShelf")
    }

    var firstLaunch: Bool { lastApp == nil }

    func show(_ app: ShelfApp) {
        lastApp = app
        pulledOut = app.rawValue
        UserDefaults.standard.set(app.rawValue, forKey: Self.lastAppKey)
        shelfShowing = false
    }

    func showShelf() {
        shelfShowing = true
    }
}

/// Slipbox stays in the window, keeping its place, while the shelf comes in front of it.
struct QuartoRoot: View {
    let session: SlipboxSession
    @Bindable var state: QuartoState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            SlipboxRootView(session: session, isFront: !state.shelfShowing, handlesLinks: false) {
                withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.25)) { state.showShelf() }
            }
            .accessibilityHidden(state.shelfShowing)

            if state.shelfShowing {
                ShelfView(session: session, firstLaunch: state.firstLaunch, pulledOut: $state.pulledOut,
                          openSlipbox: { open(.slipbox) },
                          newSlip: { session.showCapture(); open(.slipbox) },
                          dictate: { open(.slipbox); session.startDictation() })
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        // slipbox:// links, Google sign-in's return and email sign-in links are all Slipbox's.
        .onOpenURL { url in
            if session.open(url) { state.show(.slipbox) }
        }
    }

    private func open(_ app: ShelfApp) {
        withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.25)) { state.show(app) }
    }
}
