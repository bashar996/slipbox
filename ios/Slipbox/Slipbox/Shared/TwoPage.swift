import SwiftUI

/// The two-page container (handover section 6). Page A is context, page B is focus.
///
/// In regular width it is a split `ArrangementView`: side by side when the space is wider than it is
/// tall (A on the leading side, so it swaps sides in Arabic), and B above A when it is taller (inner
/// portrait and tabletop). The arrangement adapts to the fold's reserved region, so in book posture
/// the pages sit either side of the fold. Navigation stays outside it, in each tab's stack.
///
/// In compact width each tab composes its own single page, so this view is only used in regular width.
struct TwoPage<A: View, B: View>: View {
    @Environment(\.posture) private var posture
    /// Equal pages open flat, for two things side by side (the face-off), instead of a context column.
    var balanced = false
    @ViewBuilder var pageA: A
    @ViewBuilder var pageB: B

    var body: some View {
        Group {
            if posture.stacksVertically {
                ArrangementView {
                    pageB.page(.b)
                } secondary: {
                    pageA.page(.a)
                }
            } else {
                ArrangementView {
                    pageA.page(.a)
                        // Open flat, page A is the narrower context column. Folded, the system splits at the fold.
                        .splitArrangementLayoutRatio(posture == .open && !balanced ? 0.34 : nil)
                } secondary: {
                    pageB.page(.b)
                }
            }
        }
        .arrangementViewStyle(.split)
    }
}

extension View {
    /// Places content on page A or page B: the page surface with its hairline, inset from the edges.
    func page(_ page: PageSurface) -> some View {
        modifier(PageModifier(surface: page))
    }
}

private struct PageModifier: ViewModifier {
    let surface: PageSurface
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.keyboardBarHeight) private var keyboardBarHeight

    func body(content: Content) -> some View {
        // Reduce Transparency and Increase Contrast make the pages opaque (section 9).
        let opaque = reduceTransparency || contrast == .increased
        let fill: Color = opaque ? (surface == .a ? .token(.paper2) : .token(.paper)) : .token(surface.fill)
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background {
                ConcentricRectangle()
                    .fill(fill)
                    .overlay { ConcentricRectangle().stroke(.token(surface.hairline), lineWidth: 1) }
            }
            .containerShape(.rect(cornerRadius: 18))
            .padding(6)
            // Stay clear of the keyboard's Done bar (the keyboard itself is already avoided).
            .padding(.bottom, keyboardBarHeight)
    }
}
