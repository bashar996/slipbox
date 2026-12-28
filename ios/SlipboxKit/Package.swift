// swift-tools-version: 6.0
// SlipboxKit: the Slipbox app's screens, store and sync as a module, so the Slipbox app and the Quarto
// shelf app run the same code. SlipboxShared is the small part the widgets and the share extension also
// use (the App Group, the capture queue's folder, slipbox:// links, quick slip requests).
//
// Resources (fonts, colours, the string catalogs) stay in the app bundle that hosts this module, so
// Text("…"), Color("…") and the fonts keep resolving through Bundle.main exactly as before.
// The App Intents (Siri, Shortcuts, controls) stay compiled into the app and widget targets
// (ios/Slipbox/AppShared and ios/Slipbox/AppIntents), so their identity in saved shortcuts and placed
// controls doesn't change.
import PackageDescription

let package = Package(
    name: "SlipboxKit",
    platforms: [.iOS("27.1")],
    products: [
        .library(name: "SlipboxKit", targets: ["SlipboxKit"]),
        .library(name: "SlipboxShared", targets: ["SlipboxShared"]),
    ],
    dependencies: [
        .package(path: "../SlipboxCore"),
        .package(url: "https://github.com/firebase/firebase-ios-sdk", from: "13.0.0"),
        .package(url: "https://github.com/google/GoogleSignIn-iOS", from: "10.0.0"),
    ],
    targets: [
        .target(name: "SlipboxShared", dependencies: ["SlipboxCore"]),
        .target(name: "SlipboxKit", dependencies: [
            "SlipboxCore",
            "SlipboxShared",
            .product(name: "FirebaseAuth", package: "firebase-ios-sdk"),
            .product(name: "FirebaseFirestore", package: "firebase-ios-sdk"),
            .product(name: "GoogleSignIn", package: "GoogleSignIn-iOS"),
        ]),
    ]
)
