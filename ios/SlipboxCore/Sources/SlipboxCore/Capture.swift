// Capturing from outside the app: Siri, Shortcuts, the Action button, Control Center, the Lock Screen and the
// share sheet. Each saves a slip to the inbox with an origin that says where it came from.
//
// Extensions can't reach the app's box, so they write a pending slip to a queue folder (in the App Group's
// container) and the app moves the queue into the inbox when it next runs. One file per slip, so two writers
// never race on the same file.

import Foundation

/// Where a slip came from. The raw value is the origin label stored on the slip (and synced as is), so the
/// desktop app and older versions show it unchanged.
public enum CaptureOrigin: Equatable, Sendable {
    case mobile, mobileVoice, siri, actionButton, lockScreen, controlCenter, shortcuts, camera
    /// The share sheet, with the sharing app's name when known: "Shared from Safari".
    case shared(app: String?)

    public var label: String {
        switch self {
        case .mobile: "Mobile"
        case .mobileVoice: "Mobile · voice"
        case .siri: "Siri"
        case .actionButton: "Action button"
        case .lockScreen: "Lock Screen"
        case .controlCenter: "Control Center"
        case .shortcuts: "Shortcuts"
        case .camera: "Camera"
        case .shared(let app): app.map { "Shared from \($0)" } ?? "Shared"
        }
    }
}

/// The kind of place an origin label names, for choosing its icon. Labels written by other apps or older
/// versions ("Web clip", "Desktop", "Book margin") map to the nearest kind.
public enum OriginKind: String, Sendable, CaseIterable {
    case phone, voice, siri, actionButton, lockScreen, controlCenter, shortcuts, shared, web, desktop, book, literature, camera, other

    public init(label: String) {
        switch label {
        case "Mobile": self = .phone
        case "Mobile · voice": self = .voice
        case "Siri": self = .siri
        case "Action button": self = .actionButton
        case "Lock Screen": self = .lockScreen
        case "Control Center": self = .controlCenter
        case "Shortcuts": self = .shortcuts
        case "Camera": self = .camera
        case "Web clip": self = .web
        case "Desktop": self = .desktop
        case "Book margin": self = .book
        case "Literature note": self = .literature
        default: self = label.hasPrefix("Shared") ? .shared : .other
        }
    }
}

extension Box {
    /// Saves a slip from anywhere with its origin. Trims the text; empty text saves nothing (returns nil).
    /// `id` lets a queued slip keep the ID it was given when it was written, so Undo can find it.
    @discardableResult
    public mutating func capture(_ text: String, origin: CaptureOrigin, now: Millis, id: String? = nil) -> Fleeting? {
        capture(text, originLabel: origin.label, now: now, id: id)
    }

    @discardableResult
    public mutating func capture(_ text: String, originLabel: String, now: Millis, id: String? = nil) -> Fleeting? {
        let t = jsTrim(text)
        guard !t.isEmpty else { return nil }
        var fid = id ?? "f\(now)"
        // Two slips in the same millisecond (a queue drained at once) still need their own IDs.
        var bump: Millis = 1
        while fleeting.contains(where: { $0.id == fid }) { fid = "f\(now + bump)"; bump += 1 }
        let slip = Fleeting(id: fid, text: t, origin: originLabel, ts: now)
        // Newest first, so a queued slip written earlier than one already here goes below it.
        let at = fleeting.firstIndex { $0.ts <= now } ?? fleeting.endIndex
        fleeting.insert(slip, at: at)
        return slip
    }
}

/// A slip written outside the app, waiting to be moved into the inbox.
public struct PendingSlip: Codable, Equatable, Sendable {
    public var id: String
    public var text: String
    public var origin: String
    public var ts: Millis
    public init(id: String, text: String, origin: String, ts: Millis) { self.id = id; self.text = text; self.origin = origin; self.ts = ts }
}

/// A folder of pending slips, one JSON file each.
public struct CaptureQueue: Sendable {
    public let folder: URL
    public init(folder: URL) { self.folder = folder }

    /// Writes a slip to the queue. Returns it, or nil when the text is empty.
    @discardableResult
    public func add(_ text: String, origin: CaptureOrigin, now: Millis) throws -> PendingSlip? {
        let t = jsTrim(text)
        guard !t.isEmpty else { return nil }
        let slip = PendingSlip(id: "f\(now)", text: t, origin: origin.label, ts: now)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "\(now)-\(UUID().uuidString).json")
        try JSONEncoder().encode(slip).write(to: file, options: [.atomic])
        return slip
    }

    /// The slips waiting, oldest first. Unreadable files are skipped and left for a later version to try.
    public func pending() -> [(file: URL, slip: PendingSlip)] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }
            .compactMap { f in (try? Data(contentsOf: f)).flatMap { try? JSONDecoder().decode(PendingSlip.self, from: $0) }.map { (f, $0) } }
            .sorted { ($0.slip.ts, $0.file.lastPathComponent) < ($1.slip.ts, $1.file.lastPathComponent) }
    }

    /// Moves every waiting slip into `box` and removes its file. Returns the slips added.
    public func drain(into box: inout Box) -> [Fleeting] {
        var added: [Fleeting] = []
        for (file, p) in pending() {
            if let f = box.capture(p.text, originLabel: p.origin, now: p.ts, id: p.id) { added.append(f) }
            try? FileManager.default.removeItem(at: file)
        }
        return added
    }
}

