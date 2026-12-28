import SwiftUI

/// A waiting app pulled out: a paper-coloured area with a dashed outline, the app's name in its own
/// font, faint art and when it joins. No buttons: the app isn't in Quarto yet.
struct WaitingPanel: View {
    let app: ShelfApp
    let size: CGSize
    let insets: EdgeInsets
    let roomy: Bool

    private var scale: CGFloat { roomy ? 1 : 0.78 }
    private var lead: CGFloat { (roomy ? 34 : 26) + insets.leading }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ShelfColor.waiting
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(ShelfColor.dashes, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                .padding(insets)
                .padding(9)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: app.name)
                    .font(app.nameFont(size: 54 * scale))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.top, max(roomy ? 34 : 20, insets.top + 8))
                WaitingArt(app: app, scale: scale)
                    // The art gives way first when the panel is short.
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .leading)
                    .clipped()
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: app.joins)
                        .shelfText(weight: 700, size: 28 * scale, style: .title2)
                    Text(verbatim: app.untilThen)
                        .shelfText(weight: 500, size: 17 * scale, style: .body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.bottom, 30 + insets.bottom)
            }
            .foregroundStyle(ShelfColor.waitingText)
            .padding(.leading, lead)
            .padding(.trailing, 24 + insets.trailing)
        }
        .frame(width: size.width, height: size.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(app.name). \(app.joins). \(app.untilThen)"))
    }
}

/// Faint art for each waiting app: a checked list, a large M, a grid of dots.
private struct WaitingArt: View {
    let app: ShelfApp
    let scale: CGFloat

    var body: some View {
        Group {
            switch app {
            case .tracker:
                Canvas { context, size in
                    let k = size.width / 210
                    context.scaleBy(x: k, y: k)
                    context.fill(Path(roundedRect: CGRect(x: 0, y: 4, width: 130, height: 25), cornerRadius: 12.5), with: .color(ShelfColor.art))
                    context.fill(Path(roundedRect: CGRect(x: 0, y: 56, width: 92, height: 25), cornerRadius: 12.5), with: .color(ShelfColor.art))
                    var check = Path()
                    check.move(to: CGPoint(x: 106, y: 96))
                    check.addLine(to: CGPoint(x: 139, y: 128))
                    check.addLine(to: CGPoint(x: 195, y: 62))
                    context.stroke(check, with: .color(ShelfColor.art), style: StrokeStyle(lineWidth: 26, lineCap: .round, lineJoin: .round))
                }
                .frame(width: 300 * scale, height: 214 * scale)
                .opacity(0.32)
            case .margin:
                Text(verbatim: "M")
                    .font(ShelfFont.make("InstrumentSerif-Regular", size: 260 * scale))
                    .foregroundStyle(ShelfColor.art)
                    .opacity(0.4)
            case .designAccessibly:
                Canvas { context, size in
                    let k = size.width / 108
                    let big: [Int: Color] = [0: Color(UIColor(hex: 0xA9C4DE)), 4: Color(UIColor(hex: 0xE0B366)),
                                             8: Color(UIColor(hex: 0x8FCBA0)), 12: Color(UIColor(hex: 0xA9C4DE))]
                    for column in 0..<5 {
                        for row in 0..<3 {
                            let index = column * 3 + row
                            let r: CGFloat = big[index] == nil ? 2.6 : 6.5
                            let center = CGPoint(x: (12 + CGFloat(column) * 21) * k, y: (12 + CGFloat(row) * 21) * k)
                            context.fill(Path(ellipseIn: CGRect(x: center.x - r * k, y: center.y - r * k, width: 2 * r * k, height: 2 * r * k)),
                                         with: .color(big[index] ?? ShelfColor.art))
                        }
                    }
                }
                .frame(width: 330 * scale, height: 202 * scale)
                .opacity(0.55)
            case .slipbox:
                EmptyView()
            }
        }
        .accessibilityHidden(true)
    }
}
