import SwiftUI
import SlipboxKit

/// The shelf: Quarto's home, with every app in a fixed order. Tap a closed app and it pulls out in place
/// while the open one closes; tap the open one and it opens where you left off. The pulled-out panel
/// always covers the spot you tapped, so two taps in one place open any app.
struct ShelfView: View {
    let session: SlipboxSession
    let design: DesignAccessiblyHost
    /// The first launch after installing over Slipbox: the plate says the notes are all here.
    let firstLaunch: Bool
    @Binding var pulledOut: Int
    let openSlipbox: () -> Void
    let newSlip: () -> Void
    let dictate: () -> Void
    let openDesign: () -> Void
    let beginLesson: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.layoutDirection) private var layoutDirection
    /// When the open app last changed: its buttons ignore taps for 0.3 s after a pull-out.
    @State private var pulledOutAt = Date.distantPast

    private var open: Int { ShelfApp(rawValue: pulledOut) == nil ? ShelfApp.slipbox.rawValue : pulledOut }

    var body: some View {
        // Measured inside the safe area, then drawn out to the screen's edges, so colour runs under the
        // status bar while names and buttons stay clear of it.
        GeometryReader { proxy in
            // Insets as left and right: the shelf is positioned left to right.
            let safe = layoutDirection == .rightToLeft
                ? EdgeInsets(top: proxy.safeAreaInsets.top, leading: proxy.safeAreaInsets.trailing,
                             bottom: proxy.safeAreaInsets.bottom, trailing: proxy.safeAreaInsets.leading)
                : proxy.safeAreaInsets
            let full = CGSize(width: proxy.size.width + safe.leading + safe.trailing,
                              height: proxy.size.height + safe.top + safe.bottom)
            let layout = ShelfLayout(size: full, safe: safe,
                                     accessibilityText: dynamicTypeSize.isAccessibilitySize)
            ZStack(alignment: .topLeading) {
                ShelfColor.tray
                ForEach(ShelfApp.allCases) { app in
                    section(app, layout: layout)
                }
            }
            // Positions are worked out left to right and mirrored here for Arabic; what is inside each
            // app follows the language again.
            .frame(width: full.width, height: full.height, alignment: .topLeading)
            // The reader pins it to its leading edge: the left, or the right in Arabic.
            .offset(x: layoutDirection == .rightToLeft ? safe.trailing : -safe.leading, y: -safe.top)
            .environment(\.layoutDirection, .leftToRight)
            .id(reduceMotion ? open : -1)
            .transition(.opacity)
        }
        .ignoresSafeArea(.keyboard)
        // A heading for VoiceOver, as the drawings' hidden h1.
        .overlay(alignment: .topLeading) {
            Text("Your four apps", tableName: "Shelf")
                .foregroundStyle(.clear)
                .frame(width: 1, height: 1)
                .clipped()
                .accessibilityAddTraits(.isHeader)
                .accessibilitySortPriority(10)
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func section(_ app: ShelfApp, layout: ShelfLayout) -> some View {
        let isOpen = app.rawValue == open
        let frame = mirrored(layout.frame(of: app.rawValue, open: open), in: layout)
        let panelSize = layout.panelSize(of: app.rawValue)
        let insets = layout.insets(of: app.rawValue)

        // Pinned to the leading edge in the app's language, so a panel slides out rather than reflowing.
        ZStack(alignment: .topLeading) {
            Group {
                switch app {
                case .slipbox:
                    SlipboxPanel(session: session, size: panelSize, insets: insets, roomy: layout.roomy,
                                 firstLaunch: firstLaunch, scrolls: dynamicTypeSize.isAccessibilitySize,
                                 open: openSlipbox, newSlip: guarded(newSlip), dictate: guarded(dictate))
                case .designAccessibly:
                    DesignAccessiblyPanel(host: design, size: panelSize, insets: insets, roomy: layout.roomy,
                                          scrolls: dynamicTypeSize.isAccessibilitySize, open: openDesign,
                                          beginLesson: guarded(beginLesson), openOldApp: guarded(design.openOldApp),
                                          startFresh: design.startFresh)
                case .tracker, .margin:
                    WaitingPanel(app: app, size: panelSize, insets: insets, roomy: layout.roomy)
                }
            }
            .frame(width: panelSize.width, height: panelSize.height)
            .opacity(isOpen ? 1 : 0)
            .allowsHitTesting(isOpen)
            .hiddenFromAccessibility(!isOpen)

            Button {
                pullOut(app)
            } label: {
                ClosedApp(app: app, layout: layout, size: frame.size, insets: insets)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(closedLabel(app))
            .frame(width: frame.width, height: frame.height)
            .clipped()
            .opacity(isOpen ? 0 : 1)
            .allowsHitTesting(!isOpen)
            .hiddenFromAccessibility(isOpen)
        }
        // Art and text cross-fade in 0.22 s.
        .animation(.easeOut(duration: 0.22), value: isOpen)
        .frame(width: frame.width, height: frame.height, alignment: .topLeading)
        .clipped()
        .environment(\.layoutDirection, layoutDirection)
        .offset(x: frame.minX, y: frame.minY)
        .accessibilitySortPriority(Double(4 - app.rawValue))
    }

    private func mirrored(_ frame: CGRect, in layout: ShelfLayout) -> CGRect {
        guard layoutDirection == .rightToLeft, layout.kind == .spines else { return frame }
        var mirrored = frame
        mirrored.origin.x = layout.size.width - frame.maxX
        return mirrored
    }

    private func closedLabel(_ app: ShelfApp) -> Text {
        let status = switch app {
        case .slipbox: SlipboxPanel.status(of: session, firstLaunch: firstLaunch)
        case .designAccessibly: DesignAccessiblyPanel.status(of: design)
        case .tracker, .margin: app.joins
        }
        return Text("\(app.name), \(status)", tableName: "Shelf")
    }

    private func pullOut(_ app: ShelfApp) {
        pulledOutAt = .now
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.2)) { pulledOut = app.rawValue }
        } else {
            // One ease-out curve, about 0.38 s, no bounce.
            withAnimation(.timingCurve(0.3, 0.9, 0.3, 1, duration: 0.38)) { pulledOut = app.rawValue }
        }
        AccessibilityNotification.LayoutChanged().post()
    }

    /// A panel's button, ignored for 0.3 s after a pull-out so a quick second tap opens the app instead.
    private func guarded(_ action: @escaping () -> Void) -> () -> Void {
        { if Date.now.timeIntervalSince(pulledOutAt) >= 0.3 { action() } }
    }
}

