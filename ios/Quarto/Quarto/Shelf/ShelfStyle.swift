import SwiftUI
import UIKit

/// The shelf's colours, from "The shelf" in the Quarto build notes. Each has a light and a dark value;
/// the shelf follows the iPhone's appearance (each app's own setting applies only inside that app).
enum ShelfColor {
    static let slipbox = adaptive(0xB23A22, 0x6B2517)
    static let slipboxSecond = adaptive(0x8C2B17, 0x4A170C)
    static let design = adaptive(0x2F4A63, 0x1E3040)
    static let designSecond = adaptive(0x1F3447, 0x3A5570)
    static let unlit = Color(UIColor(hex: 0x7E93A8))
    static let waiting = adaptive(0xDCD6CA, 0x2A2723)
    static let waitingText = adaptive(0x57524A, 0xB9B1A3)
    static let dashes = adaptive(0x8F897E, 0x6E675B)
    static let slip = adaptive(0xFBF9F4, 0x24201C)
    static let slipText = adaptive(0x1F1D1A, 0xE9E2D6)
    /// The hairline round a slip, only in dark.
    static let slipHairline = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0x3A352E) : .clear })
    static let tray = adaptive(0x1F1D1A, 0x141210)
    static let plate = Color(UIColor(hex: 0xF3EFE6))
    static let plateText = Color(UIColor(hex: 0x1F1D1A))
    /// Faint art on a waiting app's panel.
    static let art = adaptive(0x8F897E, 0x6E675B)

    /// A lit criterion's colour: 1 Perceivable, 2 Operable, 3 Understandable, 4 Robust.
    static func principle(_ number: Int) -> Color {
        Color(UIColor(hex: [1: 0xA9C4DE, 2: 0xE0B366, 3: 0x8FCBA0][number] ?? 0xC7A6DA))
    }

    static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// Fonts on the shelf. The apps' names are set in their own fonts at sizes taken from the shelf's
/// geometry (they are the art, like a book's spine). Words you read (buttons, the waiting line, the
/// plate) grow with the text size setting.
enum ShelfFont {
    /// A font by PostScript name; `weight` sets the `wght` axis of a variable font. Arabic letters fall
    /// back to IBM Plex Sans Arabic.
    static func make(_ name: String, weight: CGFloat? = nil, size: CGFloat) -> Font {
        var descriptor = UIFontDescriptor(name: name, size: size)
        if let weight {
            descriptor = descriptor.addingAttributes([
                UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [0x7767_6874: weight]
            ])
        }
        let arabic = (weight ?? 400) < 450 ? "IBMPlexSansArabic-Regular"
            : (weight ?? 400) < 550 ? "IBMPlexSansArabic-Medium" : "IBMPlexSansArabic-SemiBold"
        descriptor = descriptor.addingAttributes([.cascadeList: [UIFontDescriptor(name: arabic, size: size)]])
        return Font(UIFont(descriptor: descriptor, size: size) as CTFont)
    }

    static let hanken = "HankenGrotesk-Regular"
    static let newsreader = "Newsreader16pt-Regular"
}

/// Hanken Grotesk at a size that follows the text size setting, tied to a Dynamic Type style.
struct ScaledShelfText: ViewModifier {
    var weight: CGFloat
    var size: CGFloat
    var style: UIFont.TextStyle
    var name = ShelfFont.hanken
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let scaled = UIFontMetrics(forTextStyle: style).scaledValue(for: size, compatibleWith: traits)
        content.font(ShelfFont.make(name, weight: weight, size: scaled))
    }
}

extension View {
    func shelfText(weight: CGFloat, size: CGFloat, style: UIFont.TextStyle, name: String = ShelfFont.hanken) -> some View {
        modifier(ScaledShelfText(weight: weight, size: size, style: style, name: name))
    }
}
