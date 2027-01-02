import SwiftUI
import SlipboxCore

/// The graph (handover sections 5 "Graph" and 7 "Graph"). Shown by the Box tab (origin .box) and by
/// Library (origin .library); Back returns there.
///
/// Around a note or the whole box, drawn with `Canvas`, with pinch to zoom and drag to pan. Every node
/// is also a real button and an accessibility element, in ID order. The selected-note card sits on
/// page A in regular width (so it stays on one side of the fold) and beneath the canvas in compact.
struct GraphScreen: View {
    let origin: GraphOrigin

    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The node the user picked. nil selects the centre.
    @State private var picked: String?
    /// Node positions (0–100) before the last change of centre, mode or depth, to glide from.
    @State private var glideFrom: [String: CGPoint] = [:]
    /// Bumped on every layout change; the canvas animates towards it.
    @State private var generation: Double = 0
    @State private var zoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var drag: CGSize = .zero
    @State private var showingFilters = false

    var body: some View {
        content
            .screenBackdrop()
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Button("Back", systemImage: "chevron.backward", action: back)
                        .barInk()
                }
                .visibilityPriority(.high)
                ToolbarItem(placement: .primaryAction) {
                    Button("Center on a random note", systemImage: "shuffle", action: centerOnRandomNote)
                        .barInk()
                        .disabled(store.liveNotes.count < 2)
                }
                SearchToolbarItem()
            }
    }

    @ViewBuilder
    private var content: some View {
        let notes = store.liveNotes
        if notes.isEmpty {
            EmptyStateText("Nothing to map yet. The graph grows as you file and link notes.")
                .multilineTextAlignment(.center)
                .padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let model = GraphModel(notes: notes, byId: store.liveById, mode: app.graphMode,
                                   center: centerId(notes), depth: app.graphDepth, picked: picked,
                                   filter: app.graphFilter, projects: store.box.projects)
            Group {
                if embedded {
                    // In Library on two pages the graph is page B; the filters are on page A.
                    VStack(spacing: 0) {
                        graphArea(model)
                        Rectangle().fill(.token(.rule)).frame(height: 1)
                        ScrollView {
                            SelectedCard(model: model, full: false, open: open, recenter: recenter)
                                .padding(16)
                        }
                        .frame(maxHeight: 220)
                    }
                } else if posture.isRegular {
                    TwoPage {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 18) {
                                GraphFilterPanel()
                                Rectangle().fill(.token(.rule)).frame(height: 1)
                                SelectedCard(model: model, full: true, open: open, recenter: recenter)
                            }
                            .padding(16)
                        }
                    } pageB: {
                        graphArea(model)
                    }
                } else {
                    VStack(spacing: 0) {
                        graphArea(model)
                        SelectedCard(model: model, full: false, open: open, recenter: recenter)
                            .padding(16)
                            .background {
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .fill(.token(.paper))
                                    .strokeBorder(.token(.hairlineB), lineWidth: 1)
                            }
                            .padding(.horizontal, 12)
                            .padding(.bottom, 8)
                    }
                }
            }
            .sheet(isPresented: $showingFilters) {
                NavigationStack {
                    ScrollView {
                        GraphFilterPanel(showsHeading: false)
                            .padding(20)
                    }
                    .navigationTitle(Text("Graph filters"))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("Done") { showingFilters = false } }
                    }
                }
                .presentationDetents([.medium, .large])
            }
            .onChange(of: model.positions) { old, _ in
                glideFrom = reduceMotion ? [:] : old
                withAnimation(.timingCurve(0.2, 0.75, 0.2, 1, duration: reduceMotion ? 0.25 : 0.4)) {
                    generation += 1
                    zoom = 1
                    pan = .zero
                }
            }
        }
    }

    // MARK: The canvas and its controls

    private func graphArea(_ model: GraphModel) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            controls
                .padding(.horizontal, 14)
                .padding(.top, 10)
            GeometryReader { proxy in
                let region = Self.layoutRegion(bounds: CGRect(origin: .zero, size: proxy.size),
                                               global: proxy.frame(in: .global), fold: foldFrame)
                GraphCanvas(model: model, glideFrom: glideFrom, phase: generation, generation: generation,
                            fades: reduceMotion, region: region,
                            zoom: min(3, max(0.5, zoom * pinch)),
                            pan: CGSize(width: pan.width + drag.width, height: pan.height + drag.height),
                            showTitles: posture.isRegular,
                            select: { picked = $0 }, open: open, recenter: recenter)
                    .overlay(alignment: .topTrailing) {
                        if model.shown != nil {
                            Text("\(model.shownCount) of \(model.graph.nodes.count) notes")
                                .typeStyle(.listID)
                                .foregroundStyle(.token(.ink))
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(.token(.paper).opacity(0.9), in: .capsule)
                                .padding(10)
                        }
                    }
                    .overlay {
                        if model.mode == .local && model.graph.count == 1 {
                            EmptyStateText("No connections yet. Link it to something, or continue the thought.")
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                                .position(x: region.midX, y: region.minY + region.height * 0.72)
                        }
                    }
            }
            .contentShape(.rect)
            .clipped()
            .gesture(
                MagnifyGesture()
                    .updating($pinch) { value, state, _ in state = value.magnification }
                    .onEnded { zoom = min(3, max(0.5, zoom * $0.magnification)) }
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 8)
                    .updating($drag) { value, state, _ in state = value.translation }
                    .onEnded { pan = CGSize(width: pan.width + $0.translation.width, height: pan.height + $0.translation.height) }
            )
        }
    }

    @Environment(\.foldFrame) private var foldFrame

    /// Library shows the graph on its page B, with the filters on page A (`RegularLibrary`).
    private var embedded: Bool { origin == .library && posture.isRegular }

    private var controls: some View {
        @Bindable var app = app
        let mode = Picker("Graph", selection: Binding(get: { app.graphMode }, set: { app.graphMode = $0; picked = nil })) {
            Text("Around this note").tag(GraphMode.local)
            Text("Whole box").tag(GraphMode.whole)
        }
        .pickerStyle(.segmented)
        .fixedSize()
        let depth = Picker("Depth", selection: $app.graphDepth) {
            Text("1 step").tag(1)
            Text("2 steps").tag(2)
        }
        .pickerStyle(.segmented)
        .fixedSize()
        // On one page the filters open in a sheet; on two they are on page A.
        let filters = Button {
            showingFilters = true
        } label: {
            Image(systemName: app.graphFilter.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .font(.system(size: 22))
                .frame(minWidth: 44, minHeight: 44)
        }
        .tint(.token(.accent))
        .accessibilityLabel(Text("Graph filters"))
        .accessibilityValue(app.graphFilter.isActive ? Text("On") : Text("Off"))
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                mode
                if app.graphMode == .local { depth }
                if !posture.isRegular { Spacer(minLength: 0); filters }
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    mode
                    if !posture.isRegular { Spacer(minLength: 0); filters }
                }
                if app.graphMode == .local { depth }
            }
        }
    }

    /// The part of the canvas nodes may be laid out in: the side of the fold with more room, inset
    /// so labels stay inside. The fold arrives in global coordinates and is converted to local ones.
    static func layoutRegion(bounds: CGRect, global: CGRect, fold: CGRect?) -> CGRect {
        var usable = bounds
        if let fold {
            let local = fold.offsetBy(dx: -global.minX, dy: -global.minY)
            if local.intersects(bounds) {
                let pieces: [CGRect] = local.height >= local.width
                    ? [CGRect(x: bounds.minX, y: bounds.minY, width: local.minX - bounds.minX, height: bounds.height),
                       CGRect(x: local.maxX, y: bounds.minY, width: bounds.maxX - local.maxX, height: bounds.height)]
                    : [CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: local.minY - bounds.minY),
                       CGRect(x: bounds.minX, y: local.maxY, width: bounds.width, height: bounds.maxY - local.maxY)]
                usable = pieces.max { $0.width * $0.height < $1.width * $1.height } ?? bounds
            }
        }
        return usable.insetBy(dx: min(40, usable.width * 0.12), dy: min(44, usable.height * 0.1))
    }

    // MARK: Actions

    private func centerId(_ notes: [Note]) -> String? {
        store.note(app.currentNote)?.id ?? notes.first?.id
    }

    private func open(_ id: String) {
        app.open(id, in: store)
    }

    /// Makes a note the centre, as the Box tab's current note.
    private func recenter(_ id: String) {
        app.leaveCurrentNote(in: store, unless: id)
        app.currentNote = id
        app.graphMode = .local
        picked = nil
    }

    private func centerOnRandomNote() {
        let center = centerId(store.liveNotes)
        guard let pick = store.liveNotes.filter({ $0.id != center }).randomElement() else { return }
        app.leaveCurrentNote(in: store, unless: pick.id)
        app.currentNote = pick.id
        picked = nil
    }

    private func back() {
        if origin == .library { app.librarySection = nil }
        app.graphOrigin = nil
    }
}

