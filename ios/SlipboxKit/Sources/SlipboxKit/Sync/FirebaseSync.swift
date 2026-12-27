import Foundation
import Observation
import UIKit
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import GoogleSignIn
import SlipboxCore

/// Keeps the box in step with Firestore, like the desktop app's `desktop/src/sync/engine.js` (ios/SYNC.md).
/// Layout: `users/{uid}/{collection}/{docId}`, each document an item's backup JSON. Every merge rule lives in
/// SlipboxCore's `Sync.swift`; this class only moves documents and keeps the shadow.
@MainActor
@Observable
final class FirebaseSync {
    enum Status: Equatable { case off, syncing, synced, failed(String) }
    struct Account: Equatable { var uid: String; var email: String; var viaGoogle: Bool }

    private(set) var account: Account?
    private(set) var status: Status = .off
    /// False until Firebase has said whether someone is signed in (so the UI doesn't flash the sign-in form).
    private(set) var checked = false

    @ObservationIgnored private let store: BoxStore
    @ObservationIgnored private var db: Firestore!
    @ObservationIgnored private var listeners: [ListenerRegistration] = []
    @ObservationIgnored private var shadow: SyncMaps?
    @ObservationIgnored private var ready = false
    @ObservationIgnored private var pushTask: Task<Void, Never>?
    @ObservationIgnored private var authHandle: AuthStateDidChangeListenerHandle?

    static let emulator = ProcessInfo.processInfo.arguments.contains("-SlipboxFirebaseEmulator")
    static var isConfigured: Bool { emulator || Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil }
    private static let emailKey = "slipbox.emailForSignIn"

    init(store: BoxStore) { self.store = store }

