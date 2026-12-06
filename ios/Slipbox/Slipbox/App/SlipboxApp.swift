import SwiftUI

@main
struct SlipboxApp: App {
    @State private var store = BoxStore()
    @State private var app = AppState()

    var body: some Scene {
        WindowGroup {
            PostureReader {
                RootView()
            }
            .environment(store)
            .environment(app)
            .tint(.token(.accent))
        }
    }
}
