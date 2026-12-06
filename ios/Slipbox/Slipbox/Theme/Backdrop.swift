import SwiftUI

/// The window background: `bg` with the three soft colour blobs behind everything (handover section 8).
/// They are the only gradients in the product. Reduce Transparency drops them.
struct Backdrop: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            Color.token(.bg)
            if !reduceTransparency {
                GeometryReader { proxy in
                    let size = proxy.size
                    let span = max(size.width, size.height)
                    // Positions follow `.sb-blobs` in bundle.css (top-left, right, bottom), scaled to
                    // the container rather than the web page.
                    blob(.blob1, diameter: span * 0.95, center: CGPoint(x: size.width * 0.12, y: size.height * 0.12))
                    blob(.blob2, diameter: span * 1.05, center: CGPoint(x: size.width * 0.95, y: size.height * 0.55))
                    blob(.blob3, diameter: span * 0.85, center: CGPoint(x: size.width * 0.56, y: size.height))
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func blob(_ token: ColorToken, diameter: CGFloat, center: CGPoint) -> some View {
        Circle()
            .fill(RadialGradient(colors: [token.color, token.color.opacity(0)],
                                 center: .center, startRadius: 0, endRadius: diameter / 2))
            .frame(width: diameter, height: diameter)
            .position(center)
    }
}

/// The two page surfaces. Page B is the main reading surface, page A the quieter side surface.
/// Both use the token colours rather than system materials, which are neutral grey and cool the palette.
enum PageSurface {
    case a, b

    var fill: ColorToken { self == .a ? .pageA : .pageB }
    var hairline: ColorToken { self == .a ? .hairlineA : .hairlineB }
}

extension View {
    /// Places the view on one of the two page surfaces with its one-point hairline.
    func pageSurface(_ page: PageSurface, cornerRadius: CGFloat = 14) -> some View {
        background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.token(page.fill))
                .strokeBorder(.token(page.hairline), lineWidth: 1)
        }
    }
}
