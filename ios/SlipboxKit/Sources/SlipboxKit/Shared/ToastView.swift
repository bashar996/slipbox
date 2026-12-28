import SwiftUI

/// The one custom toast: a dark capsule with a message and at most one action, shown for about five
/// seconds (handover section 10). It sits on one side of the fold, never across it: on the upper half
/// in tabletop, and on the trailing page in book posture.
struct ToastOverlay: View {
    @Environment(BoxStore.self) private var store
    @Environment(\.posture) private var posture
    @Environment(\.foldFrame) private var fold
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.toolbarVerticalEdge) private var verticalBarEdge

    var body: some View {
        GeometryReader { proxy in
            // The fold is in global coordinates: bring it into this view's.
            let origin = proxy.frame(in: .global).origin
            let area = Self.area(in: proxy.frame(in: .local), posture: posture,
                                 fold: fold?.offsetBy(dx: -origin.x, dy: -origin.y))
            ZStack(alignment: .bottom) {
                Color.clear
                if let toast = store.toast {
                    ToastCapsule(toast: toast)
                        .id(toast.id)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                        // Clear of a horizontal tab bar; the vertical strip leaves the bottom free.
                        .padding(.bottom, verticalBarEdge == nil ? 72 : 12)
                }
            }
            .frame(width: area.width, height: area.height)
            .offset(x: area.minX, y: area.minY)
        }
        .animation(.timingCurve(0.2, 0.75, 0.2, 1, duration: 0.3), value: store.toast?.id)
    }

    /// The part of the window the toast may use.
    static func area(in bounds: CGRect, posture: Posture, fold: CGRect?) -> CGRect {
        guard let fold else { return bounds }
        switch posture {
        case .tabletop: return CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: max(0, fold.minY - bounds.minY))
        case .book: return CGRect(x: fold.maxX, y: bounds.minY, width: max(0, bounds.maxX - fold.maxX), height: bounds.height)
        default: return bounds
        }
    }
}

private struct ToastCapsule: View {
    let toast: BoxStore.Toast
    @Environment(BoxStore.self) private var store

    var body: some View {
        HStack(spacing: 14) {
            Text(toast.message)
                .typeStyle(.control)
                .foregroundStyle(.token(.paper))
                .fixedSize(horizontal: false, vertical: true)
            if let label = toast.actionLabel {
                Button {
                    store.runToastAction()
                } label: {
                    Text(label).typeStyle(.controlStrong).foregroundStyle(.token(.paper))
                        .underline()
                        .frame(minHeight: 44)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 6)
        .frame(minHeight: 48)
        .background(.token(.ink), in: .rect(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 17, y: 14)
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: toast.actionLabel.map { Text($0) } ?? Text(verbatim: "")) {
            if toast.actionLabel != nil { store.runToastAction() }
        }
        .onAppear {
            AccessibilityNotification.Announcement(String(localized: toast.message)).post()
        }
    }
}

/// "Couldn't save your last change on this device. Storage may be full." with "Download a backup".
struct SaveErrorBanner: View {
    var downloadBackup: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text("Couldn't save your last change on this device. Storage may be full.")
                .typeStyle(.supporting)
                .foregroundStyle(.token(.accentInk))
            Spacer(minLength: 0)
            Button("Download a backup", action: downloadBackup)
                .buttonStyle(.slipboxGhost)
        }
        .padding(12)
        .background(.token(.accent).opacity(0.12), in: .rect(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 12)
    }
}
