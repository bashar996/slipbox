import DesignAccessiblyKit
import SwiftUI

/// Design Accessibly pulled out, in one of three states: before its progress is brought over from the old
/// app, just after ("All 14 are here"), and from then on with its 86 dots and today's lesson. Once it has
/// joined, tapping anywhere else opens it where you left off.
struct DesignAccessiblyPanel: View {
    let host: DesignAccessiblyHost
    let size: CGSize
    let insets: EdgeInsets
    let roomy: Bool
    /// At accessibility text sizes the panel scrolls.
    let scrolls: Bool
    let open: () -> Void
    let beginLesson: () -> Void
    let openOldApp: () -> Void
    let startFresh: () -> Void

    @State private var confirmsFresh = false

    private var lead: CGFloat { (roomy ? 34 : 26) + insets.leading }
    private var top: CGFloat { max(roomy ? 34 : 20, insets.top + 8) }

    /// For VoiceOver, on the shelf and on the panel.
    static func status(of host: DesignAccessiblyHost) -> String {
        guard let session = host.session else { return String(localized: "Bring your progress over", table: "Shelf") }
        return String(localized: "\(session.learnedCount) of \(session.total) lit", table: "Shelf")
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ShelfColor.design
            if host.isJoined {
                Button(action: open) {
                    Color.clear.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Open \(ShelfApp.designAccessibly.name)", tableName: "Shelf"))
                .accessibilityValue(Text(verbatim: Self.status(of: host)))
                .accessibilitySortPriority(1)
            }
            if scrolls {
                ScrollView {
                    content(showsArt: true)
                        .frame(minHeight: size.height)
                        // The scroll view covers the button under it.
                        .contentShape(Rectangle())
                        .onTapGesture { if host.isJoined { open() } }
                }
                .scrollBounceBehavior(.basedOnSize)
            } else {
                // The icons give way first when the panel is short.
                ViewThatFits(in: .vertical) {
                    content(showsArt: true)
                    content(showsArt: false)
                    ScrollView { content(showsArt: false) }
                }
            }
        }
        .foregroundStyle(.white)
        .frame(width: size.width, height: size.height)
        // Joined already, and a copy came that wasn't taken: said over the panel, not in it.
        .alert(Text(verbatim: host.trouble?.heading ?? ""), isPresented: Binding(
            get: { host.isJoined && host.trouble != nil }, set: { if !$0 { host.clearTrouble() } }
        )) {
            Button { host.clearTrouble() } label: { Text("OK", tableName: "Shelf") }
        } message: {
            Text(verbatim: host.trouble?.explanation ?? "")
        }
    }

