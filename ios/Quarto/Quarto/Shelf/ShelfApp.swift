import SwiftUI

/// The apps on the shelf, in their fixed order. Only Slipbox lives in Quarto so far; the other three
/// show as waiting outlines until they join.
enum ShelfApp: Int, CaseIterable, Identifiable {
    case tracker, margin, designAccessibly, slipbox

    var id: Int { rawValue }

    /// Names are the apps' names in every language.
    var name: String {
        switch self {
        case .tracker: "Tracker"
        case .margin: "Margin"
        case .designAccessibly: "Design Accessibly"
        case .slipbox: "Slipbox"
        }
    }

    var isWaiting: Bool { self != .slipbox }

    /// The name's font: Rubik Bold, Instrument Serif, Newsreader Medium.
    var nameFont: (name: String, weight: CGFloat?) {
        switch self {
        case .tracker: ("Rubik-Light", 700)
        case .margin: ("InstrumentSerif-Regular", nil)
        case .designAccessibly, .slipbox: (ShelfFont.newsreader, 500)
        }
    }

    /// How large each name sets against Slipbox's, so the four read as the same height.
    var nameScale: CGFloat {
        switch self {
        case .tracker, .slipbox: 1
        case .margin: 1.35
        case .designAccessibly: 0.8
        }
    }

    func nameFont(size: CGFloat) -> Font {
        ShelfFont.make(nameFont.name, weight: nameFont.weight, size: size * nameScale)
    }

    /// When a waiting app joins.
    var joins: String {
        switch self {
        case .designAccessibly: String(localized: "Joins next", table: "Shelf")
        case .margin: String(localized: "Joins third", table: "Shelf")
        case .tracker: String(localized: "Joins last", table: "Shelf")
        case .slipbox: ""
        }
    }

    /// Where its work is until then.
    var untilThen: String {
        switch self {
        case .designAccessibly, .margin: String(localized: "Until then, open it from your Home Screen.", table: "Shelf")
        case .tracker: String(localized: "Until then, your tasks stay in the Mac app.", table: "Shelf")
        case .slipbox: ""
        }
    }
}