/// A closed app: an upright spine with its name running bottom to top, or a band with its name across.
private struct ClosedApp: View {
    let app: ShelfApp
    let layout: ShelfLayout
    let size: CGSize
    let insets: EdgeInsets

    var body: some View {
        ZStack(alignment: .topLeading) {
            background
            if app.isWaiting {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(ShelfColor.dashes, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                    .padding(insets)
                    .padding(10)
            }
            switch layout.kind {
            case .spines: spine
            case .bands: band
            }
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
    }

    private var background: Color {
        switch app {
        case .slipbox: ShelfColor.slipbox
        case .designAccessibly: ShelfColor.design
        case .tracker, .margin: ShelfColor.waiting
        }
    }

    private var color: Color { app.isWaiting ? ShelfColor.waitingText : .white }

    /// Names on spines scale with the shelf's height so the longest still fits.
    private var spine: some View {
        let scale = min(1, layout.size.height / 669)
        return VStack(spacing: 0) {
            if app == .slipbox {
                SlipsArt(width: 66 * scale)
                    // Art stays below 104 pt on the open Duo, clear of the status icons.
                    .padding(.top, max(118 * scale, insets.top + 16))
            } else if app == .designAccessibly {
                DotsArt(width: 108 * scale)
                    .padding(.top, max(30 * scale, insets.top + 16))
            }
            Spacer(minLength: 0)
            UprightText {
                Text(verbatim: app.name)
                    .font(app.nameFont(size: 62 * scale))
                    .foregroundStyle(color)
                    .lineLimit(1)
                    .fixedSize()
            }
            .padding(.bottom, 30 + insets.bottom)
        }
        .frame(width: size.width - insets.leading - insets.trailing, height: size.height)
        .padding(.leading, insets.leading)
    }

    private var band: some View {
        let unit = layout.closed
        return HStack(spacing: 0) {
            Text(verbatim: app.name)
                .font(app.nameFont(size: unit * 0.4))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
        }
        .overlay(alignment: .leading) {
            if app == .slipbox {
                SlipsArt(width: unit * 0.6)
                    .padding(.leading, (size.width - insets.leading - insets.trailing) * 0.58 - 26)
            } else if app == .designAccessibly {
                DotsArt(width: unit * 0.95)
                    .padding(.leading, (size.width - insets.leading - insets.trailing) * 0.6 - 26)
            }
        }
        .padding(.leading, 26)
        .padding(insets)
        .frame(width: size.width, height: size.height)
    }
}

/// Lays its one subview out turned a quarter to the left, so text runs bottom to top.
struct UprightText<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        UprightLayout { content.rotationEffect(.degrees(-90)) }
    }
}

private struct UprightLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let size = subviews.first?.sizeThatFits(.unspecified) else { return .zero }
        return CGSize(width: size.height, height: size.width)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        let size = subview.sizeThatFits(.unspecified)
        subview.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: ProposedViewSize(size))
    }
}

private extension View {
    /// Hides from VoiceOver when asked, and otherwise leaves what is inside as it is (hidden(false)
    /// would show decoration that is hidden further in).
    @ViewBuilder func hiddenFromAccessibility(_ hidden: Bool) -> some View {
        if hidden { accessibilityHidden(true) } else { self }
    }
}
