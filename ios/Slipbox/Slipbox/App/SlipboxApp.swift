import SwiftUI
import GoogleSignIn

@main
struct SlipboxApp: App {
    @State private var store: BoxStore
    @State private var sync: FirebaseSync
    @State private var app: AppState

    init() {
        let s = BoxStore()
        let a = AppState()
        _store = State(initialValue: s)
        _sync = State(initialValue: FirebaseSync(store: s))
        _app = State(initialValue: a)
        // Intents that run in the app (Siri, Shortcuts, the Action button, controls) reach the box and the
        // screen through these.
        IntentStore.store = s
        QuickSlipRouter.handler = { request in a.quickSlip = request }
        // Segments as wide as their words, so "Sequence · Connections · Map" fits page A without truncating.
        UISegmentedControl.appearance().apportionsSegmentWidthsByContent = true
    }

    var body: some Scene {
        WindowGroup {
            PostureReader {
                RootView()
            }
            .environment(store)
            .environment(sync)
            .environment(app)
            .tint(.token(.accent))
            .task { sync.start() }
            .onOpenURL { url in
                if app.handle(url, in: store) { return }
                if GIDSignIn.sharedInstance.handle(url) { return }
                let link = url.absoluteString
                guard sync.isSignInLink(link) else { return }
                Task {
                    do { try await sync.completeEmailLink(link) }
                    catch { store.showToast(FirebaseSync.message(for: error)) }
                }
            }
        }
    }
}
