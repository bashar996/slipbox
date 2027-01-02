import SwiftUI
import SlipboxCore

// Build list item 11, graph filters: what the graph shows at full strength, by kind of note, link type
// and "around". The rest is dimmed, not removed. On two pages the filters sit on page A above the
// selected note; on one page they open from the Filters button in a sheet. The filter itself is in
// SlipboxCore (`GraphFilter`, `applyGraphFilter`).

struct GraphFilterPanel: View {
    /// False in the sheet, whose title already says it.
    var showsHeading = true
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.colorScheme) private var colorScheme

    /// The graph's centre, for "2a1 · 2 steps": the Box tab's current note, as the graph uses.
    private var center: String? { store.note(app.currentNote)?.id ?? store.liveNotes.first?.id }

    var body: some View {
        @Bindable var app = app
        let model = GraphModel(notes: store.liveNotes, byId: store.liveById, mode: app.graphMode, center: center,
                               depth: app.graphDepth, picked: nil, filter: app.graphFilter, projects: store.box.projects)
        let shown = model.shownCount, total = model.graph.nodes.count
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                if showsHeading { SectionLabel("Filters") }
                Spacer()
                if app.graphFilter.isActive {
                    Text("\(shown) of \(total) notes")
                        .typeStyle(.listID)
                        .foregroundStyle(.token(.muted))
                }
            }

            group("Show") {
                chip(Text("With a source"), on: app.graphFilter.withSource) { app.graphFilter.withSource.toggle() }
                chip(Text("Without a source"), on: app.graphFilter.withoutSource) { app.graphFilter.withoutSource.toggle() }
            }

            group("Links") {
                ForEach(GraphFilter.EdgeKind.allCases, id: \.self) { kind in
                    chip(Text(label(kind)), on: app.graphFilter.edges.contains(kind), sample: sample(kind)) {
                        if app.graphFilter.edges.contains(kind) { app.graphFilter.edges.remove(kind) } else { app.graphFilter.edges.insert(kind) }
                    }
                }
            }

            group("Around") {
                chip(Text("Everything"), on: app.graphFilter.around == .everything) { app.graphFilter.around = .everything }
                if let center {
                    ForEach([1, 2], id: \.self) { steps in
                        let here = GraphFilter.Around.note(center, steps: steps)
                        chip(Text("\(isolatedID(center)) · \(steps) steps"),
                             on: app.graphFilter.around == here) { app.graphFilter.around = here }
                    }
                }
                chip(Text("Islands"), on: app.graphFilter.around == .islands) { app.graphFilter.around = .islands }
                ForEach(store.box.projects.prefix(4)) { p in
                    let title = jsTrim(p.title).isEmpty ? p.kind : trunc(p.title, 24)
                    let full = jsTrim(p.title).isEmpty ? p.kind : p.title
                    chip(Text(verbatim: title), on: app.graphFilter.around == .project(p.id),
                         accessibility: Text("\(full), project")) {
                        app.graphFilter.around = .project(p.id)
                    }
                }
            }

            if app.graphFilter.isActive {
                Button("Clear filters") { app.graphFilter = GraphFilter() }
                    .buttonStyle(.slipboxGhost)
                    .padding(.top, 4)
            }
        }
    }

    private func group<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .typeStyle(.sectionLabel)
                .foregroundStyle(.token(.muted))
                .accessibilityAddTraits(.isHeader)
            FlowLayout(spacing: 6) { content() }
        }
    }

    private func chip(_ title: Text, on: Bool, sample: LegendRow<EmptyView>.Kind? = nil, accessibility: Text? = nil,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                // A chip that is on is dark in both modes, so its sample takes the dark colours.
                if let sample { LineSample(kind: sample, on: on).environment(\.colorScheme, on ? .dark : colorScheme) }
                title
            }
            .typeStyle(.controlStrong)
            .padding(.horizontal, 12)
            .frame(minHeight: 40)
            .foregroundStyle(on ? Color.token(.selLabel) : Color.token(.ink2))
            .background {
                Capsule().fill(on ? Color.token(.selFill) : Color.clear)
                Capsule().strokeBorder(Color.token(.edge), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibility ?? title)
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    private func label(_ kind: GraphFilter.EdgeKind) -> LocalizedStringKey {
        switch kind {
        case .sequence: "Sequence"
        case .untyped: "No type"
        case .typed(let t): t.label
        }
    }

    private func sample(_ kind: GraphFilter.EdgeKind) -> LegendRow<EmptyView>.Kind {
        switch kind {
        case .sequence: .sequence
        case .untyped: .reason
        case .typed(let t): .typed(t)
        }
    }
}

/// The chip's short sample of the edge's stroke.
private struct LineSample: View {
    let kind: LegendRow<EmptyView>.Kind
    let on: Bool
    var body: some View {
        Canvas { context, size in
            var path = Path()
            path.move(to: CGPoint(x: 1, y: size.height / 2))
            path.addLine(to: CGPoint(x: size.width - 1, y: size.height / 2))
            switch kind {
            case .sequence:
                context.stroke(path, with: .color(on ? .token(.selLabel).opacity(0.8) : .token(.graphSeq)), lineWidth: 2)
            case .reason:
                context.stroke(path, with: .color(on ? .token(.selLabel).opacity(0.8) : .token(.edge)), lineWidth: 2)
            case .noReason:
                context.stroke(path, with: .color(on ? .token(.selLabel).opacity(0.8) : .token(.edge)), style: StrokeStyle(lineWidth: 2, dash: [4, 5]))
            case .typed(let t):
                context.stroke(path, with: .color(.token(t.color)), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: t.dash))
            }
        }
        .frame(width: 18, height: 6)
        .accessibilityHidden(true)
    }
}
