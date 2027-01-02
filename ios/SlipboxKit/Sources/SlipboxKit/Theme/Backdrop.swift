import SwiftUI

/// The window background: plain `bg` in both modes. The colour blobs are gone: they tinted the glass of
/// the rail behind them, and Lamplight had already dropped them in dark.
struct Backdrop: View {
    var body: some View {
        Color.token(.bg)
            .ignoresSafeArea()
            .accessibilityHidden(true)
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

extension View {
    /// Toolbar icons in ink. Coral means "act here" or "you are here", so on the rail only the selected tab and
    /// Done wear it. Put this on each toolbar item, and on each tab's stack for the system's own Back and
    /// overflow buttons: toolbar items take the tint around them, and the app's root tint is the accent.
    func barInk() -> some View { tint(.token(.ink)) }

    /// A screen inside a tab's stack: the window background, with the accent for its own controls again.
    func screenBackdrop() -> some View {
        tint(.token(.accent))
            .background { Backdrop() }
    }
}
