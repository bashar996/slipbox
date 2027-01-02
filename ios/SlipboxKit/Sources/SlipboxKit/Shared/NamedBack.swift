import SwiftUI
import UIKit

extension View {
    /// For a pushed page: gives the system's Back button its name. On the Duo's rail the button reaches
    /// VoiceOver without one, whatever the title of the screen under it. It stays the system's button, so
    /// swiping back still works, which a Back of our own would turn off.
    func namedBack() -> some View {
        background { BackNamer().accessibilityHidden(true) }
    }
}

private struct BackNamer: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Namer { Namer() }
    func updateUIViewController(_ namer: Namer, context: Context) { namer.nameBack() }

    final class Namer: UIViewController {
        private weak var named: UINavigationItem?
        private var watch: NSKeyValueObservation?

        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
            view.backgroundColor = .clear
        }

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            nameBack()
        }

        /// The Back button belongs to the screen under this one.
        func nameBack() {
            guard let stack = navigationController?.viewControllers,
                  let page = stack.firstIndex(where: { sequence(first: self as UIViewController, next: \.parent).contains($0) }),
                  page > 0 else { return }
            let item = stack[page - 1].navigationItem
            if item.backBarButtonItem?.accessibilityLabel == nil {
                // No title: the button stays the arrow alone, and the name is for VoiceOver.
                let back = UIBarButtonItem(title: "", style: .plain, target: nil, action: nil)
                back.accessibilityLabel = String(localized: "Back")
                item.backBarButtonItem = back
            }
            guard named !== item else { return }
            named = item
            // SwiftUI clears it when it sets up the screen underneath after this one: when the app opens
            // straight onto this page, or folds with it open. Put it back.
            watch = item.observe(\.backBarButtonItem) { [weak self] item, _ in
                MainActor.assumeIsolated {
                    guard item.backBarButtonItem == nil else { return }
                    DispatchQueue.main.async { self?.nameBack() }
                }
            }
        }
    }
}
