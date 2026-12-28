import SwiftUI
import SlipboxKit

/// Slipbox pulled out: its name, New slip and Dictate, and the newest inbox slip on three paper slips in
/// a tray with how many are waiting. Tapping anywhere else opens Slipbox where you left off.
struct SlipboxPanel: View {
    let session: SlipboxSession
    let size: CGSize
    let insets: EdgeInsets
    let roomy: Bool
    let firstLaunch: Bool
    /// At accessibility text sizes the panel scrolls.
    let scrolls: Bool
    let open: () -> Void
    let newSlip: () -> Void
    let dictate: () -> Void

    /// What the plate says: the notes on first launch, then the slips waiting, or "Inbox zero."
    static func status(of session: SlipboxSession, firstLaunch: Bool) -> String {
        if firstLaunch { return String(localized: "\(session.noteCount) notes, all here", table: "Shelf") }
        let waiting = session.slipsWaiting
        return waiting == 0 ? String(localized: "Inbox zero.", table: "Shelf")
            : String(localized: "\(waiting) slips waiting", table: "Shelf")
    }

    private var lead: CGFloat { (roomy ? 34 : 26) + insets.leading }
    private var top: CGFloat { max(roomy ? 34 : 20, insets.top + 8) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ShelfColor.slipbox
            Button(action: open) {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Open \(ShelfApp.slipbox.name)", tableName: "Shelf"))
            .accessibilityValue(Text(verbatim: Self.status(of: session, firstLaunch: firstLaunch)))
            .accessibilitySortPriority(1)

            if scrolls {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        header
                        slips.frame(minHeight: 220, maxHeight: .infinity)
                    }
                    .frame(minHeight: size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    slips
                }
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: roomy ? 24 : 14) {
            Text(verbatim: ShelfApp.slipbox.name)
                .font(ShelfApp.slipbox.nameFont(size: roomy ? 54 : 42))
                .foregroundStyle(.white)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { buttons }
                VStack(alignment: .leading, spacing: 10) { buttons }
            }
        }
        .padding(.leading, lead)
        .padding(.trailing, 16 + insets.trailing)
        .padding(.top, top)
        .padding(.bottom, roomy ? 26 : 18)
    }

    @ViewBuilder private var buttons: some View {
        PanelButton(title: Text("New slip", tableName: "Shelf"), symbol: "pencil", primary: true, action: newSlip)
        PanelButton(title: Text("Dictate", tableName: "Shelf"), symbol: "mic", primary: false, action: dictate)
    }

    /// Three paper slips, the front one with the newest slip, in a near-black tray with a small plate.
    private var slips: some View {
        GeometryReader { proxy in
            let area = proxy.size
            let tray = min(150, max(72, area.height * 0.32))
            let width = min(322, area.width * 0.68)
            let center = area.width / 2
            ZStack(alignment: .topLeading) {
                Slip(width: width, height: area.height).rotationEffect(.degrees(-5))
                    .position(x: center - 25, y: 26 + area.height / 2)
                Slip(width: width, height: area.height).rotationEffect(.degrees(4))
                    .position(x: center + 25, y: 22 + area.height / 2)
                Slip(width: width, height: area.height, text: session.newestSlip,
                     textSize: roomy ? 27 : 22, visibleHeight: area.height - 12 - tray)
                    .position(x: center, y: 12 + area.height / 2)
                ShelfColor.tray
                    .frame(width: area.width, height: tray + insets.bottom)
                    .overlay {
                        Text(verbatim: Self.status(of: session, firstLaunch: firstLaunch))
                            .shelfText(weight: 600, size: 16, style: .callout)
                            .foregroundStyle(ShelfColor.plateText)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(ShelfColor.plate, in: .rect(cornerRadius: 7))
                            .padding(.horizontal, 16)
                            .padding(.bottom, insets.bottom)
                    }
                    .offset(y: area.height - tray - insets.bottom)
            }
            .frame(width: area.width, height: area.height, alignment: .topLeading)
            .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A paper slip, blank or showing a slip's text in Newsreader.
private struct Slip: View {
    let width: CGFloat
    let height: CGFloat
    var text: String?
    var textSize: CGFloat = 22
    var visibleHeight: CGFloat = 0

    var body: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(ShelfColor.slip)
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(ShelfColor.slipHairline, lineWidth: 1))
            .shadow(color: Color(red: 60 / 255, green: 20 / 255, blue: 8 / 255).opacity(0.28), radius: 5, y: 2)
            .overlay(alignment: .topLeading) {
                if let text {
                    Text(verbatim: text)
                        .font(ShelfFont.make(ShelfFont.newsreader, weight: 400, size: textSize))
                        .lineSpacing(textSize * 0.2)
                        .foregroundStyle(ShelfColor.slipText)
                        .multilineTextAlignment(.leading)
                        .environment(\.layoutDirection, text.containsRightToLeft ? .rightToLeft : .leftToRight)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                        .padding(.top, 18)
                        .frame(maxHeight: max(0, visibleHeight - 8), alignment: .top)
                        .clipped()
                }
            }
            .frame(width: width, height: height)
    }
}

/// New slip (a white pill) and Dictate (the darker red). Each goes straight to that screen.
private struct PanelButton: View {
    let title: Text
    let symbol: String
    let primary: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label { title } icon: { Image(systemName: symbol).imageScale(.medium) }
                .shelfText(weight: 600, size: 18, style: .body)
                .foregroundStyle(primary ? ShelfColor.slipboxSecond : .white)
                .padding(.leading, 18)
                .padding(.trailing, 22)
                .frame(minHeight: 52)
                .background(primary ? Color.white : ShelfColor.slipboxSecond, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

/// Two small slips: Slipbox's art on its spine and band.
struct SlipsArt: View {
    let width: CGFloat

    var body: some View {
        let height = width * 74 / 66
        ZStack {
            RoundedRectangle(cornerRadius: width * 0.1, style: .continuous)
                .fill(ShelfColor.slip)
                .frame(width: width, height: height)
                .rotationEffect(.degrees(-6))
            RoundedRectangle(cornerRadius: width * 0.1, style: .continuous)
                .fill(ShelfColor.slip)
                .frame(width: width, height: height)
                .shadow(color: Color(red: 60 / 255, green: 20 / 255, blue: 8 / 255).opacity(0.35), radius: 2.5, y: 1)
                .offset(x: width * 0.09, y: height * 0.05)
        }
        .frame(width: width * 1.2, height: height * 1.1)
        .accessibilityHidden(true)
    }
}

private extension String {
    /// Whether the text holds Arabic or Hebrew letters, so it sets right to left on its slip.
    var containsRightToLeft: Bool {
        unicodeScalars.contains { (0x0590...0x08FF).contains($0.value) || (0xFB1D...0xFEFF).contains($0.value) }
    }
}
