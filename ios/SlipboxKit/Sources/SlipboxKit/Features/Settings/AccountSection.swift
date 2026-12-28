import SwiftUI
import FirebaseCore

/// Settings → "Account & sync", mirroring the desktop's `Account` (desktop/src/ui/Overlays.jsx) with the same copy,
/// worded for devices. Left out entirely when the build has no Firebase settings (ios/SYNC.md, section 5).
struct AccountSection: View {
    @Environment(FirebaseSync.self) private var sync

    private enum Mode { case link, password }
    private enum Action { case google, link, paste, signIn, signUp, reset }

    @State private var mode: Mode = .link
    @State private var sent = false
    @State private var email = ""
    @State private var password = ""
    @State private var pasted = ""
    @State private var busy: Action?
    @State private var error: LocalizedStringResource?
    @State private var info: LocalizedStringResource?

    var body: some View {
        if FirebaseSync.isConfigured, sync.checked || sync.account != nil {
            Section {
                if let account = sync.account { signedIn(account) } else { signedOut }
                if let error {
                    Text(error)
                        .typeStyle(.supporting)
                        .foregroundStyle(.token(.accent))
                        .accessibilityAddTraits(.isStaticText)
                } else if let info {
                    Text(info)
                        .typeStyle(.supporting)
                        .foregroundStyle(.token(.ink3))
                }
            } header: {
                Text("Account & sync")
                    .typeStyle(.sectionLabel)
                    .foregroundStyle(.token(.muted))
                    .accessibilityAddTraits(.isHeader)
            }
            .onAppear { if email.isEmpty { email = sync.pendingEmail; sent = !email.isEmpty } }
        }
    }

    // MARK: Signed in

