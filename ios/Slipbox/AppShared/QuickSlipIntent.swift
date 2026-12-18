import AppIntents
import Foundation
import SlipboxCore

/// Where a quick slip was started. Becomes the slip's origin, shown with its icon in the inbox.
enum CaptureSource: String, AppEnum, Codable, Sendable {
    case actionButton, controlCenter, lockScreen, shortcuts

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Capture source"
    static let caseDisplayRepresentations: [CaptureSource: DisplayRepresentation] = [
        .actionButton: "Action button",
        .controlCenter: "Control Center",
        .lockScreen: "Lock Screen",
        .shortcuts: "Shortcuts",
    ]

    var origin: CaptureOrigin {
        switch self {
        case .actionButton: .actionButton
        case .controlCenter: .controlCenter
        case .lockScreen: .lockScreen
        case .shortcuts: .shortcuts
        }
    }
}

/// A request to show the quick slip sheet, handed from an intent to the app.
struct QuickSlipRequest: Identifiable, Equatable, Codable, Sendable {
    var id = UUID()
    var source: CaptureSource
    var listen: Bool
}

/// Hands quick slip requests to the running app. The app sets `handler` when it starts; in the widget
/// extension it stays nil, and the intent opens the app, where it runs again with the handler set.
@MainActor
enum QuickSlipRouter {
    static var handler: ((QuickSlipRequest) -> Void)?
}

/// "Quick slip": opens Slipbox on a fresh slip, already listening if asked. Used by the Action button,
/// the Control Center control, the Lock Screen widgets and Shortcuts. Compiled into the app and the
/// widget extension, so a control can name it; it always runs in the app.
struct QuickSlipIntent: AppIntent {
    static let title: LocalizedStringResource = "Quick slip"
    static let description = IntentDescription("Opens a new slip in Slipbox. With Listen on, it starts dictating at once.")
    static let openAppWhenRun = true

    @Parameter(title: "Listen", default: true)
    var listen: Bool

    @Parameter(title: "Source", default: .shortcuts)
    var source: CaptureSource

    init() {}
    init(source: CaptureSource, listen: Bool) {
        self.source = source
        self.listen = listen
    }

    static var parameterSummary: some ParameterSummary {
        Summary("Quick slip, listening: \(\.$listen)") { \.$source }
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickSlipRouter.handler?(QuickSlipRequest(source: source, listen: listen))
        return .result()
    }
}
