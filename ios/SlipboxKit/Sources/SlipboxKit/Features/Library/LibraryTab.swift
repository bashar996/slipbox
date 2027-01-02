import SwiftUI
import SlipboxCore

/// The Library tab (handover sections 6 and 7). Page A is the list of sections, page B the chosen
/// section (Literature notes when none is chosen). In compact width the list comes first and each
/// section is pushed; the stack is driven by `app.librarySection` and `app.openProject`, so launch
/// arguments and Search can open a section or a project.
///
/// Projects reuses the two pages one level down: in regular width page A becomes the project list or
/// the open project's outline, and page B the draft.
struct LibraryTab: View {
    @Environment(\.posture) private var posture

    var body: some View {
        if posture.isRegular {
            RegularLibrary()
        } else {
            CompactLibrary()
        }
    }
}

/// A screen pushed on the compact Library stack.
enum LibraryRoute: Hashable {
    case section(LibrarySection)
    case project(String)
}

private struct CompactLibrary: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        NavigationStack(path: path) {
            LibraryList()
                .screenBackdrop()
                .toolbar { SearchToolbarItem() }
                .navigationDestination(for: LibraryRoute.self) { route in
                    switch route {
                    case .section(let section):
                        LibrarySectionView(section: section)
                            .screenBackdrop()
                            .namedBack()
                    case .project(let id):
                        ProjectDraftView(projectId: id)
                            .screenBackdrop()
                            .navigationBarBackButtonHidden(true)
                            .modifier(ProjectToolbar(project: store.project(id), back: { app.openProject = nil }))
                    }
                }
        }
        .barInk()
    }

    /// The stack as a function of the app state, and back again when the user pops.
    private var path: Binding<[LibraryRoute]> {
        Binding {
            guard let section = app.librarySection else { return [] }
            var routes: [LibraryRoute] = [.section(section)]
            if section == .projects, let id = app.openProject, store.project(id) != nil { routes.append(.project(id)) }
            return routes
        } set: { routes in
            var section: LibrarySection?
            var project: String?
            for route in routes {
                switch route {
                case .section(let s): section = s
                case .project(let id): project = id
                }
            }
            app.librarySection = section
            app.openProject = project
        }
    }
}

private struct RegularLibrary: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture

    private var section: LibrarySection { app.librarySection ?? .lit }

    /// The draft on page B: the open project, or the first one, as the prototype shows.
    private var project: Project? { store.project(app.openProject) ?? store.box.projects.first }

    var body: some View {
        NavigationStack {
            TwoPage(stripWhileTyping: section == .projects) {
                if section == .projects {
                    if posture == .tabletop, let project {
                        // Half folded on a table: the shelf or the outline board at your hands (item 8).
                        TabletopTools(projectId: project.id)
                    } else if let id = app.openProject, store.project(id) != nil {
                        ProjectOutlineView(projectId: id)
                    } else {
                        ProjectListView()
                    }
                } else if section == .graph {
                    ScrollView {
                        GraphFilterPanel().padding(16)
                    }
                } else {
                    LibraryList()
                }
            } pageB: {
                if section == .projects {
                    if let project {
                        ProjectDraftView(projectId: project.id)
                    } else {
                        ProjectsEmptyView()
                    }
                } else {
                    LibrarySectionView(section: section)
                }
            }
            .screenBackdrop()
            // The graph brings its own toolbar, Search included.
            .modifier(ProjectToolbar(project: section == .projects ? project : nil, back: nil, search: section != .graph))
        }
        .barInk()
    }
}

/// One Library section's page. In compact it is pushed and gets the system back button.
struct LibrarySectionView: View {
    let section: LibrarySection
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture

    var body: some View {
        Group {
            switch section {
            case .lit: LiteratureNotesView()
            case .sources: SourcesView()
            case .index: IndexView()
            case .projects: ProjectListView()
            case .graph:
                GraphScreen(origin: .library)
                    .onAppear { app.graphOrigin = .library }
                    .onDisappear { if app.graphOrigin == .library { app.graphOrigin = nil } }
            }
        }
        .toolbar {
            // In regular width the tab's stack carries Search; the graph carries its own.
            if !posture.isRegular && section != .graph { SearchToolbarItem() }
        }
    }
}

#Preview("Library, open") {
    let store = BoxStore(persistence: MemoryBoxPersistence())
    store.replace(with: Box.sample(now: store.now))
    let app = AppState()
    app.librarySection = .projects
    app.openProject = "p1"
    return LibraryTab()
        .environment(store)
        .environment(app)
        .environment(\.posture, .open)
}
