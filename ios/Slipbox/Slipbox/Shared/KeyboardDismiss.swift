import SwiftUI
import UIKit

/// Ways to put the keyboard away, on every screen:
/// - a bar above the keyboard with a Done button, shown only while the keyboard is up;
/// - tapping anywhere outside a text field (the tap still reaches whatever was tapped);
/// - dragging a scrolling page down (each screen's `.scrollDismissesKeyboard`).
///
/// Apply `.keyboardDismissControls()` once to the root view and once to each sheet's root: a sheet
/// covers the root's bar, so it needs its own.
extension View {
    func keyboardDismissControls() -> some View { modifier(KeyboardDismissControls()) }

    /// Taps in this view leave the keyboard up (formatting controls, the [[ suggestions).
    func keepsKeyboard() -> some View { modifier(KeepsKeyboard()) }
}

private struct KeepsKeyboard: ViewModifier {
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { TapOutsideDelegate.shared.keep[id] = $0 }
            .onDisappear { TapOutsideDelegate.shared.keep[id] = nil }
    }
}

/// Ends editing in the whole app, whichever field has the keyboard.
@MainActor func dismissKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

extension EnvironmentValues {
    /// How tall the Done bar above the keyboard is, or 0 while the keyboard is down. The split pages
    /// don't take the bar's safe-area inset, so they pad themselves by this much instead.
    @Entry var keyboardBarHeight: CGFloat = 0
}

private struct KeyboardDismissControls: ViewModifier {
    @State private var keyboardShown = false
    @State private var barHeight: CGFloat = 0

    func body(content: Content) -> some View {
        content
            // Passed down to every scrolling view inside; a screen's own setting still wins.
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if keyboardShown {
                    KeyboardDoneBar()
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
                }
            }
            .environment(\.keyboardBarHeight, keyboardShown ? barHeight : 0)
            .background { TapOutsideToDismiss().frame(width: 0, height: 0).accessibilityHidden(true) }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                keyboardShown = true
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                keyboardShown = false
            }
            // A fold can move the keyboard off screen without a hide notification.
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidChangeFrameNotification)) { note in
                guard let end = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
                      let screen = note.object as? UIScreen else { return }
                let onScreen = end.height > 0 && end.intersection(screen.bounds).height > 1
                if keyboardShown != onScreen { keyboardShown = onScreen }
            }
    }
}

/// The thin bar that sits on top of the keyboard: formatting while a note's body has the keyboard
/// (unless the page shows its own rail), and Done on the trailing side.
private struct KeyboardDoneBar: View {
    @Environment(AppState.self) private var app

    var body: some View {
        HStack(spacing: 0) {
            if let editor = app.barEditor, editor.isFocused {
                FormattingBarItems(controller: editor)
                Divider().frame(height: 24)
            } else {
                Spacer(minLength: 0)
            }
            Button {
                dismissKeyboard()
            } label: {
                Label("Done", systemImage: "keyboard.chevron.compact.down")
                    .labelStyle(.titleAndIcon)
                    .typeStyle(.controlStrong)
                    .foregroundStyle(.token(.accent))
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Hide keyboard"))
        }
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
        .keepsKeyboard()
    }
}

/// Adds one tap recognizer to the window that ends editing when a tap lands outside any text field or
/// text view. It never cancels the tap, so buttons and rows still work, and it ignores taps inside
/// text inputs so moving between fields or placing the cursor still works.
private struct TapOutsideToDismiss: UIViewRepresentable {
    func makeUIView(context: Context) -> InstallerView { InstallerView() }
    func updateUIView(_ uiView: InstallerView, context: Context) {}

    final class InstallerView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let window else { return }
            let name = "slipbox.tapOutsideToDismissKeyboard"
            if window.gestureRecognizers?.contains(where: { $0.name == name }) == true { return }
            let tap = UITapGestureRecognizer(target: TapOutsideDelegate.shared, action: #selector(TapOutsideDelegate.tapped(_:)))
            tap.name = name
            tap.cancelsTouchesInView = false
            tap.delaysTouchesBegan = false
            tap.delaysTouchesEnded = false
            tap.delegate = TapOutsideDelegate.shared
            window.addGestureRecognizer(tap)
        }
    }
}

@MainActor
private final class TapOutsideDelegate: NSObject, UIGestureRecognizerDelegate {
    static let shared = TapOutsideDelegate()
    /// Areas, in window coordinates, where a tap leaves the keyboard up.
    var keep: [UUID: CGRect] = [:]

    @objc func tapped(_ recognizer: UITapGestureRecognizer) {
        recognizer.view?.endEditing(true)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if let window = touch.window {
            let p = touch.location(in: window)
            if keep.values.contains(where: { $0.contains(p) }) { return false }
        }
        var view = touch.view
        while let v = view {
            if v is UITextField || v is UITextView || v is UISearchBar { return false }
            view = v.superview
        }
        return true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}
