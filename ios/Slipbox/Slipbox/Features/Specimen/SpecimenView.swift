#if DEBUG
import SwiftUI
import UIKit

/// Milestone M1's specimen screen: every colour token in both themes, every type style, and a check
/// that each bundled font loaded. Debug builds only, reached from the bottom of the Library tab.
struct SpecimenView: View {
    @Environment(\.colorScheme) private var systemScheme
    @State private var scheme: ColorScheme?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Picker(selection: $scheme) {
                    Text(verbatim: "System").tag(ColorScheme?.none)
                    Text(verbatim: "Light").tag(ColorScheme?.some(.light))
                    Text(verbatim: "Dark").tag(ColorScheme?.some(.dark))
                } label: {
                    Text(verbatim: "Appearance")
                }
                .pickerStyle(.segmented)

                section("Colour") {
                    ForEach(ColorToken.allCases) { token in
                        ColorRow(token: token)
                    }
                }

                section("Type") {
                    ForEach(TypeSample.all) { sample in
                        TypeRow(sample: sample)
                    }
                }

                section("Fonts") {
                    ForEach(FontCheck.all, id: \.self) { name in
                        FontCheckRow(postScriptName: name)
                    }
                }
            }
            .padding(16)
        }
        .background { Backdrop() }
        .navigationTitle(Text(verbatim: "Design specimen"))
        .environment(\.colorScheme, scheme ?? systemScheme)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: title)
                .typeStyle(.sectionLabel)
                .foregroundStyle(.token(.muted))
            VStack(alignment: .leading, spacing: 10) {
                content()
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .pageSurface(.b)
        }
    }
}

/// One token with its light and dark values side by side, whatever the current appearance.
private struct ColorRow: View {
    let token: ColorToken

    var body: some View {
        HStack(spacing: 10) {
            Text(verbatim: token.rawValue)
                .typeStyle(.listID)
                .foregroundStyle(.token(.ink))
                .frame(maxWidth: .infinity, alignment: .leading)
            swatch(.light)
            swatch(.dark)
        }
        .accessibilityElement(children: .combine)
    }

    private func swatch(_ scheme: ColorScheme) -> some View {
        // Swatches sit on their own theme's `bg` so translucent tokens show as they will on screen.
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(.token(token))
            .background(.token(.bg), in: .rect(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.token(.rule), lineWidth: 1)
            }
            .frame(width: 64, height: 32)
            .environment(\.colorScheme, scheme)
    }
}

private struct TypeSample: Identifiable {
    let name: String
    let style: TypeStyle
    let text: String
    var arabic: String?
    var tint: ColorToken = .ink
    var id: String { name }

    // Samples are the ones in tokens.json.
    static let all: [TypeSample] = [
        .init(name: "Note title", style: .noteTitle, text: "Design is a process of alternating search and decision", arabic: "قيمة الملاحظة في روابطها"),
        .init(name: "Note title, open", style: .noteTitleOpen, text: "Design is a process of alternating search and decision"),
        .init(name: "Note title, focus", style: .noteTitleFocus, text: "Design is a process of alternating search and decision"),
        .init(name: "View title", style: .viewTitle, text: "Literature notes", arabic: "ملاحظات القراءة"),
        .init(name: "View title, regular", style: .viewTitleRegular, text: "Literature notes"),
        .init(name: "Step title", style: .stepTitle, text: "What's the idea, in your own words?"),
        .init(name: "Reading body", style: .readingBody, text: "Most accounts of the design process describe the same rhythm: open up the space, then close it down to commit.", arabic: "قيمة الملاحظة في روابطها. اعتنِ بالصندوق قليلًا كل يوم: أعطِ الروابط أسبابها، واربط الجزر."),
        .init(name: "Reading body, open", style: .readingBodyOpen, text: "Most accounts of the design process describe the same rhythm: open up the space, then close it down to commit."),
        .init(name: "Reading body, focus", style: .readingBodyFocus, text: "Most accounts of the design process describe the same rhythm: open up the space, then close it down to commit."),
        .init(name: "Capture field", style: .captureField, text: "Don't polish it. Just catch it."),
        .init(name: "Capture field, tabletop", style: .captureFieldTabletop, text: "Don't polish it. Just catch it."),
        .init(name: "Slip", style: .slip, text: "crit sessions: loudest framing wins. silent sketching first?"),
        .init(name: "Reason", style: .reason, text: "Separates the construct from its proxy."),
        .init(name: "Prompt", style: .prompt, text: "What would someone who disagrees with this say?"),
        .init(name: "Empty state", style: .emptyState, text: "No literature notes yet."),
        .init(name: "Control", style: .control, text: "Save to inbox", arabic: "حفظ في الوارد"),
        .init(name: "Control, semibold", style: .controlStrong, text: "Save to inbox"),
        .init(name: "Supporting", style: .supporting, text: "Fleeting notes are reminders, not knowledge.", arabic: "الملاحظات العابرة تذكيرات، لا معرفة."),
        .init(name: "Section label", style: .sectionLabel, text: "Backlinks · 2"),
        .init(name: "Open note ID", style: .openNoteID, text: "2a1", tint: .accent),
        .init(name: "List ID", style: .listID, text: "1a2"),
        .init(name: "Badge", style: .badge, text: "7")
    ]
}

private struct TypeRow: View {
    let sample: TypeSample

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: sample.name)
                .typeStyle(.listID)
                .foregroundStyle(.token(.muted))
            Text(verbatim: sample.text)
                .typeStyle(sample.style)
                .foregroundStyle(.token(sample.tint))
            if let arabic = sample.arabic {
                Text(verbatim: arabic)
                    .typeStyle(sample.style)
                    .foregroundStyle(.token(.ink))
                    .environment(\.layoutDirection, .rightToLeft)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

private enum FontCheck {
    static let all = [
        "Newsreader16pt-Regular", "Newsreader16pt-Italic", "HankenGrotesk-Regular", "JetBrainsMono-Regular",
        "NotoNaskhArabic-Regular", "IBMPlexSansArabic-Regular", "IBMPlexSansArabic-Medium", "IBMPlexSansArabic-SemiBold"
    ]
}

private struct FontCheckRow: View {
    let postScriptName: String

    var body: some View {
        let loaded = UIFont(name: postScriptName, size: 12) != nil
        HStack {
            Text(verbatim: postScriptName)
                .typeStyle(.listID)
                .foregroundStyle(.token(.ink))
            Spacer()
            Text(verbatim: loaded ? "Loaded" : "Missing")
                .typeStyle(.supporting)
                .foregroundStyle(loaded ? .token(.ink4) : .token(.accent))
        }
    }
}

#Preview("Light") {
    NavigationStack { SpecimenView() }
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    NavigationStack { SpecimenView() }
        .preferredColorScheme(.dark)
}
#endif