// MARK: - Model

/// Everything the canvas and the card need, derived once per render from the live notes.
struct GraphModel {
    let graph: Graph
    let byId: [String: Note]
    let mode: GraphMode
    let center: String?
    /// The selected node: the picked one when it is on the graph, otherwise the centre.
    let selected: String?
    /// True when the user picked the selection (so its title shows on the canvas).
    let explicitlyPicked: Bool
    let depth: Int
    let positions: [String: CGPoint]
    /// Live links out of each note, and notes linking to it.
    let linksOut: [String: Int]
    let linksIn: [String: Int]
    /// Notes with no live link in either direction, in ID order.
    let islands: [Note]
    /// What the filters keep at full strength; nil when no filter is on.
    let shown: GraphFilterResult?

    init(notes: [Note], byId: [String: Note], mode: GraphMode, center: String?, depth: Int, picked: String?,
         filter: GraphFilter = GraphFilter(), projects: [Project] = []) {
        let graph = buildGraph(notes, mode: mode, center: center, depth: depth)
        shown = filter.isActive ? applyGraphFilter(filter, graph: graph, notes: notes, projects: projects) : nil
        self.graph = graph
        self.byId = byId
        self.mode = mode
        self.center = center
        self.depth = depth
        let onGraph = Set(graph.nodes.map(\.id))
        explicitlyPicked = picked.map(onGraph.contains) ?? false
        selected = explicitlyPicked ? picked : (center.flatMap { onGraph.contains($0) ? $0 : nil } ?? graph.nodes.first?.id)
        positions = Dictionary(uniqueKeysWithValues: graph.nodes.map { ($0.id, CGPoint(x: $0.x, y: $0.y)) })
        var out: [String: Int] = [:], into: [String: Int] = [:]
        for n in notes {
            out[n.id] = n.links.filter { byId[$0.to] != nil }.count
            for target in Set(n.links.map(\.to)) { into[target, default: 0] += 1 }
        }
        linksOut = out
        linksIn = into
        islands = notes.filter { (out[$0.id] ?? 0) == 0 && (into[$0.id] ?? 0) == 0 }
    }

