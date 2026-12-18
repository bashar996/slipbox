import SwiftUI
import UIKit
import UniformTypeIdentifiers
import SlipboxCore

/// The Project toolbar (handover section 6): Export as Markdown, then More (Copy Markdown, + Bridge,
/// Delete project), with Back first in compact width, and Search last. Also owns the exporter and the
/// delete confirmation. With no project it adds only Search.
struct ProjectToolbar: ViewModifier {
    let project: Project?
    /// Compact width: returns to the project list.
    let back: (() -> Void)?
    var search = true

    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @State private var exporting = false
    @State private var confirmingDelete = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                if let back {
                    ToolbarItem(placement: .navigation) {
                        Button("Back", systemImage: "chevron.backward", action: back)
                    }
                    .visibilityPriority(.high)
                }
                if let project {
                    ToolbarItem(placement: .primaryAction) {
                        // Audit: a symbol and its title.
                        Button("Export", systemImage: "square.and.arrow.up") { exporting = true }
                            .labelStyle(.titleAndIcon)
                            .accessibilityLabel(Text("Export as Markdown"))
                    }
                    // Audit: the system's overflow menu, not a custom "…" button.
                    ToolbarItemGroup(placement: .secondaryAction) {
                        Button("Copy Markdown", systemImage: "doc.on.doc") {
                            UIPasteboard.general.string = projectMarkdown(project, store.box)
                            store.showToast("Draft copied as Markdown.")
                        }
                        Button("Add a bridge", systemImage: "plus") { store.appendBridge(in: project.id) }
                        Button("Delete project", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                    }
                }
                if search { SearchToolbarItem() }
            }
            .fileExporter(isPresented: $exporting,
                          document: project.map { MarkdownDocument(text: projectMarkdown($0, store.box)) },
                          contentType: UTType(filenameExtension: "md") ?? .plainText,
                          defaultFilename: project.map(projectFileName) ?? "draft.md") { result in
                if case .success = result { store.showToast("Draft downloaded as Markdown.") }
            }
            .confirmationDialog(Text("Delete \"\(trunc(project?.title ?? "", 40))\"?"), isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete project", role: .destructive) {
                    guard let project else { return }
                    store.deleteProject(project.id)
                    app.openProject = nil
                }
            } message: {
                Text("The notes stay in your slip-box. Only this draft and its bridges are removed.")
            }
    }
}