/// What the widgets show, written by the app whenever the box changes and read by the widget extension.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public struct NoteCard: Codable, Equatable, Sendable {
        public var id: String
        public var title: String
        public var body: String
        public var links: Int
        /// When the note was last opened or edited, whichever is later.
        public var touched: Millis
        public init(id: String, title: String, body: String, links: Int, touched: Millis) {
            self.id = id; self.title = title; self.body = body; self.links = links; self.touched = touched
        }

        /// Whole days since the note was touched.
        public func daysUntouched(now: Millis) -> Int {
            max(0, Int((now - touched) / 86_400_000))
        }
    }
    public var inbox: Int
    public var stale: Int
    /// Notes worth revisiting, longest untouched first.
    public var revisit: [NoteCard]
    public var written: Millis

    public init(inbox: Int, stale: Int, revisit: [NoteCard], written: Millis) {
        self.inbox = inbox; self.stale = stale; self.revisit = revisit; self.written = written
    }

    public static let fileName = "widget.json"

    /// The Revisit widget's note: one a day, going through the list in turn, `skip` places further on for
    /// each time "Another" was tapped. `day` counts days (any fixed origin). Nil with nothing to revisit.
    public func revisitCard(day: Int, skip: Int) -> NoteCard? {
        guard !revisit.isEmpty else { return nil }
        let n = revisit.count
        return revisit[(((day + skip) % n) + n) % n]
    }

    /// The day number `revisitCard` uses for a time: days since 1970 in the local time zone, so the note
    /// changes at midnight.
    public static func day(_ date: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: date)
        let offset = calendar.timeZone.secondsFromGMT(for: start)
        return Int(((start.timeIntervalSince1970 + Double(offset)) / 86_400).rounded())
    }
}

extension Box {
    /// The widgets' view of the box: the inbox count, how many slips are going stale, and up to a week of
    /// notes to revisit (the longest untouched notes that have something written; opened or edited both
    /// count as touched).
    public func widgetSnapshot(now: Millis) -> WidgetSnapshot {
        let stale = fleeting.filter { slipAge($0, now: now).stale }.count
        let cards = liveNotes
            .filter { !$0.title.isEmpty || !$0.body.isEmpty }
            .map { (note: $0, touched: max($0.visited, $0.edited)) }
            .sorted { ($0.touched, $0.note.id) < ($1.touched, $1.note.id) }
            .prefix(7)
            .map { WidgetSnapshot.NoteCard(id: $0.note.id, title: $0.note.title, body: trunc(plain($0.note.body), 140),
                                           links: $0.note.links.count, touched: $0.touched) }
        return WidgetSnapshot(inbox: fleeting.count, stale: stale, revisit: Array(cards), written: now)
    }
}

// MARK: The share sheet

/// What the share sheet received: a quote (the selection or shared text), the page it came from, and the
/// user's own thought about it.
public struct SharedClip: Equatable, Sendable {
    public var quote: String
    public var title: String
    public var url: String
    public var thought: String
    public init(quote: String = "", title: String = "", url: String = "", thought: String = "") {
        self.quote = quote; self.title = title; self.url = url; self.thought = thought
    }

    /// The page's host without "www.", for the source card and the origin.
    public var host: String? {
        guard let h = URL(string: jsTrim(url))?.host(), !h.isEmpty else { return nil }
        return h.hasPrefix("www.") ? String(h.dropFirst(4)) : h
    }

    /// The slip: the thought first (it is the user's), then the quote in quotation marks, then where it came
    /// from. Empty when there is nothing to save.
    public var slipText: String {
        var parts: [String] = []
        let thought = jsTrim(self.thought), quote = jsTrim(self.quote), title = jsTrim(self.title), url = jsTrim(self.url)
        if !thought.isEmpty { parts.append(thought) }
        if !quote.isEmpty {
            let bare = quote.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”«»"))
            parts.append("“\(bare)”")
        }
        let source = [title, url].filter { !$0.isEmpty }
        if !source.isEmpty { parts.append("— " + source.joined(separator: " · ")) }
        return parts.joined(separator: "\n")
    }

    /// "Shared from example.com", or "Shared" when there is no page.
    public var origin: CaptureOrigin { .shared(app: host) }
}
