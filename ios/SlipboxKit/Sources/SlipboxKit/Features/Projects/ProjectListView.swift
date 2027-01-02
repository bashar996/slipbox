import SwiftUI
import SlipboxCore

/// The project list (handover section 7, Projects; prototype `projList`): kind, title and note count
/// per project, and a field to start a new one. Choosing a project sets `app.openProject`. In regular
/// width this is page A, with a link back to the Library list at the top.
struct ProjectListView: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture

    @State private var draft = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if posture.isRegular {
                    Button("‹ Library") { app.librarySection = nil }
                        .buttonStyle(LibraryLinkStyle(style: .control, color: .ink3))
                }
                LibraryHeader(title: "Projects", intro: "Never start from a blank page. Pull notes in, put them in order, then bridge the gaps.")
                    .padding(.bottom, 6)

                ForEach(store.box.projects) { p in
                    projectRow(p)
                }
                if store.box.projects.isEmpty && !posture.isRegular {
                    EmptyStateText("Start a project when a cluster of notes wants to become something.")
                }

                HStack(spacing: 8) {
                    TextField("New project title…", text: $draft, prompt: Placeholder("New project title…"))
                        .slipboxField()
                        .submitLabel(.done)
                        .onSubmit(add)
                    Button("Add", action: add)
                        .buttonStyle(.slipboxPrimary)
                }
                .padding(.top, 8)
            }
            .libraryPagePadding(posture.isRegular)
        }
    }

    private func projectRow(_ p: Project) -> some View {
        let count = p.items.filter { $0.noteId != nil }.count
        let selected = posture.isRegular && p.id == (store.project(app.openProject) ?? store.box.projects.first)?.id
        return Button {
            app.openProject = p.id
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(localizedKind(p.kind)) · \(count) notes")
                    .typeStyle(.sectionLabel)
                    .foregroundStyle(.token(.muted))
                UserText(text: jsTrim(p.title).isEmpty ? String(localized: "Untitled project") : p.title, style: .projectTitle)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(selected ? .token(.selRow) : .token(.surface).opacity(0.35))
                    .strokeBorder(.token(.rule), lineWidth: 1)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func add() {
        if let id = store.createProject(title: draft) {
            draft = ""
            app.openProject = id
        }
    }
}

/// Page B when there are no projects yet.
struct ProjectsEmptyView: View {
    var body: some View {
        EmptyStateText("Start a project when a cluster of notes wants to become something.")
            .multilineTextAlignment(.center)
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
