import Foundation
import SlipboxCore

/// The folder the app shares with its widget and share extension: the App Group's container.
///
/// The App Group needs a signing team that allows it. If the group can't be reached (the free account
/// refuses it, or it isn't set up), `folder` is nil: the app keeps working on its own, the widgets show
/// their fallback, and the share extension says it can't save. Inside the app, the queue then lives in
/// Application Support, so Siri and Shortcuts still save.
public enum SharedContainer {
    public static let appGroup = "group.app.slipbox.Slipbox"

    public static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    }

    /// Whether extensions can hand slips to the app.
    public static var isAvailable: Bool { folder != nil }

    /// The queue of slips saved outside the app. In an extension with no App Group there is no queue.
    public static func queue(inApp: Bool) -> CaptureQueue? {
        if let folder { return CaptureQueue(folder: folder.appending(path: "Pending slips", directoryHint: .isDirectory)) }
        guard inApp else { return nil }
        return CaptureQueue(folder: URL.applicationSupportDirectory.appending(path: "Pending slips", directoryHint: .isDirectory))
    }

    // MARK: The widgets' snapshot

    public static func writeSnapshot(_ snapshot: WidgetSnapshot) {
        guard let folder, let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: folder.appending(path: WidgetSnapshot.fileName), options: [.atomic])
    }

    public static func readSnapshot() -> WidgetSnapshot? {
        guard let folder, let data = try? Data(contentsOf: folder.appending(path: WidgetSnapshot.fileName)) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}

/// Links into the app, used by widgets: `slipbox://capture`, `slipbox://capture?listen=1&from=lock`,
/// `slipbox://inbox`, `slipbox://note/2a1`, `slipbox://note/2a1?link=1`, `slipbox://revisit`.
public enum AppLink {
    public static let scheme = "slipbox"

    public static func capture(listen: Bool, from source: SlipSource) -> URL {
        URL(string: "\(scheme)://capture?listen=\(listen ? 1 : 0)&from=\(source.rawValue)")!
    }
    public static let inbox = URL(string: "\(scheme)://inbox")!
    public static let revisit = URL(string: "\(scheme)://revisit")!
    /// `link`: open the note on "Link to…" (the Revisit widget's Link it).
    public static func note(_ id: String, link: Bool = false) -> URL {
        URL(string: "\(scheme)://note/\(id)\(link ? "?link=1" : "")")!
    }
}