    func isCenter(_ id: String) -> Bool { mode == .local && id == center }

    func isDimmed(_ id: String) -> Bool { shown.map { !$0.nodes.contains(id) } ?? false }
    func isDimmed(edge i: Int) -> Bool { shown.map { !$0.edges.contains(i) } ?? false }
    var shownCount: Int { shown?.nodes.count ?? graph.nodes.count }
}

// MARK: - Canvas

/// The drawing and the node buttons. Animatable so nodes glide from their old positions when the
/// centre changes: `phase` runs from `generation - 1` to `generation`.
struct GraphCanvas: View, Animatable {
    let model: GraphModel
    let glideFrom: [String: CGPoint]
    nonisolated var phase: Double
    let generation: Double
    /// Reduce Motion: fade in place instead of moving.
    let fades: Bool
    let region: CGRect
    let zoom: CGFloat
    let pan: CGSize
    let showTitles: Bool
    let select: (String) -> Void
    let open: (String) -> Void
    let recenter: (String) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    nonisolated var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    private var progress: Double { min(1, max(0, phase - (generation - 1))) }

    /// A node's on-screen point: its 0–100 position mapped into the region, glided, zoomed and panned.
    private func point(_ id: String) -> CGPoint {
        guard let to = model.positions[id] else { return .zero }
        let from = glideFrom[id] ?? to
        let t = progress
        let x = from.x + (to.x - from.x) * t, y = from.y + (to.y - from.y) * t
        let raw = CGPoint(x: region.minX + region.width * x / 100, y: region.minY + region.height * y / 100)
        return CGPoint(x: region.midX + (raw.x - region.midX) * zoom + pan.width,
                       y: region.midY + (raw.y - region.midY) * zoom + pan.height)
    }

