import SwiftUI
import SlipboxCore

/// Page A of an open project in regular width (handover section 6): a "Projects" link back to the
/// list, the kind, title and meta line, then the outline as short rows (notes, bridges, gaps and
/// deleted notes), and the add bar at the bottom.
struct ProjectOutlineView: View {
    let projectId: String
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        if let p = store.project(projectId) {
            let byId = store.liveById
            let outline = outline(p, liveById: byId)
            VStack(alignment: .leading, spacing: 10) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Button("‹ Projects") { app.openProject = nil }
                            .buttonStyle(LibraryLinkStyle(style: .control, color: .ink3))

                        VStack(alignment: .leading, spacing: 4) {
                            Text(localizedKind(p.kind))
                                .typeStyle(.sectionLabel)
                                .foregroundStyle(.token(.muted))
                            UserText(text: jsTrim(p.title).isEmpty ? String(localized: "Untitled project") : p.title, style: .projectTitle)
                            Text(outline.localizedMeta)
                                .typeStyle(.supporting)
                                .foregroundStyle(.token(.ink4))
                        }
                        .padding(.horizontal, 8)

                        SectionLabel("Outline").padding(.horizontal, 8).padding(.top, 8)

                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(DraftRow.rows(outline)) { r in
                                outlineRow(r, project: p, byId: byId)
                            }
                        }
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(Text("Outline"))
                    }
                    .padding(18)
                }
                ProjectAddBar(project: p)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 14)
            }
        }
    }

    @ViewBuilder
    private func outlineRow(_ r: DraftRow, project p: Project, byId: [String: Note]) -> some View {
        switch r.row {
        case .note(_, let id):
            Button { app.open(id, in: store) } label: {
                HStack(spacing: 12) {
                    IDText(id).frame(minWidth: 30, alignment: .leading)
                    Text(verbatim: trunc(byId[id]?.title ?? "", 60))
                        .typeStyle(.control)
                        .foregroundStyle(.token(.ink))
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        case .bridge(_, let text):
            let shown = jsTrim(text).isEmpty ? String(localized: "Empty bridge") : trunc(text, 40)
            UserText(text: shown, style: .reason, color: .ink3)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(minHeight: 38)
                .background {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(.token(.hl).opacity(0.28))
                        .strokeBorder(.token(.gold).opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
        case .gap(let a, let b, let at):
            GapRow(after: a, before: b) { store.insertBridge(in: p.id, at: at) }
                .padding(.horizontal, 8)
                .padding(.top, 6)
                .overlay(alignment: .top) { DashedRule(color: .accent) }
        case .gone(_, let id):
            Text("\(isolatedID(id)) was deleted from the slip-box.")
                .typeStyle(.supporting)
                .foregroundStyle(.token(.muted))
                .padding(8)
        }
    }
}
