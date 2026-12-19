// Connections, the graph and the review queues (handover section 5).
// Reference: reachable, connected, buildGraph, buildReview in logic/slipbox-core.js.

import Foundation

/// True when the note, or one of its ancestors, is in an index entry (the fifth check).
public func reachable(_ id: String, index: [IndexEntry]) -> Bool {
    let lin = Set(lineage(id))
    return index.contains { $0.ids.contains(where: lin.contains) }
}

/// Two notes are connected when either links to the other, one is an ancestor of the other, or they share a parent.
/// Used to find gaps in a project's outline.
public func connected(_ a: String, _ b: String, byId: [String: Note]) -> Bool {
    guard let A = byId[a], let B = byId[b] else { return false }
    if A.links.contains(where: { $0.to == b }) || B.links.contains(where: { $0.to == a }) { return true }
    if lineage(a).contains(b) || lineage(b).contains(a) { return true }
    return parentOf(a) == parentOf(b)
}

// MARK: Graph

public enum GraphMode: String, Codable, Sendable { case local, whole }

public struct GraphEdge: Equatable, Sendable {
    public enum Kind: String, Sendable { case sequence, link }
    public var a: String
    public var b: String
    public var kind: Kind
    /// A link edge is weak (drawn dotted) only when every link between the pair lacks a reason.
    public var weak: Bool
    /// The pair's link type: the first typed link between them, either way. Nil when none is typed.
    public var type: LinkType? = nil
}

public struct GraphNode: Equatable, Sendable {
    public var id: String
    /// Position in the prototype's reference layout, 0–100 on each axis. A reference, not a requirement.
    public var x: Double
    public var y: Double
    /// 0 for the centre (local) or a branch root (whole), 1 for the first ring, 2 for the second.
    public var ring: Int
    /// No live link in either direction.
    public var island: Bool
}

public struct Graph: Equatable, Sendable {
    /// Nodes in ID order.
    public var nodes: [GraphNode]
    public var edges: [GraphEdge]
    public var count: Int { nodes.count }
}

