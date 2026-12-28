import DesignAccessiblyKit
import SlipboxKit
import SlipboxShared
import SwiftUI

/// Quarto: one iPhone app with a shelf of apps. It holds Slipbox, which runs exactly as it does on its own
/// (same box, settings, sign-in, widgets, controls and shortcuts), and Design Accessibly.
@main
struct QuartoApp: App {
    @State private var session: SlipboxSession
    @State private var state: QuartoState
    @State private var design: DesignAccessiblyHost

    init() {
        let session = SlipboxSession()
        let state = QuartoState()
        _session = State(initialValue: session)
        _state = State(initialValue: state)
        _design = State(initialValue: DesignAccessiblyHost())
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
            QuartoRoot(session: session, state: state, design: design)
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
    private(set) var shelfShowing: Bool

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

    /// The app in front, or nil while the shelf is.
    var front: ShelfApp? { shelfShowing ? nil : lastApp }

    func show(_ app: ShelfApp) {
        putKeyboardAway()
        lastApp = app
        pulledOut = app.rawValue
        UserDefaults.standard.set(app.rawValue, forKey: Self.lastAppKey)
        shelfShowing = false
    }

    /// Goes to the shelf, with one app pulled out if asked.
    func showShelf(_ app: ShelfApp? = nil) {
        putKeyboardAway()
        if let app { pulledOut = app.rawValue }
        shelfShowing = true
    }

    private func putKeyboardAway() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

/// Every open app stays in the window, keeping its place, while the shelf or another app is in front.
struct QuartoRoot: View {
    let session: SlipboxSession
    @Bindable var state: QuartoState
    let design: DesignAccessiblyHost
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            SlipboxRootView(session: session, isFront: state.front == .slipbox, handlesLinks: false, allApps: slipboxMenu)
                .accessibilityHidden(state.front != .slipbox)
                .allowsHitTesting(state.front == .slipbox)

            // Made the first time it is opened, or when it was the last app open.
            if let app = design.session, state.front == .designAccessibly || design.wasOpened {
                DesignAccessiblyRootView(session: app, isFront: state.front == .designAccessibly, allApps: designMenu)
                    .onAppear { design.wasOpened = true }
                    .id(design.generation)
                    // It lies over Slipbox, so going there it fades out; under the shelf it stays.
                    .opacity(state.lastApp == .designAccessibly ? 1 : 0)
                    .accessibilityHidden(state.front != .designAccessibly)
                    .allowsHitTesting(state.front == .designAccessibly)
                    .zIndex(1)
            }

            if state.shelfShowing {
                ShelfView(session: session, design: design, firstLaunch: state.firstLaunch, pulledOut: $state.pulledOut,
                          openSlipbox: { open(.slipbox) },
                          newSlip: { session.showCapture(); open(.slipbox) },
                          dictate: { open(.slipbox); session.startDictation() },
                          openDesign: { open(.designAccessibly); design.welcomed() },
                          beginLesson: { design.session?.beginLesson(); open(.designAccessibly) })
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .onOpenURL(perform: openLink)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { design.becameActive() }
        }
        .onAppear { repairFront() }
        .onChange(of: design.isJoined) { repairFront() }
    }

    private func open(_ app: ShelfApp) {
        withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.25)) { state.show(app) }
    }

    private func showShelf() {
        design.session?.refresh()
        withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.25)) { state.showShelf() }
    }

    /// Design Accessibly can't be in front before it has joined.
    private func repairFront() {
        if state.lastApp == .designAccessibly, design.session == nil { state.showShelf(.designAccessibly) }
    }

    private func openLink(_ url: URL) {
        if url.scheme == HandOver.quartoLink.scheme {
            // The way back from the old Design Accessibly.
            design.backFromOldApp()
            state.showShelf(.designAccessibly)
        } else if url.isFileURL {
            // Its progress as a file, when the shared folder couldn't be reached.
            guard url.pathExtension.lowercased() == HandOver.fileExtension else { return }
            design.open(file: url)
            state.showShelf(.designAccessibly)
        } else if session.open(url) {
            // slipbox:// links, Google sign-in's return and email sign-in links are all Slipbox's.
            state.show(.slipbox)
        }
    }

    // MARK: Hold All apps

    private struct Joined {
        let app: ShelfApp
        let detail: String
        let isHere: Bool
    }

    /// The joined apps, in the shelf's order.
    private func joined(in here: ShelfApp) -> [Joined] {
        ShelfApp.allCases.compactMap { app in
            let detail: String
            switch app {
            case .slipbox: detail = SlipboxPanel.status(of: session, firstLaunch: false)
            case .designAccessibly:
                guard let lesson = design.session?.lesson else { return nil }
                detail = lesson.title
            case .tracker, .margin: return nil
            }
            return Joined(app: app, detail: app == here ? String(localized: "You’re here", table: "Shelf") : detail, isHere: app == here)
        }
    }

    private var slipboxMenu: SlipboxKit.AllAppsMenu {
        .init(items: joined(in: .slipbox).map { item in
            .init(id: item.app.rawValue, title: item.app.name, detail: item.detail, isHere: item.isHere) { open(item.app) }
        }, open: showShelf)
    }

    private var designMenu: DesignAccessiblyKit.AllAppsMenu {
        .init(title: String(localized: "All apps", table: "Shelf"), items: joined(in: .designAccessibly).map { item in
            .init(id: item.app.rawValue, title: item.app.name, detail: item.detail, isHere: item.isHere) { open(item.app) }
        }, open: showShelf)
    }
}
