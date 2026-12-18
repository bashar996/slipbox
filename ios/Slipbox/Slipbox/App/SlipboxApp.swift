import SwiftUI
import GoogleSignIn

@main
struct SlipboxApp: App {
    @State private var store: BoxStore
    @State private var sync: FirebaseSync
    @State private var app = AppState()

    init() {
        let s = BoxStore()
        _store = State(initialValue: s)
        _sync = State(initialValue: FirebaseSync(store: s))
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
