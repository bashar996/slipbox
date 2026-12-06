# Sync for the iPhone app (Firebase): the plan for the Mac session

**Status.** The sync *rules* are done and tested in `SlipboxCore/Sources/SlipboxCore/Sync.swift`: 10 tests, including one that reads every document the desktop app writes. The rules are shared exactly with the desktop app (`desktop/src/sync/model.js`).

What's left needs Xcode, so it's written down here: the Firebase packages, the sign-in UI, and the small engine that connects Firestore to `BoxStore`. **The Swift below was written without a compiler.** Build it, fix what doesn't compile, and check each API name against the current Firebase and GoogleSignIn SDKs. The behaviour must match the desktop app's `desktop/src/sync/engine.js`, which is tested end to end.

## What must match the desktop app

- **Firestore layout.** `users/{uid}/{collection}/{docId}`, where `collection` is `notes`, `fleeting`, `sources`, `lit`, `index` or `projects`. `docId` is the item's `id`; for `index` it's the term through `encodeURIComponentJS`. `SyncItem.docId` already does this.
- **Document contents.** The item's JSON, exactly as in a backup. Write `SyncItem.json()`; read with `SyncItem(collection:json:now:)`.
- **Merging.** `mergeFirstSync` on an account's first sync on this device. After that, a three-way merge against the stored shadow: `syncDiff(shadow:box:)` for both directions, then `resolveIdClash` and `applyRemote`. Never write a rule of your own here: call the core.
- **The shadow.** The last state both sides agreed on, stored per account on the device (as a `Box`, via `Box(syncItems:)`).

## 1. Firebase project

Follow `desktop/FIREBASE.md`, steps 1 to 4 (the same project as the desktop). Then, in the Firebase console:

1. **Project settings → Your apps → Add app → iOS.** Bundle ID `app.slipbox.Slipbox`.
2. Download **`GoogleService-Info.plist`** and put it in `ios/Slipbox/Slipbox/`. `.gitignore` keeps it out of GitHub; the `Slipbox` sources path in `project.yml` picks it up.
3. Google sign-in on iOS uses the iOS client Firebase creates. Its reversed client ID (`REVERSED_CLIENT_ID` in the plist) must be a URL scheme (step 2 below).

## 2. `project.yml`

Add the packages and link them to the app target, then run `xcodegen`. Use the current major versions; check the release notes.

```yaml
packages:
  SlipboxCore:
    path: ../SlipboxCore
  Firebase:
    url: https://github.com/firebase/firebase-ios-sdk
    from: 12.0.0
  GoogleSignIn:
    url: https://github.com/google/GoogleSignIn-iOS
    from: 9.0.0

targets:
  Slipbox:
    dependencies:
      - package: SlipboxCore
      - package: Firebase
        product: FirebaseAuth
      - package: Firebase
        product: FirebaseFirestore
      - package: GoogleSignIn
        product: GoogleSignIn
    info:
      properties:
        CFBundleURLTypes:
          - CFBundleURLSchemes: [REVERSED_CLIENT_ID from GoogleService-Info.plist]
```

The email-link sign-in also needs **Associated Domains** (`applinks:PROJECT_ID.firebaseapp.com`), which needs a **paid Apple Developer account**. Without one, leave it out: the app's "paste the link" field still works (step 5).

## 3. `BoxStore`: one hook in, one way back

```swift
// In BoxStore
@ObservationIgnored var onChange: ((Box) -> Void)?

// update(_:) and replace(with:) call it after changing the box:
//     onChange?(box)

/// A box changed on another device. Saves it; any local renames go back out through onChange.
func applySynced(_ newBox: Box, renamed: [(String, String)]) {
    box = newBox
    scheduleSave()
    onChange?(box)
    for (from, to) in renamed { showToast("Two devices filed \(from) at once. This one's note is now \(to).") }
}
```

Keep the open note valid after `applySynced`. `AppState` holds the current note; if it was renamed, follow it to the new ID, and if it's gone, open the first live note.

## 4. `Sync/FirebaseSync.swift`

