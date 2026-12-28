import AppIntents
import Foundation
import SlipboxCore
import SlipboxShared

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

extension CaptureSource {
    /// The same source, as the app module knows it.
    var slipSource: SlipSource { SlipSource(rawValue: rawValue) ?? .shortcuts }
}

/// "Quick slip": opens Slipbox on a fresh slip, already listening if asked. Used by the Action button,
/// the Control Center control, the Lock Screen widgets and Shortcuts. Compiled into the app and the
/// widget extension, so a control can name it; it always runs in the app. It stays out of SlipboxKit
/// on purpose: its type name and module (Slipbox.QuickSlipIntent) are what saved shortcuts and placed
/// controls refer to.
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
        QuickSlipRouter.handler?(QuickSlipRequest(source: source.slipSource, listen: listen))
        return .result()
    }
}
