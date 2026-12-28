import SwiftUI
import SlipboxCore

/// Library's page A: Reading, Finding and Writing, then Settings & data at the bottom
/// (handover section 6, Library row). Choosing a row sets `app.librarySection`; in compact width that
/// pushes the section.
struct LibraryList: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture

    /// The highlighted row in regular width, where Literature notes shows when nothing is chosen.
    private var current: LibrarySection? { posture.isRegular ? (app.librarySection ?? .lit) : nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    ViewTitle("Library")
                    SupportingText("What you read, how you find it, and what you write from it.")
                }
                .padding(.horizontal, 8)

                group("Reading") {
                    row(.lit, glyph: "¶", label: "Literature notes", sub: "Brief, in your words, with the page", count: "\(store.box.lit.count)")
                    row(.sources, glyph: "§", label: "Sources", sub: "Books, papers and talks you cite", count: "\(store.box.sources.count)")
                }
                group("Finding") {
                    row(.index, glyph: "#", label: "Index", sub: "Entry points, not categories", count: "\(store.box.index.count)")
                    row(.graph, glyph: "◎", label: "Graph", sub: "How the box hangs together", count: "›")
                }
                group("Writing") {
                    row(.projects, glyph: "✎", label: "Projects", sub: "Drafts assembled from notes", count: "\(store.box.projects.count)")
                }

                Spacer(minLength: 12)

                settingsRow
                #if DEBUG
                NavigationLink {
                    SpecimenView()
                } label: {
                    HStack {
                        Text("Design specimen").typeStyle(.control).foregroundStyle(.token(.ink3))
                        Spacer()
                        Text(verbatim: "›").foregroundStyle(.token(.muted)).accessibilityHidden(true)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                #endif
            }
            .padding(posture.isRegular ? 18 : 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollContentBackground(.hidden)
    }

    private func group<Rows: View>(_ title: LocalizedStringKey, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            SectionLabel(title).padding(.horizontal, 8).padding(.bottom, 4)
            rows()
        }
    }

    private func row(_ section: LibrarySection, glyph: String, label: LocalizedStringKey, sub: LocalizedStringKey, count: String) -> some View {
        let selected = current == section
        return Button {
            app.librarySection = section
        } label: {
            HStack(spacing: 12) {
                Text(verbatim: glyph)
                    .typeStyle(.readingBody)
                    .foregroundStyle(.token(.ink3))
                    .frame(width: 22)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(label).typeStyle(.controlStrong).foregroundStyle(.token(.ink))
                    Text(sub).typeStyle(.supporting).foregroundStyle(.token(.ink4))
                }
                Spacer(minLength: 8)
                Text(verbatim: count)
                    .typeStyle(.badge)
                    .foregroundStyle(.token(.ink3))
                    .accessibilityHidden(section == .graph)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(minHeight: 52)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.token(.surface).opacity(0.75))
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var settingsRow: some View {
        Button {
            app.settingsPresented = true
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Settings & data").typeStyle(.controlStrong).foregroundStyle(.token(.ink))
                    HStack(spacing: 6) {
                        Circle().fill(.token(store.saveState == .failed ? .accent : .green)).frame(width: 6, height: 6)
                            .accessibilityHidden(true)
                        Text(store.saveState == .saving ? "Saving…" : "Saved on this device")
                            .typeStyle(.supporting)
                            .foregroundStyle(.token(.ink4))
                    }
                }
                Spacer()
                Text(verbatim: "⋯").foregroundStyle(.token(.muted)).accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minHeight: 52)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.token(.rule), lineWidth: 1)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
