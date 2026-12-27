import SwiftUI
import UIKit

/// The families, one job each (handover section 8, Lamplight on Dec 19), with their Arabic companions.
/// Newsreader, Hanken Grotesk, JetBrains Mono and Noto Naskh Arabic are variable fonts, so a weight
/// is applied through the `wght` axis. IBM Plex Sans Arabic ships as static files.
enum TypeFamily: Sendable, Equatable {
    /// Anything you read or write.
    case serif
    /// Voice only: reasons, prompts, empty states and book titles.
    case serifItalic
    /// Anything you operate.
    case sans
    /// Anything you identify: IDs, counts and metadata. Hanken Grotesk with tabular figures, so IDs
    /// line up in lists (Lamplight: no monospace in the interface). Arabic falls back to IBM Plex Sans Arabic.
    case ids
    /// `code` a person types in a note's Markdown. The only monospace, because there the font is meaning.
    case code

    fileprivate var latinName: String {
        switch self {
        case .serif: "Newsreader16pt-Regular"
        case .serifItalic: "Newsreader16pt-Italic"
        case .sans, .ids: "HankenGrotesk-Regular"
        case .code: "JetBrainsMono-Regular"
        }
    }

    fileprivate func arabicDescriptor(weight: CGFloat, size: CGFloat) -> UIFontDescriptor? {
        switch self {
        case .serif, .serifItalic:
            variableDescriptor(name: "NotoNaskhArabic-Regular", weight: weight, size: size)
        // IDs stay Latin, but metadata ("3 days", origins) still needs joined Arabic letters.
        case .sans, .ids, .code:
            UIFontDescriptor(name: weight < 450 ? "IBMPlexSansArabic-Regular"
                             : weight < 550 ? "IBMPlexSansArabic-Medium" : "IBMPlexSansArabic-SemiBold",
                             size: size)
        }
    }
}

/// A style from the type scale in handover section 8. Each one is tied to a Dynamic Type text style,
/// so its size and line height grow with the user's setting.
struct TypeStyle: Sendable {
    var family: TypeFamily
    /// The `wght` axis value: 400 regular, 500 medium, 600 semibold.
    var weight: CGFloat
    var size: CGFloat
    /// Distance between baselines at the default text size, in points.
    var lineHeight: CGFloat?
    var textStyle: UIFont.TextStyle
    /// Letter spacing in em.
    var tracking: CGFloat = 0
    var uppercase = false
    /// Arabic reading text sets taller than Latin: about 1.8 for the body (section 9).
    var arabicLineFactor: CGFloat?

    /// The font at the given content size, with the Arabic companion in its cascade list.
    func uiFont(for category: UIContentSizeCategory) -> UIFont {
        let scaled = scaledValue(size, for: category)
        var descriptor = variableDescriptor(name: family.latinName, weight: weight, size: scaled)
        if family == .ids {
            // Tabular figures: 2a1 and 12b3 keep their columns.
            descriptor = descriptor.addingAttributes([.featureSettings: [[
                UIFontDescriptor.FeatureKey.type: kNumberSpacingType,
                UIFontDescriptor.FeatureKey.selector: kMonospacedNumbersSelector
            ]]])
        }
        if let arabic = family.arabicDescriptor(weight: weight, size: scaled) {
            descriptor = descriptor.addingAttributes([.cascadeList: [arabic]])
        }
        return UIFont(descriptor: descriptor, size: scaled)
    }

