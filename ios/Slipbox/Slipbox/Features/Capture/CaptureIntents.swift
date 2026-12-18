import AppIntents
import SwiftUI
import SlipboxCore

/// The store, for intents that run inside the app. Set when the app starts.
@MainActor
enum IntentStore {
    static var store: BoxStore?
}

/// "Add a slip to Slipbox": Siri or Shortcuts saves the spoken or typed thought straight to the inbox,
/// without opening the app, and confirms with the slip and Undo.
struct AddSlipIntent: AppIntent {
    static let title: LocalizedStringResource = "Add a slip"
    static let description = IntentDescription("Saves a thought to the Slipbox inbox, to process within a day or two.")

    @Parameter(title: "Thought", requestValueDialog: "What just occurred to you?")
    var text: String

    init() {}
    init(text: String) { self.text = text }

    static var parameterSummary: some ParameterSummary { Summary("Add \(\.$text) to the inbox") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw $text.needsValueError("What just occurred to you?")
        }
        let id: String
        if let store = IntentStore.store, let slip = store.capture(trimmed, origin: .siri, toast: false) {
            id = slip.id
        } else if let queue = SharedContainer.queue(inApp: true), let slip = try queue.add(trimmed, origin: .siri, now: systemClock()) {
            id = slip.id
        } else {
            throw AddSlipError.couldNotSave
        }
        return .result(dialog: "Added to Slipbox inbox", view: AddedSlipSnippet(text: trimmed, slipId: id))
    }
}

enum AddSlipError: Error, CustomLocalizedStringResourceConvertible {
    case couldNotSave
    var localizedStringResource: LocalizedStringResource { "Slipbox couldn't save that slip. Open Slipbox and try again." }
}

/// Takes back a slip just added by Siri. Hidden from Shortcuts; used by the confirmation's Undo.
struct UndoAddSlipIntent: AppIntent {
    static let title: LocalizedStringResource = "Undo adding a slip"
    static let isDiscoverable = false

    @Parameter(title: "Slip")
    var slipId: String

    init() {}
    init(slipId: String) { self.slipId = slipId }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        IntentStore.store?.removeSlip(slipId)
        return .result(dialog: "Removed from the inbox")
    }
}

/// Siri's confirmation: the slip as saved, with Undo.
private struct AddedSlipSnippet: View {
    let text: String
    let slipId: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(verbatim: "“\(text)”")
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(intent: UndoAddSlipIntent(slipId: slipId)) {
                Text("Undo")
            }
            .buttonStyle(.bordered)
        }
        .padding()
    }
}

/// The phrases Siri and Spotlight know without setup, and the tiles in Shortcuts.
struct SlipboxShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AddSlipIntent(),
                    phrases: ["Add a slip to \(.applicationName)",
                              "Save a thought in \(.applicationName)",
                              "Add to my \(.applicationName) inbox"],
                    shortTitle: "Add a slip",
                    systemImageName: "plus.rectangle")
        AppShortcut(intent: QuickSlipIntent(source: .actionButton, listen: true),
                    phrases: ["Quick slip in \(.applicationName)",
                              "Dictate a slip in \(.applicationName)"],
                    shortTitle: "Quick slip",
                    systemImageName: "mic")
    }
}

extension BoxStore {
    /// Saves a slip from outside the Capture tab, with where it came from. Returns the slip, or nil when empty.
    @discardableResult
    func capture(_ text: String, origin: CaptureOrigin, toast: Bool = true) -> Fleeting? {
        let slip = update { $0.capture(text, origin: origin, now: now) }
        if slip != nil, toast { showToast("Saved to inbox. Process it within a day or two.") }
        return slip
    }

    /// Removes a slip without the Undo toast (Siri's Undo).
    func removeSlip(_ id: String) {
        guard box.fleeting.contains(where: { $0.id == id }) else { return }
        update { _ = $0.discardSlip(id) }
    }

    /// Moves slips saved by extensions, Siri or Shortcuts while the app wasn't running into the inbox.
    func drainCaptureQueue() {
        guard let queue = SharedContainer.queue(inApp: true), !queue.pending().isEmpty else { return }
        let added = update { queue.drain(into: &$0) }
        guard !added.isEmpty else { return }
        showToast("\(added.count) slips added to the inbox.")
    }
}
