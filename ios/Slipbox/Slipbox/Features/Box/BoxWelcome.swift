import SwiftUI
import SlipboxCore

/// The empty box: three steps to a first permanent note (handover section 7; prototype `vNote` when
/// there is no note).
struct BoxWelcome: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture

    var body: some View {
        let slips = store.box.fleeting.count
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel("Your slip-box is empty")
                    ViewTitle("Every slip-box starts with one note. The connections come later, on their own.")
                        .fixedSize(horizontal: false, vertical: true)
                }
                .riseIn()
                step(1, "Catch a fleeting thought", "Anything that occurs to you. You'll process it later.") {
                    app.tab = .capture
                }
                .riseIn(delay: 0.035)
                step(2, "Read with a pen in hand", "Add a source, then keep brief literature notes in your own words, with the page.") {
                    app.librarySection = store.box.sources.isEmpty ? .sources : .lit
                    app.tab = .library
                }
                .riseIn(delay: 0.07)
                step(3, "Write permanent note 1", "One idea, in full sentences, as if for someone who hasn't read what you read.", primary: true) {
                    app.createAndOpen("1", in: store)
                }
                .riseIn(delay: 0.105)
                if slips > 0 {
                    Button("\(slips) slips waiting in your inbox") { app.tab = .inbox }
                        .buttonStyle(.plain)
                        .typeStyle(.control)
                        .foregroundStyle(.token(.accent))
                        .frame(minHeight: 44)
                }
            }
            .padding(posture.isRegular ? 28 : 20)
            .frame(maxWidth: 620, alignment: .leading)
        }
    }

    private func step(_ n: Int, _ title: LocalizedStringKey, _ detail: LocalizedStringKey, primary: Bool = false,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(verbatim: "\(n)")
                    .typeStyle(.openNoteID)
                    .foregroundStyle(.token(primary ? .paper : .accent))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .typeStyle(.controlStrong)
                    Text(detail)
                        .typeStyle(.supporting)
                        .opacity(primary ? 0.8 : 1)
                        .foregroundStyle(.token(primary ? .paper : .ink4))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.token(primary ? .paper : .ink))
            .padding(14)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(primary ? .token(.ink) : .token(.surface).opacity(0.5))
                    .strokeBorder(primary ? .token(.ink) : .token(.ink).opacity(0.1), lineWidth: 1)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