    private func diameter(_ node: GraphNode) -> CGFloat {
        model.isCenter(node.id) ? 21 : (model.mode == .whole && node.ring == 0) ? 16 : 12
    }

    var body: some View {
        let nodes = model.graph.nodes
        ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                drawEdges(&context)
                for node in nodes { drawNode(node, in: &context) }
                let titled = nodes.filter { showsTitle($0) && !model.isDimmed($0.id) }
                for node in titled { drawTitle(node, in: &context) }
                drawTypeMarks(nodes: nodes, titled: titled, in: &context)
            }
            .accessibilityHidden(true)
            ForEach(Array(nodes.enumerated()), id: \.element.id) { index, node in
                nodeButton(node)
                    .position(point(node.id))
                    .accessibilitySortPriority(Double(nodes.count - index))
            }
        }
        .opacity(fades ? 0.2 + 0.8 * progress : 1)
        .accessibilityElement(children: .contain)
    }

    // MARK: Drawing

    private func drawEdges(_ context: inout GraphicsContext) {
        for (i, edge) in model.graph.edges.enumerated() {
            var path = Path()
            path.move(to: point(edge.a))
            path.addLine(to: point(edge.b))
            // Filtered out (item 11): a faint plain line, so the shape stays.
            if model.isDimmed(edge: i) {
                context.stroke(path, with: .color(.token(.ink).opacity(0.12)), lineWidth: 1.2)
                continue
            }
            let hot = edge.a == model.selected || edge.b == model.selected
            let width: CGFloat = hot ? 2.4 : 1.5
            // Lamplight: sequence lines `graph-seq`, links `edge` (both 3:1 or more on the page), and links
            // without a reason dashed. Lines to the selected note get heavier, in ink; a typed link always
            // keeps its own colour, so the accent here means Contradicts or the selected note.
            switch (edge.kind, edge.weak) {
            case (.sequence, _):
                context.stroke(path, with: .color(hot ? .token(.ink) : .token(.graphSeq)),
                               style: StrokeStyle(lineWidth: width + 0.1, lineCap: .round))
            case (.link, _) where edge.type != nil:
                // Typed links (item 4): the type's colour and stroke, whether or not the reason is written.
                let t = edge.type!
                context.stroke(path, with: .color(.token(t.color)),
                               style: StrokeStyle(lineWidth: width + 0.4, lineCap: .round, dash: t.dash))
            case (.link, false):
                context.stroke(path, with: .color(hot ? .token(.ink) : .token(.edge)),
                               style: StrokeStyle(lineWidth: width, lineCap: .round))
            case (.link, true):
                context.stroke(path, with: .color(hot ? .token(.ink) : .token(.edge)),
                               style: StrokeStyle(lineWidth: width, lineCap: .butt, dash: [4, 5]))
            }
        }
    }

    private static let markRadius: CGFloat = 11

    /// The type's symbol on each typed line to the selected note. It sits mid-line, or slides along the line to
    /// the nearest place clear of the dots, IDs, titles and other symbols. Drawn last, so nothing covers it.
    private func drawTypeMarks(nodes: [GraphNode], titled: [GraphNode], in context: inout GraphicsContext) {
        let r = Self.markRadius
        var taken = titled.compactMap { titleLayout($0, in: context)?.rect }
        for node in nodes {
            let p = point(node.id), d = diameter(node)
            taken.append(CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d))
            taken.append(idLayout(node, in: context).rect)
        }
        let radii = Dictionary(nodes.map { ($0.id, diameter($0) / 2) }, uniquingKeysWith: max)
        for (i, edge) in model.graph.edges.enumerated() where !model.isDimmed(edge: i) {
            guard edge.kind == .link, let type = edge.type, edge.a == model.selected || edge.b == model.selected else { continue }
            let a = point(edge.a), b = point(edge.b)
            // Only between the two dots, never on one: a line too short for that has its colour alone.
            let length = max(hypot(a.x - b.x, a.y - b.y), 1)
            let first = ((radii[edge.a] ?? 0) + r + 1) / length, last = 1 - ((radii[edge.b] ?? 0) + r + 1) / length
            guard first <= last else { continue }
            var best = (t: (first + last) / 2, overlap: CGFloat.infinity)
            for step in 0...14 {
                for t in step == 0 ? [0.5] : [0.5 + Double(step) * 0.025, 0.5 - Double(step) * 0.025] where t >= first && t <= last {
                    let mark = markRect(at: t, from: a, to: b)
                    let overlap = taken.reduce(CGFloat.zero) { sum, other in
                        let shared = mark.intersection(other)
                        return shared.isNull ? sum : sum + shared.width * shared.height
                    }
                    if overlap < best.overlap { best = (t, overlap) }
                }
                if best.overlap == 0 { break }
            }
            let mark = markRect(at: best.t, from: a, to: b)
            taken.append(mark)
            drawTypeMark(type, at: CGPoint(x: mark.midX, y: mark.midY), in: &context)
        }
    }

    private func markRect(at t: Double, from a: CGPoint, to b: CGPoint) -> CGRect {
        let r = Self.markRadius
        return CGRect(x: a.x + (b.x - a.x) * t - r, y: a.y + (b.y - a.y) * t - r, width: r * 2, height: r * 2)
    }

    private func drawTypeMark(_ type: LinkType, at p: CGPoint, in context: inout GraphicsContext) {
        let r = Self.markRadius
        let circle = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        context.fill(circle, with: .color(.token(.paper)))
        context.stroke(circle, with: .color(.token(type.color)), lineWidth: 1.5)
        let symbol = context.resolve(Text(Image(systemName: type.symbol))
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color.token(type.color)))
        context.draw(symbol, at: p)
    }

    private func drawNode(_ node: GraphNode, in context: inout GraphicsContext) {
        var context = context
        if model.isDimmed(node.id) { context.opacity = 0.25 }
        let p = point(node.id), d = diameter(node)
        let circle = Path(ellipseIn: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d))
        let isCenter = model.isCenter(node.id), isSelected = node.id == model.selected
        let fill: Color = isCenter ? .token(.ink) : isSelected ? .token(.accent)
            : node.island ? .token(.paper).opacity(0.6) : .token(.card)
        let stroke: Color = isSelected ? .token(.accent) : node.island ? .token(.faint) : .token(.ink)
        context.fill(circle, with: .color(fill))
        context.stroke(circle, with: .color(stroke),
                       style: StrokeStyle(lineWidth: 1.5, dash: node.island && !isCenter ? [3, 2.5] : []))

        let (id, rect) = idLayout(node, in: context)
        context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(.token(.paper).opacity(0.9)))
        context.draw(id, in: rect.insetBy(dx: 4, dy: 1))
    }

    /// The ID under a node's dot, and its box.
    private func idLayout(_ node: GraphNode, in context: GraphicsContext) -> (text: GraphicsContext.ResolvedText, rect: CGRect) {
        let p = point(node.id), d = diameter(node)
        let id = context.resolve(Text(verbatim: node.id)
            .font(font(.listID))
            .foregroundStyle(node.id == model.selected ? Color.token(.accent) : Color.token(.ink)))
        let size = id.measure(in: CGSize(width: 200, height: 40))
        return (id, CGRect(x: p.x - size.width / 2 - 4, y: p.y + d / 2 + 3, width: size.width + 8, height: size.height + 2))
    }

    /// Titles only where there is room: the centre and its first ring at 1 step in regular width,
    /// and the node the user picked.
    private func showsTitle(_ node: GraphNode) -> Bool {
        let roomy = showTitles && model.mode == .local && model.depth == 1
        let picked = model.explicitlyPicked && node.id == model.selected
        return (roomy && (model.isCenter(node.id) || node.ring == 1)) || picked
    }

    private func drawTitle(_ node: GraphNode, in context: inout GraphicsContext) {
        guard let (text, rect) = titleLayout(node, in: context) else { return }
        context.fill(Path(roundedRect: rect, cornerRadius: 6),
                     with: .color(.token(.paper).opacity(node.id == model.selected ? 0.96 : 0.85)))
        context.draw(text, in: rect.insetBy(dx: 6, dy: 3))
    }

    /// A node's title, and its box.
    private func titleLayout(_ node: GraphNode, in context: GraphicsContext) -> (text: GraphicsContext.ResolvedText, rect: CGRect)? {
        guard let note = model.byId[node.id] else { return nil }
        let isSelected = node.id == model.selected, full = isSelected || model.isCenter(node.id)
        let length = full ? (showTitles ? 48 : 30) : 26
        let title = jsTrim(note.title).isEmpty ? Text("Untitled") : Text(verbatim: trunc(note.title, length))
        let text = context.resolve(title.font(font(Self.labelStyle)).foregroundStyle(Color.token(.ink)))
        let maxWidth: CGFloat = full ? 180 : 130
        let size = text.measure(in: CGSize(width: maxWidth, height: 200))
        let p = point(node.id), d = diameter(node)
        let unit = model.positions[node.id] ?? .zero
        let above = unit.y < 50 && !model.isCenter(node.id)
        let width = size.width + 12, height = size.height + 6
        let x: CGFloat = unit.x > 82 ? p.x + 14 - width : unit.x < 18 ? p.x - 14 : p.x - width / 2
        let y: CGFloat = above ? p.y - d / 2 - 8 - height : p.y + d / 2 + 24
        return (text, CGRect(x: x, y: y, width: width, height: height))
    }

    private static let labelStyle = TypeStyle(family: .serif, weight: 400, size: 14, lineHeight: 18, textStyle: .footnote)

    private func font(_ style: TypeStyle) -> Font {
        Font(style.uiFont(for: UIContentSizeCategory(dynamicTypeSize)) as CTFont)
    }

    // MARK: Buttons

    private func nodeButton(_ node: GraphNode) -> some View {
        let isSelected = node.id == model.selected
        return Button {
            select(node.id)
        } label: {
            Color.clear
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel(node))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(named: "Open") { open(node.id) }
        .modifier(CenterHereAction(enabled: model.mode == .local && !model.isCenter(node.id)) { recenter(node.id) })
    }

    /// "2a1, title, 3 links out, 2 in, island" (section 9).
    private func accessibilityLabel(_ node: GraphNode) -> Text {
        let id = Text(verbatim: node.id).speechSpellsOutCharacters()
        let note = model.byId[node.id]
        let title = note.map { jsTrim($0.title).isEmpty ? String(localized: "Untitled") : $0.title } ?? ""
        let out = model.linksOut[node.id] ?? 0, into = model.linksIn[node.id] ?? 0
        let label = node.island
            ? Text("\(id), \(title), \(out) links out, \(into) in, island")
            : Text("\(id), \(title), \(out) links out, \(into) in")
        return model.isDimmed(node.id) ? label + Text(verbatim: ", ") + Text("dimmed by the filters") : label
    }
}