    func start() {
        guard Self.isConfigured, authHandle == nil else { return }
        if FirebaseApp.app() == nil {
            if Self.emulator {
                // The desktop app's emulator project, so a simulator and the desktop app can sync with each other.
                let o = FirebaseOptions(googleAppID: "1:1234567890:ios:0000000000000000", gcmSenderID: "1234567890")
                o.projectID = "demo-slipbox"
                o.apiKey = "AIzaSyDemoKeyForTheLocalEmulator00000000"   // any well-formed key; the emulator ignores it
                FirebaseApp.configure(options: o)
            } else {
                FirebaseApp.configure()
            }
        }
        db = Firestore.firestore()
        let settings = db.settings
        settings.cacheSettings = PersistentCacheSettings()   // changes made offline wait, and survive a restart
        if Self.emulator {
            Auth.auth().useEmulator(withHost: "127.0.0.1", port: 9099)
            settings.host = "127.0.0.1:8080"
            settings.isSSLEnabled = false
        }
        db.settings = settings
        store.onChange = { [weak self] _ in self?.schedulePush() }
        // Firebase calls back on the main queue.
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            MainActor.assumeIsolated { self?.authChanged(user) }
        }
    }

    // MARK: Signing in

    func signUp(email: String, password: String) async throws {
        _ = try await Auth.auth().createUser(withEmail: email.trimmed, password: password)
    }

    func signIn(email: String, password: String) async throws {
        _ = try await Auth.auth().signIn(withEmail: email.trimmed, password: password)
    }

    func resetPassword(email: String) async throws {
        try await Auth.auth().sendPasswordReset(withEmail: email.trimmed)
    }

    func signInWithGoogle() async throws {
        guard let clientID = FirebaseApp.app()?.options.clientID,
              let root = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController }).first
        else { return }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: root.topmost)
        guard let idToken = result.user.idToken?.tokenString else { return }
        let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: result.user.accessToken.tokenString)
        _ = try await Auth.auth().signIn(with: credential)
    }

    /// The link opens the app through Associated Domains when the app has them; without them, paste it (`completeEmailLink`).
    func sendEmailLink(to email: String) async throws {
        let address = email.trimmed
        let projectID = FirebaseApp.app()?.options.projectID ?? ""
        let s = ActionCodeSettings()
        s.handleCodeInApp = true
        s.url = URL(string: "https://\(projectID).firebaseapp.com/finishSignIn")
        s.setIOSBundleID(Bundle.main.bundleIdentifier ?? "app.slipbox.Slipbox")
        try await Auth.auth().sendSignInLink(toEmail: address, actionCodeSettings: s)
        UserDefaults.standard.set(address, forKey: Self.emailKey)
    }

    var pendingEmail: String { UserDefaults.standard.string(forKey: Self.emailKey) ?? "" }

    func forgetPendingEmail() { UserDefaults.standard.removeObject(forKey: Self.emailKey) }

    func isSignInLink(_ link: String) -> Bool { Self.isConfigured && FirebaseApp.app() != nil && Auth.auth().isSignIn(withEmailLink: link) }

    func completeEmailLink(_ link: String, email: String? = nil) async throws {
        let link = link.trimmed
        guard Auth.auth().isSignIn(withEmailLink: link) else { throw SyncError.badLink }
        let address = (email?.trimmed).flatMap { $0.isEmpty ? nil : $0 } ?? pendingEmail
        guard !address.isEmpty else { throw SyncError.needEmail }
        _ = try await Auth.auth().signIn(withEmail: address, link: link)
        forgetPendingEmail()
    }

    /// Signing out keeps the notes on this device.
    func signOut() throws {
        detach()
        try Auth.auth().signOut()
        GIDSignIn.sharedInstance.signOut()
        account = nil
    }

    enum SyncError: Error {
        case badLink, needEmail
    }

    /// The desktop's wording for the common errors (`MESSAGES` in desktop/src/sync/engine.js), else Firebase's own.
    static func message(for error: Error) -> LocalizedStringResource {
        if let e = error as? SyncError {
            switch e {
            case .badLink: return "That sign-in link has expired or was already used. Send a new one."
            case .needEmail: return "Type the email you sent the link to, then try again."
            }
        }
        let ns = error as NSError
        if ns.domain == AuthErrors.domain, let code = AuthErrorCode(rawValue: ns.code) {
            switch code {
            case .invalidEmail: return "That doesn't look like an email address."
            case .weakPassword: return "Use at least 6 characters for the password."
            case .emailAlreadyInUse: return "There's already an account with this email. Sign in instead."
            case .invalidCredential, .wrongPassword: return "That email and password don't match."
            case .userNotFound: return "There's no account with this email yet. Create one instead."
            case .tooManyRequests: return "Too many tries. Wait a minute and try again."
            case .networkError: return "Can't reach the sync service. Check your connection."
            case .invalidActionCode: return "That sign-in link has expired or was already used. Send a new one."
            case .expiredActionCode: return "That sign-in link has expired. Send a new one."
            case .operationNotAllowed: return "This way of signing in isn't switched on for the Firebase project yet."
            case .accountExistsWithDifferentCredential: return "This email already signs in another way. Use that, then you can add Google later."
            default: break
            }
        }
        return "\(error.localizedDescription)"
    }

    /// True when the user closed the Google sheet themselves: not an error worth showing.
    static func isCancel(_ error: Error) -> Bool {
        let ns = error as NSError
        return ns.domain == kGIDSignInErrorDomain && ns.code == GIDSignInError.canceled.rawValue
    }

    // MARK: Syncing

    private func authChanged(_ user: User?) {
        checked = true
        guard let user else { detach(); account = nil; return }
        let next = Account(uid: user.uid, email: user.email ?? "", viaGoogle: user.providerData.contains { $0.providerID == "google.com" })
        if account?.uid == user.uid { account = next; return }
        account = next
        Task { await attach(uid: user.uid) }
    }

    private func attach(uid: String) async {
        detach()
        status = .syncing
        do {
            let cloud = try await fetchAll(uid: uid)
            guard account?.uid == uid else { return }   // signed out while fetching
            let local = store.box
            var box: Box, renamed: [(String, String)] = []
            if let base = loadShadow(uid) {
                // Three-way: what changed in the cloud since we last agreed, on top of what changed here.
                let remote = syncDiff(shadow: base.syncMaps, box: cloud)
                let clash = resolveIdClash(local, remote)
                box = applyRemote(clash.box, remote) ?? clash.box
                renamed = clash.renamed
            } else {
                // First sync of this account on this device: combine, keeping a copy of the box as it was.
                (box, renamed) = mergeFirstSync(local: local, cloud: cloud)
                if box != local && box != cloud { keepCopy(of: local) }
            }
            shadow = cloud.syncMaps
            saveShadow(uid)
            ready = true
            if box != local { store.applySynced(box, renamed: renamed) } else { push() }
            listen(uid: uid)
        } catch {
            status = .failed(String(localized: Self.message(for: error)))
        }
    }

    private func detach() {
        listeners.forEach { $0.remove() }
        listeners = []
        pushTask?.cancel()
        shadow = nil
        ready = false
        status = .off
    }

    private func collection(_ uid: String, _ col: SyncCollection) -> CollectionReference {
        db.collection("users").document(uid).collection(col.rawValue)
    }

    private func fetchAll(uid: String) async throws -> Box {
        var items: [SyncItem] = []
        for col in SyncCollection.allCases {
            let ref = collection(uid, col)
            let snap: QuerySnapshot
            do { snap = try await ref.getDocuments(source: .server) } catch { snap = try await ref.getDocuments(source: .cache) }
            let now = store.now
            items += snap.documents.compactMap { SyncItem(collection: col, json: $0.data(), now: now) }
        }
        return Box(syncItems: items)
    }

    private func listen(uid: String) {
        for col in SyncCollection.allCases {
            // Firestore calls back on the main queue.
            listeners.append(collection(uid, col).addSnapshotListener { [weak self] snap, error in
                MainActor.assumeIsolated { self?.received(snap, error, col, uid) }
            })
        }
    }

    private func received(_ snap: QuerySnapshot?, _ error: Error?, _ col: SyncCollection, _ uid: String) {
        if let error { status = .failed(error.localizedDescription); return }
        guard let snap, shadow != nil, account?.uid == uid else { return }
        // Our own writes come back first as pending; only changes made elsewhere matter here.
        let now = store.now
        let changes: [SyncChange] = snap.documentChanges.filter { !$0.document.metadata.hasPendingWrites }.compactMap { c in
            if c.type == .removed { return .delete(col, id: c.document.documentID) }
            return SyncItem(collection: col, json: c.document.data(), now: now).map(SyncChange.set)
        }
        if !snap.metadata.hasPendingWrites, status == .syncing { status = .synced }
        guard !changes.isEmpty else { return }
        for c in changes {
            switch c {
            case .delete(let col, let id): shadow?[col]?[id] = nil
            case .set(let item): shadow?[item.collection, default: [:]][item.docId] = item
            }
        }
        saveShadow(uid)
        let clash = resolveIdClash(store.box, changes)
        if let box = applyRemote(clash.box, changes) { store.applySynced(box, renamed: clash.renamed) }
        else if !clash.renamed.isEmpty { store.applySynced(clash.box, renamed: clash.renamed) }
        status = .synced
    }

    private func schedulePush() {
        pushTask?.cancel()
        pushTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            self?.push()
        }
    }

    private func push() {
        guard ready, let uid = account?.uid, let shadow else { return }
        let box = store.box
        let ops = syncDiff(shadow: shadow, box: box)
        guard !ops.isEmpty else { if status != .synced { status = .synced }; return }
        status = .syncing
        for start in stride(from: 0, to: ops.count, by: 400) {   // Firestore allows 500 writes per batch
            let batch = db.batch()
            for op in ops[start..<min(start + 400, ops.count)] {
                let ref = collection(uid, op.collection).document(op.docId)
                switch op {
                case .set(let item): batch.setData(item.json(), forDocument: ref)
                case .delete: batch.deleteDocument(ref)
                }
            }
            // Offline, this completes once the device is back online; the write is already queued on disk.
            batch.commit { [weak self] error in
                let message = error?.localizedDescription
                MainActor.assumeIsolated { self?.status = message.map { .failed($0) } ?? .synced }
            }
        }
        self.shadow = box.syncMaps
        saveShadow(uid)
    }

    // MARK: On this device

    private func shadowURL(_ uid: String) -> URL { URL.applicationSupportDirectory.appending(path: "sync-shadow-\(uid).json") }

    private func loadShadow(_ uid: String) -> Box? {
        (try? Data(contentsOf: shadowURL(uid))).flatMap { try? JSONDecoder().decode(Box.self, from: $0) }
    }

    private func saveShadow(_ uid: String) {
        guard let shadow else { return }
        let box = Box(syncItems: shadow.values.flatMap { Array($0.values) })
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? JSONEncoder().encode(box).write(to: shadowURL(uid), options: .atomic)
    }

    private func keepCopy(of box: Box) {
        let day = Date().formatted(.iso8601.year().month().day())
        let url = URL.applicationSupportDirectory.appending(path: "slipbox.before-sync-\(day).json")
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: url.path()), let data = try? encodeBackup(box, exportedAt: Date()) { try? data.write(to: url) }
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

private extension UIViewController {
    /// Google's sheet must be presented from whatever is on top (Settings is itself a sheet).
    var topmost: UIViewController { presentedViewController?.topmost ?? self }
}
