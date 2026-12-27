import SwiftUI

/// Where each app sits on the shelf, from the window's size alone (never the device's name).
///
/// Wider than tall: four upright spines; the closed ones 158 pt wide on the open iPhone Duo and the open
/// one takes the rest. Taller than wide, or at accessibility text sizes: four bands; the closed ones
/// 92 pt on the folded Duo, 118 pt on the open Duo upright and 84 pt on a normal iPhone. The first and
/// last also take the safe area at their edge, so colour runs under the status bar.
struct ShelfLayout: Equatable {
    enum Kind { case spines, bands }

    let kind: Kind
    let size: CGSize
    let safe: EdgeInsets
    /// A closed app's width (spines) or height (bands), without safe areas.
    let closed: CGFloat

    init(size: CGSize, safe: EdgeInsets, accessibilityText: Bool) {
        self.size = size
        self.safe = safe
        if size.width > size.height, !accessibilityText {
            kind = .spines
            closed = min(158, (size.width * 0.166).rounded())
        } else {
            kind = .bands
            closed = size.width >= 600 ? 118 : size.width >= 440 ? 92 : 84
        }
    }

    /// The open app's width (spines) or height (bands), without safe areas.
    var open: CGFloat {
        switch kind {
        case .spines: max(closed, size.width - 3 * closed - safe.leading - safe.trailing)
        case .bands: max(closed, size.height - 3 * closed - safe.top - safe.bottom)
        }
    }

    /// The extra at the start and end of the shelf: the safe area at those edges.
    private var leadExtra: CGFloat { kind == .spines ? safe.leading : safe.top }
    private var trailExtra: CGFloat { kind == .spines ? safe.trailing : safe.bottom }

    private func extent(_ index: Int, open openIndex: Int) -> CGFloat {
        (index == openIndex ? open : closed) + (index == 0 ? leadExtra : 0) + (index == 3 ? trailExtra : 0)
    }

    /// The app's frame in left-to-right order; the shelf mirrors it for right-to-left languages.
    func frame(of index: Int, open openIndex: Int) -> CGRect {
        let start = (0..<index).reduce(CGFloat(0)) { $0 + extent($1, open: openIndex) }
        let length = extent(index, open: openIndex)
        switch kind {
        case .spines: return CGRect(x: start, y: 0, width: length, height: size.height)
        case .bands: return CGRect(x: 0, y: start, width: size.width, height: length)
        }
    }

    /// The size an app's panel is laid out at: its open size, so it slides out rather than reflowing.
    func panelSize(of index: Int) -> CGSize {
        frame(of: index, open: index).size
    }

    /// Insets for what is drawn inside an app: the safe areas at the edges it touches.
    func insets(of index: Int) -> EdgeInsets {
        switch kind {
        case .spines:
            EdgeInsets(top: safe.top, leading: index == 0 ? safe.leading : 0,
                       bottom: safe.bottom, trailing: index == 3 ? safe.trailing : 0)
        case .bands:
            EdgeInsets(top: index == 0 ? safe.top : 0, leading: safe.leading,
                       bottom: index == 3 ? safe.bottom : 0, trailing: safe.trailing)
        }
    }

    /// The open iPhone Duo, or anything as roomy: bigger titles.
    var roomy: Bool {
        kind == .spines ? size.height >= 600 : size.width >= 600
    }
}