/// Adds the "Center here" accessibility action when the node is not already the centre.
private struct CenterHereAction: ViewModifier {
    let enabled: Bool
    let action: () -> Void

    func body(content: Content) -> some View {
        if enabled {
            content.accessibilityAction(named: "Center here", action)
        } else {
            content
        }
    }
}

// MARK: - The selected-note card

/// The selected note: ID, title, excerpt, link counts, "Open note" and "Center here". In regular
/// width it also holds the legend and the list of islands.
private struct SelectedCard: View {
    let model: GraphModel
    let full: Bool
    let open: (String) -> Void
    let recenter: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let id = model.selected, let note = model.byId[id] {
                SectionLabel("Selected")
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    IDText(id, style: .openNoteID, color: .accent)
                    Group {
                        if jsTrim(note.title).isEmpty { Text("Untitled") } else { Text(verbatim: note.title) }
                    }
                    .typeStyle(.stepTitle)
                    .foregroundStyle(.token(.ink))
                    .lineLimit(full ? 4 : 2)
                }
                let excerpt = trunc(plain(note.body).replacing(/\n+/, with: " "), 180)
                if !jsTrim(note.body).isEmpty {
                    Text(verbatim: excerpt)
                        .typeStyle(.supporting)
                        .foregroundStyle(.token(.ink4))
                        .lineLimit(full ? 4 : 2)
                }
                Text("\(model.linksOut[id] ?? 0) links out · \(model.linksIn[id] ?? 0) in")
                    .typeStyle(.listID)
                    .foregroundStyle(.token(.muted))
                HStack(spacing: 8) {
                    Button("Open note") { open(id) }
                        .buttonStyle(.slipboxPrimary)
                    if model.mode == .local && id != model.center {
                        Button("Center here") { recenter(id) }
                            .buttonStyle(.slipboxGhost)
                    }
                }
                .padding(.top, 4)
            }
            if full {
                // The link types' strokes are on the filter chips; this explains the rest.
                legend.padding(.top, 14)
                if !model.islands.isEmpty { islands.padding(.top, 12) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionLabel("Legend")
            LegendRow(kind: .sequence) { Text("Sequence (Folgezettel)") }
            LegendRow(kind: .reason) { Text("Link with a reason") }
            LegendRow(kind: .noReason) { Text("Link without a reason") }
        }
    }

    private var islands: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Islands · \(model.islands.count)")
                .typeStyle(.sectionLabel)
                .foregroundStyle(.token(.muted))
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 4)
            ForEach(model.islands.prefix(8)) { note in
                Button {
                    recenter(note.id)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        IDText(note.id)
                            .frame(minWidth: 28, alignment: .leading)
                        Group {
                            if jsTrim(note.title).isEmpty { Text("Untitled") } else { Text(verbatim: trunc(note.title, 44)) }
                        }
                        .typeStyle(.control)
                        .foregroundStyle(.token(.ink))
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// One line of the legend: a short sample of the edge style and its name.
struct LegendRow<Label: View>: View {
    enum Kind { case sequence, reason, noReason, typed(LinkType) }
    let kind: Kind
    @ViewBuilder var label: Label

    var body: some View {
        HStack(spacing: 10) {
            Canvas { context, size in
                var path = Path()
                path.move(to: CGPoint(x: 1, y: size.height / 2))
                path.addLine(to: CGPoint(x: size.width - 1, y: size.height / 2))
                switch kind {
                case .sequence:
                    context.stroke(path, with: .color(.token(.graphSeq)), lineWidth: 1.6)
                case .reason:
                    context.stroke(path, with: .color(.token(.edge)), lineWidth: 1.5)
                case .typed(let t):
                    context.stroke(path, with: .color(.token(t.color)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: t.dash))
                case .noReason:
                    context.stroke(path, with: .color(.token(.edge)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 5]))
                }
            }
            .frame(width: 24, height: 6)
            .accessibilityHidden(true)
            label
                .typeStyle(.supporting)
                .foregroundStyle(.token(.ink4))
        }
        .frame(minHeight: 24)
    }
}

#Preview("Compact") {
    let store = BoxStore(persistence: MemoryBoxPersistence(initial: Box.sample(now: systemClock())))
    let app = AppState()
    app.currentNote = "2a1"
    return NavigationStack { GraphScreen(origin: .box) }
        .environment(store)
        .environment(app)
}

#Preview("Open") {
    let store = BoxStore(persistence: MemoryBoxPersistence(initial: Box.sample(now: systemClock())))
    let app = AppState()
    app.currentNote = "2a1"
    return NavigationStack { GraphScreen(origin: .library) }
        .environment(store)
        .environment(app)
        .environment(\.posture, .open)
}