    @ViewBuilder private func content(showsArt: Bool) -> some View {
        Group {
            if let session = host.session {
                if let arrived = host.arrived { here(session, arrived) } else { lesson(session) }
            } else {
                bring(showsArt: showsArt)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(.top, top)
        .padding(.bottom, (roomy ? 30 : 24) + insets.bottom)
    }

    private var title: some View {
        Text(verbatim: ShelfApp.designAccessibly.name)
            .font(ShelfApp.designAccessibly.nameFont(size: roomy ? 54 : 42))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .allowsHitTesting(false)
            // The button under it, or the heading below, says the name.
            .accessibilityHidden(host.isJoined)
            .accessibilityAddTraits(.isHeader)
            .padding(.leading, lead)
            .padding(.trailing, 16 + insets.trailing)
    }

    private func pill(_ title: Text, _ action: @escaping () -> Void) -> PanelButton {
        PanelButton(title: title, primary: true, tint: ShelfColor.plateText, action: action)
    }

    // MARK: Before the copy

    private func bring(showsArt: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            title
            if showsArt {
                IconsArt(side: roomy ? 108 : 72)
                    .padding(.top, roomy ? 52 : 16)
                    .padding(.leading, lead)
            }
            Spacer(minLength: 14)
            block(heading: host.trouble?.heading ?? String(localized: "Bring your progress over", table: "Shelf"),
                  symbol: host.trouble == nil ? nil : "exclamationmark.triangle",
                  body: bringBody) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { bringButtons }
                    VStack(alignment: .leading, spacing: 10) { bringButtons }
                }
            }
        }
    }

    private var bringBody: String {
        if let trouble = host.trouble { return trouble.explanation }
        return host.oldAppFound
            ? String(localized: "The criteria you’ve lit are still in the old app. They’re copied, never moved.", table: "Shelf")
            : String(localized: "The old app isn’t on this iPhone, or needs its update. If you have it, install the update over it and don’t delete it: your progress is only there.", table: "Shelf")
    }

    @ViewBuilder private var bringButtons: some View {
        if host.oldAppFound {
            pill(Text("Open the old app", tableName: "Shelf"), openOldApp)
        } else {
            PanelButton(title: Text("Start fresh", tableName: "Shelf"), primary: false, fill: ShelfColor.designSecond) {
                confirmsFresh = true
            }
            .confirmationDialog(Text("Start fresh?", tableName: "Shelf"), isPresented: $confirmsFresh, titleVisibility: .visible) {
                Button { startFresh() } label: { Text("Start fresh", tableName: "Shelf") }
                Button(role: .cancel) {} label: { Text("Cancel", tableName: "Shelf") }
            } message: {
                Text("Design Accessibly starts with nothing lit. You can still bring your progress over until you light something here.", tableName: "Shelf")
            }
        }
    }

    // MARK: Just after

    private func here(_ session: DesignAccessiblySession, _ arrived: HandOverImport.Summary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            title
            DotGrid(dots: session.dots, columns: columns(roomy ? 18 : 22, pitch: roomy ? 21 : 18), pitch: roomy ? 21 : 18,
                    lit: roomy ? 6.5 : 5, halo: roomy ? 11 : 9.5, ring: roomy ? 9.5 : 8)
                .padding(.leading, gridLead)
                .padding(.top, roomy ? 40 : 12)
            Spacer(minLength: 14)
            block(heading: arrived.heading, symbol: "checkmark", body: arrived.explanation) {
                pill(Text("Start learning", tableName: "Shelf"), open)
            }
        }
    }

    // MARK: From then on

    private func lesson(_ session: DesignAccessiblySession) -> some View {
        let lesson = session.lesson
        return VStack(alignment: .leading, spacing: 0) {
            title
            pill(Text("Begin lesson", tableName: "Shelf"), beginLesson)
                .padding(.leading, lead)
                .padding(.top, roomy ? 28 : 18)
            DotGrid(dots: session.dots, columns: columns(roomy ? 13 : 19, pitch: roomy ? 31 : 21), pitch: roomy ? 31 : 21,
                    lit: roomy ? 9 : 6.5, halo: roomy ? 13.5 : 11, ring: roomy ? 12 : 9.5)
                .padding(.leading, gridLead)
                .padding(.top, roomy ? 32 : 16)
            Spacer(minLength: 14)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: lesson.title)
                    .shelfText(weight: 700, size: roomy ? 28 : 23, style: .title2)
                Text("Today’s lesson, \(lesson.number)", tableName: "Shelf")
                    .shelfText(weight: 500, size: 17, style: .body)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, lead)
            .padding(.trailing, 24 + insets.trailing)
            .allowsHitTesting(false)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: Parts

    private var gridLead: CGFloat { (roomy ? 28 : 20) + insets.leading }

    /// As many columns as the drawing's, or as fit.
    private func columns(_ wanted: Int, pitch: CGFloat) -> Int {
        max(5, min(wanted, Int((size.width - gridLead - 16 - insets.trailing) / pitch)))
    }

    private func block(heading: String, symbol: String?, body: String, @ViewBuilder buttons: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: roomy ? 24 : 19, weight: .semibold))
                        .accessibilityHidden(true)
                }
                Text(verbatim: heading)
                    .shelfText(weight: 700, size: roomy ? 30 : 23, style: .title2)
                    .accessibilityAddTraits(.isHeader)
            }
            .allowsHitTesting(false)
            Text(verbatim: body)
                .shelfText(weight: 500, size: 17, style: .body)
                .lineSpacing(2)
                .allowsHitTesting(false)
                .padding(.top, 6)
                .padding(.bottom, roomy ? 20 : 14)
            buttons()
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, lead)
        .padding(.trailing, 24 + insets.trailing)
    }
}

/// The 86 criteria as dots in WCAG order: lit ones in their principle's colour, today's ringed.
private struct DotGrid: View {
    let dots: [DesignAccessiblySession.Dot]
    let columns: Int
    let pitch: CGFloat
    let lit: CGFloat
    let halo: CGFloat
    let ring: CGFloat

