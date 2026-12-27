import SwiftUI
import SlipboxCore

/// A quoted slip or highlight with its source (Lamplight, Dec 19): a raised card with a hairline, a
/// coral opening mark, the quote in Newsreader, and the source inside the card under a hairline as a
/// book symbol and secondary text. No fill colour behind the words, no side border. Same in light.
struct SourceQuote: View {
    let text: String
    var source: Source? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: "“")
                .typeStyle(TypeStyle(family: .serif, weight: 500, size: 34, lineHeight: 20, textStyle: .title1))
                .foregroundStyle(.token(.accent))
                .frame(height: 16, alignment: .bottom)
                .accessibilityHidden(true)
            UserText(text: text, style: .quote)
            if let source {
                VStack(alignment: .leading, spacing: 10) {
                    Rectangle().fill(.token(.rule)).frame(height: 1)
                    SourceCitation(source: source)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.token(.card))
                .strokeBorder(.token(.rule), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// "📖 Author, *Title* (2019)": a source as a book symbol and secondary text.
struct SourceCitation: View {
    let source: Source

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "book")
                .font(.footnote)
                .foregroundStyle(.token(.muted))
                .accessibilityLabel(Text("Source"))
            (Text(verbatim: source.author.isEmpty ? "" : "\(source.author), ")
             + Text(verbatim: source.title).italic()
             + Text(verbatim: source.year.isEmpty ? "" : " (\(source.year))"))
                .typeStyle(.supporting)
                .foregroundStyle(.token(.muted))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension TypeStyle {
    /// A quoted slip or highlight: Newsreader 16 on 1.42.
    static let quote = TypeStyle(family: .serif, weight: 400, size: 16, lineHeight: 23, textStyle: .callout)
}