/// The graph of live notes. Local mode centres `center` with depth 1 or 2; whole mode groups notes by their first number.
public func buildGraph(_ notes: [Note], mode: GraphMode, center: String?, depth: Int) -> Graph {
    let byId = Dictionary(notes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    var edges: [GraphEdge] = []
    for n in notes { let p = parentOf(n.id); if !p.isEmpty, byId[p] != nil { edges.append(GraphEdge(a: p, b: n.id, kind: .sequence, weak: false)) } }
    var seen: [String: Int] = [:]
    for n in notes {
        for l in n.links {
            guard byId[l.to] != nil, l.to != n.id else { continue }
            let key = [n.id, l.to].sorted().joined(separator: "|")
            let noReason = jsTrim(l.reason).isEmpty
            if let i = seen[key] {
                if !noReason { edges[i].weak = false }
                if edges[i].type == nil { edges[i].type = l.type }
                continue
            }
            seen[key] = edges.count
            edges.append(GraphEdge(a: n.id, b: l.to, kind: .link, weak: noReason, type: l.type))
        }
    }
    var adj: [String: Set<String>] = [:]
    for e in edges { adj[e.a, default: []].insert(e.b); adj[e.b, default: []].insert(e.a) }

    var pos: [String: (x: Double, y: Double, ring: Int)] = [:]
    let clamp = { (v: Double) in max(6, min(94, v)) }
    if mode == .local, let center, byId[center] != nil {
        let r1 = sortedIds(adj[center] ?? [])
        pos[center] = (50, 50, 0)
        var ang: [String: Double] = [:]
        for (i, id) in r1.enumerated() {
            let a = -Double.pi / 2 + Double(i) * 2 * .pi / Double(max(r1.count, 1))
            ang[id] = a
            pos[id] = (50 + 30 * cos(a), 50 + 33 * sin(a), 1)
        }
        if depth > 1 {
            // Each second-ring note hangs off the first first-ring note (in ID order) that reaches it.
            var groups: [(String, String)] = []
            var grouped = Set<String>()
            for id in r1 {
                for j in sortedIds(adj[id] ?? []) where pos[j] == nil && j != center && !grouped.contains(j) {
                    grouped.insert(j); groups.append((j, id))
                }
            }
            var byParent: [String: [String]] = [:]
            for (j, p) in groups { byParent[p, default: []].append(j) }
            for (p, kids) in byParent {
                let sorted = sortedIds(kids)
                for (k, j) in sorted.enumerated() {
                    let a = ang[p]! + (Double(k) - Double(sorted.count - 1) / 2) * 0.32
                    pos[j] = (clamp(50 + 45 * cos(a)), clamp(50 + 44 * sin(a)), 2)
                }
            }
        }
    } else {
        var branches: [String: [String]] = [:]
        for n in notes { branches[segs(n.id).first ?? "", default: []].append(n.id) }
        let keys = branches.keys.sorted { (Int($0) ?? 0) < (Int($1) ?? 0) }
        for (bi, b) in keys.enumerated() {
            let a = -Double.pi / 2 + Double(bi) * 2 * .pi / Double(keys.count)
            let R: Double = keys.count == 1 ? 0 : keys.count == 2 ? 26 : 34
            let cx = 50 + R * cos(a), cy = 50 + R * sin(a)
            let members = sortedIds(branches[b]!), m = members.count - 1
            let r = min(keys.count > 2 ? 17 : 26, 9 + Double(m) * 1.6)
            for (k, id) in members.enumerated() {
                if k == 0 { pos[id] = (clamp(cx), clamp(cy), 0); continue }
                let t = a + .pi + (Double(k) - 0.5) * 2 * .pi / Double(m)
                pos[id] = (clamp(cx + r * cos(t)), clamp(cy + r * 1.15 * sin(t)), 1)
            }
        }
    }
    var backs: [String: Int] = [:]
    for n in notes { for l in n.links { backs[l.to, default: 0] += 1 } }
    let island = { (id: String) in !byId[id]!.links.contains { byId[$0.to] != nil } && (backs[id] ?? 0) == 0 }
    let nodes = sortedIds(pos.keys).map { id in GraphNode(id: id, x: pos[id]!.x, y: pos[id]!.y, ring: pos[id]!.ring, island: island(id)) }
    return Graph(nodes: nodes, edges: edges.filter { pos[$0.a] != nil && pos[$0.b] != nil })
}

// MARK: Review

public struct Review: Equatable, Sendable {
    public struct MissingReason: Equatable, Sendable { public var from: String; public var to: String; public var index: Int }
    /// Links to live notes with an empty reason.
    public var noReason: [MissingReason]
    /// Notes with no link to a live note and no link from one.
    public var islands: [Note]
    /// Notes failing the fifth check.
    public var unreachable: [Note]
    /// Notes where ownWords or oneIdea is false.
    public var unchecked: [Note]
    /// The three notes opened longest ago ("Worth another look").
    public var resurface: [Note]
    /// Contradicts links no note has resolved yet (see `openContradictions`).
    public var contradictions: [Contradiction] = []
    /// The sum of the queues at full length (the header and the tab badge).
    public var total: Int { noReason.count + islands.count + unreachable.count + unchecked.count + contradictions.count }

    public struct Contradiction: Equatable, Hashable, Sendable { public var from: String; public var to: String; public var reason: String }
}

/// Contradicts links between live notes that are still open, one per pair, in ID order. A contradiction is
/// resolved once some other note links to both sides: that note is where the tension is worked out.
public func openContradictions(_ notes: [Note]) -> [Review.Contradiction] {
    let byId = Dictionary(notes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    var seen: Set<String> = []
    var out: [Review.Contradiction] = []
    for n in notes {
        for l in n.links where l.type == .contradicts && byId[l.to] != nil && l.to != n.id {
            let key = [n.id, l.to].sorted().joined(separator: "|")
            guard seen.insert(key).inserted else { continue }
            let resolved = notes.contains { m in
                m.id != n.id && m.id != l.to && m.links.contains { $0.to == n.id } && m.links.contains { $0.to == l.to }
            }
            if !resolved { out.append(.init(from: n.id, to: l.to, reason: l.reason)) }
        }
    }
    return out
}

/// The review queues over live notes (in ID order).
public func buildReview(_ notes: [Note], index: [IndexEntry]) -> Review {
    let byId = Dictionary(notes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    var backs: [String: Int] = [:]
    for n in notes { for l in n.links where byId[l.to] != nil { backs[l.to, default: 0] += 1 } }
    var noReason: [Review.MissingReason] = []
    for n in notes { for (i, l) in n.links.enumerated() where byId[l.to] != nil && jsTrim(l.reason).isEmpty { noReason.append(.init(from: n.id, to: l.to, index: i)) } }
    let islands = notes.filter { n in !n.links.contains { byId[$0.to] != nil } && (backs[n.id] ?? 0) == 0 }
    let unreachableNotes = notes.filter { !reachable($0.id, index: index) }
    let unchecked = notes.filter { !$0.ownWords || !$0.oneIdea }
    // Stable sort by last visit, oldest first, like Array.prototype.sort.
    let resurface = notes.enumerated().sorted { ($0.element.visited, $0.offset) < ($1.element.visited, $1.offset) }.prefix(3).map(\.element)
    return Review(noReason: noReason, islands: islands, unreachable: unreachableNotes, unchecked: unchecked, resurface: Array(resurface),
                  contradictions: openContradictions(notes))
}

// MARK: Graph filters (build list item 11)

/// What the graph shows at full strength; everything else is dimmed, never removed, so the shape of
/// the box stays readable. The default shows everything.
public struct GraphFilter: Equatable, Sendable {
    /// Edge kinds: the sequence (Folgezettel), links without a type, and each link type.
    public enum EdgeKind: Hashable, Sendable, CaseIterable {
        case sequence, untyped, typed(LinkType)
        public static var allCases: [EdgeKind] { [.typed(.supports), .typed(.contradicts), .typed(.extends), .typed(.example), .untyped, .sequence] }
    }
    /// Which notes count: around one note, the islands, or one project's notes.
    public enum Around: Equatable, Sendable {
        case everything
        case note(String, steps: Int)
        case islands
        case project(String)
    }

    /// Notes that cite a source, and notes that don't.
    public var withSource = true
    public var withoutSource = true
    public var edges: Set<EdgeKind> = Set(EdgeKind.allCases)
    public var around: Around = .everything

    public init() {}

    public var isActive: Bool { self != GraphFilter() }
}

/// The notes and edges a filter keeps at full strength, out of a graph built from `notes`.
public struct GraphFilterResult: Equatable, Sendable {
    public var nodes: Set<String>
    /// Indexes into `graph.edges`.
    public var edges: Set<Int>
}

public func applyGraphFilter(_ f: GraphFilter, graph: Graph, notes: [Note], projects: [Project]) -> GraphFilterResult {
    let byId = Dictionary(notes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    let onGraph = graph.nodes.map(\.id)

    // Around: computed over every edge, whatever the edge filter, so "2 steps" means 2 steps in the box.
    let around: Set<String>
    switch f.around {
    case .everything:
        around = Set(onGraph)
    case .islands:
        around = Set(graph.nodes.filter(\.island).map(\.id))
    case .project(let pid):
        let ids = projects.first { $0.id == pid }?.items.compactMap { item -> String? in
            if case .note(let id) = item { return id }
            return nil
        } ?? []
        around = Set(ids)
    case .note(let center, let steps):
        let full = buildGraph(notes, mode: .whole, center: nil, depth: 1)
        var adj: [String: Set<String>] = [:]
        for e in full.edges { adj[e.a, default: []].insert(e.b); adj[e.b, default: []].insert(e.a) }
        var reached: Set<String> = byId[center] == nil ? [] : [center]
        var frontier = reached
        for _ in 0..<max(0, steps) {
            frontier = Set(frontier.flatMap { adj[$0] ?? [] }).subtracting(reached)
            reached.formUnion(frontier)
        }
        around = reached
    }

    let nodes = Set(onGraph.filter { id in
        guard around.contains(id), let n = byId[id] else { return false }
        return jsTrim(n.source).isEmpty ? f.withoutSource : f.withSource
    })
    var edges = Set<Int>()
    for (i, e) in graph.edges.enumerated() where nodes.contains(e.a) && nodes.contains(e.b) {
        let kind: GraphFilter.EdgeKind = e.kind == .sequence ? .sequence : e.type.map { .typed($0) } ?? .untyped
        if f.edges.contains(kind) { edges.insert(i) }
    }
    return GraphFilterResult(nodes: nodes, edges: edges)
}
