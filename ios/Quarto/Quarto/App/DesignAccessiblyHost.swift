import DesignAccessiblyKit
import SwiftUI

/// Design Accessibly inside Quarto: whether it has joined, the one-time copy of its progress from the old
/// app, and its session. The session is made only after the copy, because with nothing saved the app
/// starts at its welcome.
@MainActor
@Observable
final class DesignAccessiblyHost {
    /// What went wrong with a copy, in words for the panel. Nothing was changed.
    enum Trouble: Equatable {
        case nothingThere, damaged, unreadable, newer, noSharedFolder, notKept, workHere
    }

    private static let freshKey = "quarto.designAccessibly.startedFresh"
    private static let askedKey = "quarto.designAccessibly.askedOldApp"
    private static let welcomedKey = "quarto.designAccessibly.welcomed"

    private(set) var session: DesignAccessiblySession?
    /// Changes when the session is replaced, so its view starts again.
    private(set) var generation = 0
    /// Its view has been made once, and stays.
    var wasOpened = false
    private(set) var trouble: Trouble?
    /// What came over, until you start learning.
    private(set) var arrived: HandOverImport.Summary?
    /// Whether the updated old app is on this iPhone.
    private(set) var oldAppFound = false

    private let defaults: UserDefaults
    private let sharedFolder: () -> URL?
    private let canOpen: (URL) -> Bool

    init(defaults: UserDefaults = .standard,
         sharedFolder: @escaping () -> URL? = { HandOver.sharedFolder },
         canOpen: @escaping (URL) -> Bool = { UIApplication.shared.canOpenURL($0) }) {
        self.defaults = defaults
        self.sharedFolder = sharedFolder
        self.canOpen = canOpen
        if HandOverImport.done(in: defaults) != nil || defaults.bool(forKey: Self.freshKey) || HandOverImport.hasWork(in: defaults) {
            session = DesignAccessiblySession(defaults: defaults)
        }
        if !defaults.bool(forKey: Self.welcomedKey) { arrived = HandOverImport.done(in: defaults) }
    }

    /// In Quarto, with its progress or started fresh.
    var isJoined: Bool { session != nil }

    /// Asked for on the panel, or after coming back. Not at launch, before there is an app to ask.
    func look() { oldAppFound = canOpen(HandOver.oldAppLink) }

    func becameActive() {
        look()
        session?.refresh()
        // Came back without the button (the app switcher, say): the copy is there all the same.
        if !isJoined, defaults.bool(forKey: Self.askedKey) { takeSharedCopy(quietly: true) }
    }

    // MARK: Bring your progress over

    /// Opens the old app at its hand-over screen.
    func openOldApp() {
        trouble = nil
        defaults.set(true, forKey: Self.askedKey)
        UIApplication.shared.open(HandOver.oldAppLink) { opened in
            if !opened { Task { @MainActor in self.look() } }
        }
    }

    /// quarto://design-accessibly: back from the old app.
    func backFromOldApp() {
        look()
        takeSharedCopy(quietly: false)
    }

    /// `quietly`: no words when there is simply no copy yet.
    private func takeSharedCopy(quietly: Bool) {
        guard let folder = sharedFolder() else {
            if !quietly { trouble = .noSharedFolder }
            return
        }
        do {
            try take(HandOver(folder: folder))
        } catch HandOver.Problem.nothingThere where quietly {
        } catch {
            report(error)
        }
    }

    /// A hand-over opened as a file. The system's own copy of it is removed again.
    func open(file: URL) {
        let scoped = file.startAccessingSecurityScopedResource()
        defer { if scoped { file.stopAccessingSecurityScopedResource() } }
        do { try take(HandOver(file: file)) } catch { report(error) }
        if file.deletingLastPathComponent().lastPathComponent == "Inbox" { try? FileManager.default.removeItem(at: file) }
    }

    private func take(_ copy: HandOver) throws {
        switch try HandOverImport.run(copy, into: defaults) {
        case .copied(let summary):
            trouble = nil
            arrived = summary
            defaults.removeObject(forKey: Self.askedKey)
            defaults.set(false, forKey: Self.welcomedKey)
            session = DesignAccessiblySession(defaults: defaults)
            wasOpened = false
            generation += 1
        case .alreadyCopied:
            // Once only: anything done here since then stays.
            trouble = nil
        case .workHere:
            trouble = .workHere
        }
    }

    private func report(_ error: Error) {
        switch error as? HandOver.Problem {
        case .nothingThere: trouble = .nothingThere
        case .unreadableState: trouble = .unreadable
        case .newerFormat: trouble = .newer
        case .noSharedFolder: trouble = .noSharedFolder
        case .notKept: trouble = .notKept
        case .damaged, .wrongCount, nil: trouble = .damaged
        }
    }

    func clearTrouble() { trouble = nil }

    // MARK: After it joined

    /// Start learning: from now on the panel shows the lesson.
    func welcomed() {
        defaults.set(true, forKey: Self.welcomedKey)
        arrived = nil
        trouble = nil
    }

    /// Without the old app: begins at the welcome. A copy can still come later, until something is lit.
    func startFresh() {
        guard session == nil else { return }
        defaults.set(true, forKey: Self.freshKey)
        trouble = nil
        session = DesignAccessiblySession(defaults: defaults)
        generation += 1
    }
}
