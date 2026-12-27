import SwiftUI
import SlipboxKit

/// The Slipbox app on its own: Slipbox's interface as the whole window. The same code runs inside the
/// Quarto shelf app (ios/Quarto); this target stays so Slipbox can be a separate app again.
@main
struct SlipboxApp: App {
    @State private var session: SlipboxSession

    init() {
        let s = SlipboxSession()
        _session = State(initialValue: s)
        // Intents that run in the app (Siri, Shortcuts, the Action button, controls) reach the box here.
        IntentStore.store = s.store
    }

    var body: some Scene {
        WindowGroup {
            SlipboxRootView(session: session)
        }
    }
}
