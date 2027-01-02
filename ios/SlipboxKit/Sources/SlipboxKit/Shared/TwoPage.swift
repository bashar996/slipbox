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
    @Environment(\.foldFrame) private var foldFrame
    /// Equal pages open flat, for two things side by side (the face-off), instead of a context column.
    var balanced = false
    /// Tabletop with the keyboard up leaves only the upper half. Normally the system then sets the pages
    /// side by side there; with this, page B keeps the space and page A sits under it as a strip just
    /// above the keyboard (item 8, the writing shelf).
    var stripWhileTyping = false
    @ViewBuilder var pageA: A
    @State private var keyboardUp = false
    @ViewBuilder var pageB: B

    var body: some View {
        Group {
            if stripWhileTyping && posture == .tabletop {
                // One container whether or not the keyboard is up, so the field being written keeps focus.
                GeometryReader { proxy in
                    let frame = proxy.frame(in: .global)
                    let fold = foldFrame ?? CGRect(x: frame.minX, y: frame.midY - 10, width: frame.width, height: 20)
                    let above = max(120, fold.minY - frame.minY)
                    VStack(spacing: 0) {
                        pageB.page(.b, clearsKeyboardBar: false)
                            .frame(height: keyboardUp ? nil : above)
                        Color.clear
                            .frame(height: keyboardUp ? 0 : fold.height)
                        pageA.page(.a)
                            .fixedSize(horizontal: false, vertical: keyboardUp)
                            .frame(maxHeight: keyboardUp ? nil : .infinity)
                    }
                }
            } else if posture.stacksVertically {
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
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardUp = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardUp = false }
    }
}

extension View {
    /// Places content on page A or page B: the page surface with its hairline, inset from the edges.
    /// `clearsKeyboardBar`: false for a page with another page under it while typing.
    func page(_ page: PageSurface, clearsKeyboardBar: Bool = true) -> some View {
        modifier(PageModifier(surface: page, clearsKeyboardBar: clearsKeyboardBar))
    }
}

private struct PageModifier: ViewModifier {
    let surface: PageSurface
    let clearsKeyboardBar: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.keyboardBarHeight) private var keyboardBarHeight

    func body(content: Content) -> some View {
        // Reduce Transparency and Increase Contrast make the pages opaque (section 9).
        let opaque = reduceTransparency || contrast == .increased
        let fill: Color = opaque ? (surface == .a ? .token(.paper2) : .token(.paper)) : .token(surface.fill)
        content
            // The bars around the page are ink; the page's own controls keep the accent.
            .tint(.token(.accent))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background {
                ConcentricRectangle()
                    .fill(fill)
                    .overlay { ConcentricRectangle().stroke(.token(surface.hairline), lineWidth: 1) }
            }
            .containerShape(.rect(cornerRadius: 18))
            .padding(6)
            // Stay clear of the keyboard's Done bar (the keyboard itself is already avoided).
            .padding(.bottom, clearsKeyboardBar ? keyboardBarHeight : 0)
    }
}