    func scaledValue(_ value: CGFloat, for category: UIContentSizeCategory) -> CGFloat {
        UIFontMetrics(forTextStyle: textStyle)
            .scaledValue(for: value, compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
    }
}

/// A descriptor for a variable font with its `wght` axis set.
private func variableDescriptor(name: String, weight: CGFloat, size: CGFloat) -> UIFontDescriptor {
    let wghtAxis = 0x7767_6874 // 'wght'
    return UIFontDescriptor(name: name, size: size).addingAttributes([
        UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [wghtAxis: weight]
    ])
}

extension TypeStyle {
    // Reading, in Newsreader
    static let noteTitle = TypeStyle(family: .serif, weight: 500, size: 26, lineHeight: 30, textStyle: .title1)
    static let noteTitleOpen = TypeStyle(family: .serif, weight: 500, size: 30, lineHeight: 35, textStyle: .title1)
    static let noteTitleFocus = TypeStyle(family: .serif, weight: 500, size: 34, lineHeight: 38, textStyle: .title1)
    static let viewTitle = TypeStyle(family: .serif, weight: 500, size: 26, lineHeight: 30, textStyle: .title2)
    static let viewTitleRegular = TypeStyle(family: .serif, weight: 500, size: 28, lineHeight: 32, textStyle: .title2)
    static let stepTitle = TypeStyle(family: .serif, weight: 500, size: 22, lineHeight: 27, textStyle: .title3)
    static let readingBody = TypeStyle(family: .serif, weight: 400, size: 17, lineHeight: 27, textStyle: .body, arabicLineFactor: 1.8)
    static let readingBodyOpen = TypeStyle(family: .serif, weight: 400, size: 18, lineHeight: 29, textStyle: .body, arabicLineFactor: 1.8)
    static let readingBodyFocus = TypeStyle(family: .serif, weight: 400, size: 19.5, lineHeight: 31, textStyle: .body, arabicLineFactor: 1.8)
    static let captureField = TypeStyle(family: .serif, weight: 400, size: 19, lineHeight: 27, textStyle: .title3)
    static let captureFieldTabletop = TypeStyle(family: .serif, weight: 400, size: 26, lineHeight: 36, textStyle: .title3)
    static let slip = TypeStyle(family: .serif, weight: 400, size: 16, lineHeight: 22, textStyle: .callout)

    // Voice, in Newsreader Italic
    static let reason = TypeStyle(family: .serifItalic, weight: 400, size: 15, lineHeight: 20, textStyle: .subheadline)
    static let prompt = TypeStyle(family: .serifItalic, weight: 400, size: 16, lineHeight: 22, textStyle: .callout)
    static let emptyState = TypeStyle(family: .serifItalic, weight: 400, size: 17, lineHeight: 25, textStyle: .body)

    // Interface, in Hanken Grotesk
    static let control = TypeStyle(family: .sans, weight: 500, size: 15, textStyle: .subheadline)
    static let controlStrong = TypeStyle(family: .sans, weight: 600, size: 15, textStyle: .subheadline)
    static let supporting = TypeStyle(family: .sans, weight: 400, size: 13, lineHeight: 18, textStyle: .footnote)
    static let sectionLabel = TypeStyle(family: .sans, weight: 600, size: 11, textStyle: .caption2, tracking: 0.08, uppercase: true)

    // Identifiers, in Hanken Grotesk semibold with tabular figures
    static let openNoteID = TypeStyle(family: .ids, weight: 600, size: 14, textStyle: .footnote)
    static let listID = TypeStyle(family: .ids, weight: 600, size: 12, textStyle: .caption1)
    static let badge = TypeStyle(family: .ids, weight: 600, size: 12, textStyle: .caption1)
}

private struct TypeStyleModifier: ViewModifier {
    let style: TypeStyle
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        let category = UIContentSizeCategory(dynamicTypeSize)
        let size = style.scaledValue(style.size, for: category)
        var lineHeight = style.lineHeight.map { style.scaledValue($0, for: category) }
        if let factor = style.arabicLineFactor, locale.language.languageCode == .arabic {
            lineHeight = max(lineHeight ?? 0, size * factor)
        }
        return content
            .font(Font(style.uiFont(for: category) as CTFont))
            .lineHeight(lineHeight.map { .exact(points: $0) })
            .tracking(style.tracking * size)
            .textCase(style.uppercase ? .uppercase : nil)
    }
}

extension View {
    /// Sets text in one of the styles from the type scale.
    func typeStyle(_ style: TypeStyle) -> some View {
        modifier(TypeStyleModifier(style: style))
    }
}