```swift
import Foundation
import Observation
import UIKit
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import GoogleSignIn
import SlipboxCore

/// Keeps the box in step with Firestore, like the desktop app's engine.js.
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
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in self?.authChanged(user) }
        }
    }

    // MARK: Signing in

    func signUp(email: String, password: String) async throws { _ = try await Auth.auth().createUser(withEmail: email, password: password) }
    func signIn(email: String, password: String) async throws { _ = try await Auth.auth().signIn(withEmail: email, password: password) }
    func resetPassword(email: String) async throws { try await Auth.auth().sendPasswordReset(withEmail: email) }

    func signInWithGoogle() async throws {
        guard let clientID = FirebaseApp.app()?.options.clientID,
              let root = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController }).first
        else { return }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: root)
        guard let idToken = result.user.idToken?.tokenString else { return }
        try await Auth.auth().signIn(with: GoogleAuthProvider.credential(withIDToken: idToken, accessToken: result.user.accessToken.tokenString))
    }

    /// The link opens the app through Associated Domains; without them, paste it (completeEmailLink).
    func sendEmailLink(to email: String) async throws {
        let projectID = FirebaseApp.app()?.options.projectID ?? ""
        let s = ActionCodeSettings()
        s.handleCodeInApp = true
        s.url = URL(string: "https://\(projectID).firebaseapp.com/finishSignIn")
        s.setIOSBundleID(Bundle.main.bundleIdentifier ?? "app.slipbox.Slipbox")
        s.linkDomain = "\(projectID).firebaseapp.com"   // Hosting domain for email links; confirm the property name in the SDK
        try await Auth.auth().sendSignInLink(toEmail: email, actionCodeSettings: s)
        UserDefaults.standard.set(email, forKey: Self.emailKey)
    }
    var pendingEmail: String { UserDefaults.standard.string(forKey: Self.emailKey) ?? "" }

    func completeEmailLink(_ link: String, email: String? = nil) async throws {
        guard Auth.auth().isSignIn(withEmailLink: link) else { throw SyncError.badLink }
        let address = email ?? pendingEmail
        guard !address.isEmpty else { throw SyncError.needEmail }
        _ = try await Auth.auth().signIn(withEmail: address, link: link)
        UserDefaults.standard.removeObject(forKey: Self.emailKey)
    }

    /// Signing out keeps the notes on this device.
    func signOut() throws {
        detach()
        try Auth.auth().signOut()
        GIDSignIn.sharedInstance.signOut()
        account = nil
    }

    enum SyncError: LocalizedError {
        case badLink, needEmail
        var errorDescription: String? {
            switch self {
            case .badLink: "That sign-in link has expired or was already used. Send a new one."
            case .needEmail: "Type the email you sent the link to, then try again."
            }
        }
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
            ready = true
            if box != local { store.applySynced(box, renamed: renamed) } else { push() }
            listen(uid: uid)
        } catch {
            status = .failed(error.localizedDescription)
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
            items += snap.documents.compactMap { SyncItem(collection: col, json: $0.data(), now: store.now) }
        }
        return Box(syncItems: items)
    }

    private func listen(uid: String) {
        for col in SyncCollection.allCases {
            listeners.append(collection(uid, col).addSnapshotListener { [weak self] snap, error in
                Task { @MainActor in self?.received(snap, error, col, uid) }
            })
        }
    }

    private func received(_ snap: QuerySnapshot?, _ error: Error?, _ col: SyncCollection, _ uid: String) {
        if let error { status = .failed(error.localizedDescription); return }
        guard let snap, shadow != nil else { return }
        // Our own writes come back first as pending; only changes made elsewhere matter here.
        let changes: [SyncChange] = snap.documentChanges.filter { !$0.document.metadata.hasPendingWrites }.compactMap { c in
            if c.type == .removed { return .delete(col, id: c.document.documentID) }
            return SyncItem(collection: col, json: c.document.data(), now: store.now).map(SyncChange.set)
        }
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
        guard !ops.isEmpty else { status = .synced; return }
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
                Task { @MainActor in self?.status = error.map { .failed($0.localizedDescription) } ?? .synced }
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
        try? JSONEncoder().encode(box).write(to: shadowURL(uid), options: .atomic)
    }
    private func keepCopy(of box: Box) {
        let url = URL.applicationSupportDirectory.appending(path: "slipbox.before-sync-\(Date().formatted(.iso8601.year().month().day())).json")
        if !FileManager.default.fileExists(atPath: url.path()), let data = try? encodeBackup(box, exportedAt: Date()) { try? data.write(to: url) }
    }
}
```

## 5. Wiring and the UI

**`SlipboxApp`:** create the sync alongside the store, put it in the environment, start it, and pass links to it.

```swift
@State private var store: BoxStore
@State private var sync: FirebaseSync
init() { let s = BoxStore(); _store = State(initialValue: s); _sync = State(initialValue: FirebaseSync(store: s)) }
// on the root view:
//   .environment(sync)
//   .task { sync.start() }
//   .onOpenURL { url in
//       if GIDSignIn.sharedInstance.handle(url) { return }
//       Task { try? await sync.completeEmailLink(url.absoluteString) }
//   }
```

**Settings → "Account & sync"**, the first section, mirroring the desktop's Settings (`desktop/src/ui/Overlays.jsx`, `Account`). Use the same copy:

- **Signed out:**
  - "Sign in to keep your slip-box in sync across your devices. Your notes stay on this device too."
  - "Continue with Google"
  - An email field and "Email me a sign-in link"
  - "Use a password instead", which shows the password field with "Sign in", "Create account" and "Forgot password?"
- **Link sent:** "Check your inbox", "We sent a sign-in link to …", a field to paste the link, "Use a different email" and "Send again".
- **Signed in:** the email, "Synced" / "Syncing…" / "Couldn't sync" with a dot (green `.token(.green)`, faint, accent), "Signed in with Google" or "Signed in with email", "Sign out", and "Every device signed in to this account shares the same slip-box. Signing out keeps the notes on this device."
- **Not configured** (no plist): leave the section out.
- **Errors:** show Firebase's `localizedDescription`, or map the common codes to the desktop's wording (`MESSAGES` in `desktop/src/sync/engine.js`).

Add every new string to `Localizable.xcstrings` with an Arabic translation marked "needs review", as section 12 of the handover asks. The Settings "Your data" text should say the notes also sync while signed in. "Delete all notes" should say it deletes them on every device signed in to the account.

## 6. Checking it

1. **Phone and desktop through the emulators.** From the repository root:
   ```bash
   cd desktop && npx firebase-tools@15 emulators:start --only auth,firestore --project demo-slipbox --config firebase/firebase.json
   ```
   In a second terminal: `cd desktop && npm run build && SLIPBOX_FIREBASE_EMULATOR=127.0.0.1 npx electron .`

   Run the app in the simulator with the launch argument `-SlipboxFirebaseEmulator`. In Xcode: Product → Scheme → Edit Scheme → Run → Arguments. Sign in with the same email and password on both, then check that:
   - the first sync combines the two boxes
   - an edit, a new slip and a delete each travel both ways
   - a change made while one side is closed arrives when it reopens
2. **Clashing IDs.** File a note behind 2a on each side while one is offline; both notes are kept, one as 2a4.
3. **The real project, on your phone.** Put `GoogleService-Info.plist` in place and sign in with the same account as the desktop app.
