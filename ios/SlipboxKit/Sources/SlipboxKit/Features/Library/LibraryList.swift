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
                    row(.lit, symbol: "text.quote", label: "Literature notes", sub: "Brief, in your words, with the page", count: "\(store.box.lit.count)")
                    row(.sources, symbol: "book.closed", label: "Sources", sub: "Books, papers and talks you cite", count: "\(store.box.sources.count)")
                }
                group("Finding") {
                    row(.index, symbol: "number", label: "Index", sub: "Entry points, not categories", count: "\(store.box.index.count)")
                    row(.graph, symbol: "point.3.connected.trianglepath.dotted", label: "Graph", sub: "How the box hangs together", count: nil)
                }
                group("Writing") {
                    row(.projects, symbol: "doc.text", label: "Projects", sub: "Drafts assembled from notes", count: "\(store.box.projects.count)")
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
                        RowChevron()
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

    private func row(_ section: LibrarySection, symbol: String, label: LocalizedStringKey, sub: LocalizedStringKey, count: String?) -> some View {
        let selected = current == section
        return Button {
            app.librarySection = section
        } label: {
            HStack(spacing: 12) {
                RowSymbol(symbol, color: selected ? .accent : .ink3)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(label).typeStyle(.controlStrong).foregroundStyle(.token(.ink))
                    Text(sub).typeStyle(.supporting).foregroundStyle(.token(.ink4))
                }
                Spacer(minLength: 8)
                if let count {
                    Text(verbatim: count)
                        .typeStyle(.badge)
                        .foregroundStyle(.token(.ink3))
                } else {
                    RowChevron()
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(minHeight: 52)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.token(.selRow))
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
            HStack(spacing: 12) {
                RowSymbol("gearshape")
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
                RowChevron()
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

/// A row's leading symbol: one size, weight and width, so the labels line up.
private struct RowSymbol: View {
    let name: String
    let color: ColorToken

    init(_ name: String, color: ColorToken = .ink3) {
        self.name = name; self.color = color
    }

    var body: some View {
        Image(systemName: name)
            .font(.body)
            .foregroundStyle(.token(color))
            .frame(width: 26)
            .accessibilityHidden(true)
    }
}

/// "Opens something", at the end of a row without a count.
private struct RowChevron: View {
    var body: some View {
        Image(systemName: "chevron.forward")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.token(.muted))
            .accessibilityHidden(true)
    }
}