    var body: some View {
        let rows = (dots.count + columns - 1) / columns
        // A little room all round, so a halo at the edge isn't cut.
        let room: CGFloat = 4
        Canvas { context, _ in
            for (index, dot) in dots.enumerated() {
                let center = CGPoint(x: room + (CGFloat(index % columns) + 0.5) * pitch,
                                     y: room + (CGFloat(index / columns) + 0.5) * pitch)
                func circle(_ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)) }
                if dot.isLit {
                    let color = ShelfColor.principle(dot.principle)
                    context.fill(circle(halo), with: .color(color.opacity(0.22)))
                    context.fill(circle(lit), with: .color(color))
                } else {
                    context.fill(circle(dot.isToday ? 3 : 2.6), with: .color(dot.isToday ? .white : ShelfColor.unlit))
                }
                if dot.isToday { context.stroke(circle(ring), with: .color(.white), lineWidth: 2.5) }
            }
        }
        .frame(width: CGFloat(columns) * pitch + 2 * room, height: CGFloat(rows) * pitch + 2 * room)
        .padding(-room)
        .flipsForRightToLeftLayoutDirection(true)
        .allowsHitTesting(false)
        // The count is on the panel's button.
        .accessibilityHidden(true)
    }
}

/// The old app's icon, an arrow, and Quarto's.
private struct IconsArt: View {
    let side: CGFloat

    var body: some View {
        HStack(spacing: 20) {
            icon("OldDesignAccessiblyIcon")
            Image(systemName: "arrow.forward").font(.system(size: side * 0.32, weight: .semibold))
            icon("QuartoShelfIcon")
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func icon(_ name: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: side * 25 / 108, style: .continuous)
        return Image(name).resizable().frame(width: side, height: side).clipShape(shape)
            .overlay(shape.strokeBorder(.white, lineWidth: 2))
    }
}

/// Design Accessibly's art on its spine and band: a small grid with four dots lit.
struct DotsArt: View {
    let width: CGFloat

    var body: some View {
        Canvas { context, size in
            let k = size.width / 108
            let lit: [Int: Int] = [0: 1, 4: 2, 8: 3, 12: 1]
            for column in 0..<5 {
                for row in 0..<3 {
                    let principle = lit[column * 3 + row]
                    let r = (principle == nil ? 2.6 : 6.5) * k
                    let center = CGPoint(x: (12 + CGFloat(column) * 21) * k, y: (12 + CGFloat(row) * 21) * k)
                    context.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)),
                                 with: .color(principle.map(ShelfColor.principle) ?? ShelfColor.unlit))
                }
            }
        }
        .frame(width: width, height: width * 66 / 108)
        .accessibilityHidden(true)
    }
}

private extension HandOverImport.Summary {
    var heading: String {
        learned == 0 ? String(localized: "You’re all set", table: "Shelf")
            : String(localized: "All \(learned) are here", table: "Shelf")
    }

    var explanation: String {
        let reviews = learned == 0 ? String(localized: "Nothing was lit yet. Your settings came over.", table: "Shelf")
            : reviewsDue == 0 ? String(localized: "No reviews are waiting.", table: "Shelf")
            : String(localized: "Your \(reviewsDue) reviews came too.", table: "Shelf")
        return reviews + " " + String(localized: "You can delete the old app when you’re ready.", table: "Shelf")
    }
}

extension DesignAccessiblyHost.Trouble {
    var heading: String {
        switch self {
        case .nothingThere: String(localized: "No copy yet", table: "Shelf")
        case .workHere: String(localized: "Your work here is kept", table: "Shelf")
        default: String(localized: "Nothing was copied", table: "Shelf")
        }
    }

    var explanation: String {
        switch self {
        case .nothingThere: String(localized: "The old app hasn’t made its copy. Open it, wait for “Your progress is copied.”, then come back.", table: "Shelf")
        case .damaged: String(localized: "The copy doesn’t match what the old app sent, so Quarto left it alone. Your progress is safe in the old app. Open it again to make a new copy.", table: "Shelf")
        case .unreadable: String(localized: "Quarto can’t read this copy. Your progress is safe in the old app. Don’t delete it.", table: "Shelf")
        case .newer: String(localized: "The old app is newer than Quarto. Update Quarto, then try again. Don’t delete the old app.", table: "Shelf")
        case .noSharedFolder: String(localized: "Quarto can’t reach the copy. In the old app, share your progress as a file, then open that file in Quarto.", table: "Shelf")
        case .notKept: String(localized: "Quarto couldn’t save the copy, so it changed nothing. Your progress is safe in the old app. Free up some space, then try again.", table: "Shelf")
        case .workHere: String(localized: "You’ve already lit criteria in Quarto, so the old app’s copy wasn’t brought in over them.", table: "Shelf")
        }
    }
}
