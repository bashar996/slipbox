import SwiftUI

/// Type and surfaces used only inside Library and Projects, sized as the prototype sets them.
extension TypeStyle {
    /// A book title heading a group of literature notes: italic, as titles are (section 8).
    static let bookTitle = TypeStyle(family: .serifItalic, weight: 500, size: 19, lineHeight: 24, textStyle: .title3)
    /// A source title in the sources list.
    static let sourceTitle = TypeStyle(family: .serifItalic, weight: 400, size: 16, lineHeight: 21, textStyle: .callout)
    /// A literature note, an index term or a note title in a draft.
    static let libraryText = TypeStyle(family: .serif, weight: 400, size: 16, lineHeight: 24, textStyle: .callout, arabicLineFactor: 1.8)
    static let indexTerm = TypeStyle(family: .serif, weight: 500, size: 17, lineHeight: 22, textStyle: .body)
    static let draftNoteTitle = TypeStyle(family: .serif, weight: 500, size: 20, lineHeight: 25, textStyle: .title3)
    static let projectTitle = TypeStyle(family: .serif, weight: 500, size: 19, lineHeight: 24, textStyle: .title3)
}

/// A tinted card for the add forms and the reading composer.
struct FormCard<Content: View>: View {
    var fill: ColorToken = .surface
    var border: ColorToken = .rule
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.token(fill).opacity(0.45))
                    .strokeBorder(border == .rule ? AnyShapeStyle(.cardEdge(light: .token(.rule).opacity(0.5)))
                                  : AnyShapeStyle(.token(border).opacity(0.5)), lineWidth: 1)
            }
    }
}

/// A field error under a form, in accent with the words carrying the meaning.
struct FieldError: View {
    let text: LocalizedStringResource
    var body: some View {
        Text(text)
            .typeStyle(.supporting)
            .foregroundStyle(.token(.accent))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A page header: the view title and its supporting line.
struct LibraryHeader: View {
    let title: LocalizedStringKey
    let intro: LocalizedStringKey
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewTitle(title)
            SupportingText(intro)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    /// The padding of a Library page.
    func libraryPagePadding(_ regular: Bool) -> some View {
        padding(.horizontal, regular ? 28 : 18).padding(.vertical, regular ? 24 : 12)
    }
}

/// A text button ("Develop →", "Write a bridge", "‹ Projects"): coloured words, no chrome, with the
/// 44 pt hit area inside the button so the whole target responds.
struct LibraryLinkStyle: ButtonStyle {
    var style: TypeStyle
    var color: ColorToken

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .typeStyle(style)
            .foregroundStyle(.token(color))
            .opacity(configuration.isPressed ? 0.6 : 1)
            .frame(minHeight: 44)
            .contentShape(.rect)
    }
}