    private func signedIn(_ account: FirebaseSync.Account) -> some View {
        Group {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: account.email)
                        .typeStyle(.controlStrong)
                        .foregroundStyle(.token(.ink))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    HStack(spacing: 6) {
                        Circle().fill(statusColor).frame(width: 7, height: 7)
                        Text(statusText)
                        Text(verbatim: "·")
                        Text(account.viaGoogle ? "Signed in with Google" : "Signed in with email")
                    }
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.ink4))
                    .accessibilityElement(children: .combine)
                }
                Spacer(minLength: 0)
                Button("Sign out") {
                    do { try sync.signOut(); error = nil; info = nil } catch { self.error = FirebaseSync.message(for: error) }
                }
                .typeStyle(.control)
                .foregroundStyle(.token(.ink3))
                .buttonStyle(.bordered)
            }
            .frame(minHeight: 44)
            Text("Every device signed in to this account shares the same slip-box. Signing out keeps the notes on this device.")
                .typeStyle(.supporting)
                .foregroundStyle(.token(.ink4))
            if case .failed(let message) = sync.status {
                Text(verbatim: message)
                    .typeStyle(.supporting)
                    .foregroundStyle(.token(.accent))
            }
        }
    }

    private var statusColor: Color {
        switch sync.status {
        case .synced: .token(.green)
        case .failed: .token(.accent)
        case .syncing, .off: .token(.faint)
        }
    }

    private var statusText: LocalizedStringResource {
        switch sync.status {
        case .synced: "Synced"
        case .failed: "Couldn't sync"
        case .syncing, .off: "Syncing…"
        }
    }

    // MARK: Signed out

    @ViewBuilder
    private var signedOut: some View {
        Text("Sign in to keep your slip-box in sync across your devices. Your notes stay on this device too.")
            .typeStyle(.supporting)
            .foregroundStyle(.token(.ink3))
        if hasGoogle {
            Button { run(.google) { try await sync.signInWithGoogle() } } label: {
                Text(busy == .google ? "Finishing sign-in…" : "Continue with Google")
            }
            .typeStyle(.controlStrong)
            .foregroundStyle(.token(.ink))
            .disabled(busy != nil)
        }
        if sent && mode == .link {
            linkSent
        } else {
            form
        }
    }

    @ViewBuilder
    private var form: some View {
        TextField("you@example.com", text: $email, prompt: Placeholder("you@example.com"))
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityLabel(Text("Email"))
            .typeStyle(.control)
        if mode == .password {
            SecureField("Password", text: $password, prompt: Placeholder("Password"))
                .textContentType(.password)
                .typeStyle(.control)
                .onSubmit { signIn() }
            Button { signIn() } label: { Text(busy == .signIn ? "Signing in…" : "Sign in") }
                .typeStyle(.controlStrong)
                .foregroundStyle(.token(.accent))
                .disabled(busy != nil)
            Button {
                run(.signUp) { try await sync.signUp(email: email, password: password) }
            } label: { Text(busy == .signUp ? "Creating…" : "Create account") }
                .typeStyle(.control)
                .foregroundStyle(.token(.ink))
                .disabled(busy != nil)
            Button {
                run(.reset) {
                    try await sync.resetPassword(email: email)
                    info = "We sent a password reset email. Follow it, then sign in here."
                }
            } label: { Text(busy == .reset ? "Sending…" : "Forgot password?") }
                .typeStyle(.control)
                .foregroundStyle(.token(.ink3))
                .disabled(busy != nil)
            Button("Email me a link instead") { mode = .link; clearMessages() }
                .typeStyle(.control)
                .foregroundStyle(.token(.ink4))
        } else {
            Button { sendLink() } label: { Text(busy == .link ? "Sending…" : "Email me a sign-in link") }
                .typeStyle(.controlStrong)
                .foregroundStyle(.token(.accent))
                .disabled(busy != nil)
            Button("Use a password instead") { mode = .password; clearMessages() }
                .typeStyle(.control)
                .foregroundStyle(.token(.ink4))
        }
    }

    @ViewBuilder
    private var linkSent: some View {
        Text("Check your inbox")
            .typeStyle(.controlStrong)
            .foregroundStyle(.token(.ink))
        Text("We sent a sign-in link to \(email). Open it on this iPhone, or copy the link and paste it here:")
            .typeStyle(.supporting)
            .foregroundStyle(.token(.ink3))
        TextField("Paste the link from the email", text: $pasted, prompt: Placeholder("Paste the link from the email"))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .keyboardType(.URL)
            .accessibilityLabel(Text("Sign-in link"))
            .typeStyle(.control)
        Button {
            run(.paste) { try await sync.completeEmailLink(pasted, email: email); pasted = "" }
        } label: { Text(busy == .paste ? "Signing in…" : "Sign in") }
            .typeStyle(.controlStrong)
            .foregroundStyle(.token(.accent))
            .disabled(busy != nil || pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        Button("Use a different email") {
            sent = false
            sync.forgetPendingEmail()
            clearMessages()
        }
        .typeStyle(.control)
        .foregroundStyle(.token(.ink4))
        Button { sendLink() } label: { Text(busy == .link ? "Sending…" : "Send again") }
            .typeStyle(.control)
            .foregroundStyle(.token(.ink))
            .disabled(busy != nil)
    }

    // MARK: Actions

    private var hasGoogle: Bool { !FirebaseSync.emulator && FirebaseApp.app()?.options.clientID != nil }

    private func signIn() {
        run(.signIn) { try await sync.signIn(email: email, password: password) }
    }

    private func sendLink() {
        run(.link) {
            try await sync.sendEmailLink(to: email)
            sent = true
        }
    }

    private func clearMessages() { error = nil; info = nil }

    private func run(_ action: Action, _ work: @escaping @MainActor () async throws -> Void) {
        clearMessages()
        busy = action
        Task {
            defer { busy = nil }
            do {
                try await work()
                password = ""
            } catch {
                if !FirebaseSync.isCancel(error) { self.error = FirebaseSync.message(for: error) }
            }
        }
    }
}
