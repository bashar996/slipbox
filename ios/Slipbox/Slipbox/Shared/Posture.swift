import SwiftUI

/// The device posture as the layout sees it (handover section 6). Derived only from the size class,
/// the container's proportions and the fold's reserved region; never from the screen size.
enum Posture: Equatable {
    /// Compact width: the Duo outer display and every other iPhone.
    case compact
    /// Regular width, open flat, landscape.
    case open
    /// Regular width, open flat, portrait: page B above page A.
    case portrait
    /// Partly folded like a book: two equal pages either side of a vertical fold.
    case book
    /// Partly folded flat on a table: page B on the upper half, page A on the lower.
    case tabletop

    var isRegular: Bool { self != .compact }
    /// Page B sits above page A rather than beside it.
    var stacksVertically: Bool { self == .portrait || self == .tabletop }
}

extension EnvironmentValues {
    @Entry var posture: Posture = .compact
    /// The fold, in global coordinates, when the device is partly folded.
    @Entry var foldFrame: CGRect?
}

/// Reads the posture at the root and publishes it to the environment.
struct PostureReader<Content: View>: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { proxy in
            let fold = proxy.reservedRegions(kind: .division).first { $0.isActive }
            let posture = Self.posture(sizeClass: sizeClass, accessibility: dynamicTypeSize.isAccessibilitySize,
                                       size: proxy.size, fold: fold?.frame)
            content
                .environment(\.posture, posture)
                // In global coordinates, as its readers measure themselves. The region comes relative to
                // this reader, which sits inside the safe area while the content extends under it.
                .environment(\.foldFrame, fold.map { $0.frame.offsetBy(dx: proxy.frame(in: .global).minX, dy: proxy.frame(in: .global).minY) })
        }
    }

    static func posture(sizeClass: UserInterfaceSizeClass?, accessibility: Bool, size: CGSize, fold: CGRect?) -> Posture {
        // At accessibility text sizes, regular width falls back to one page at a time (section 9).
        guard sizeClass == .regular, !accessibility else { return .compact }
        if let fold {
            return fold.width > fold.height ? .tabletop : .book
        }
        return size.height > size.width ? .portrait : .open
    }
}
