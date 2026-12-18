import Testing
@testable import SlipboxCore

@Suite("Graph filters")
struct GraphFilterTests {
    let box = Box.sample(now: 1_800_000_000_000)
    var notes: [Note] { box.liveNotes }
    var graph: Graph { buildGraph(notes, mode: .whole, center: nil, depth: 1) }

    @Test func theDefaultShowsEverything() {
        let r = applyGraphFilter(GraphFilter(), graph: graph, notes: notes, projects: box.projects)
        #expect(r.nodes == Set(graph.nodes.map(\.id)))
        #expect(r.edges.count == graph.edges.count)
        #expect(!GraphFilter().isActive)
    }

    @Test func aroundANoteCountsSteps() {
        var f = GraphFilter()
        f.around = .note("2a1", steps: 1)
        let one = applyGraphFilter(f, graph: graph, notes: notes, projects: []).nodes
        f.around = .note("2a1", steps: 2)
        let two = applyGraphFilter(f, graph: graph, notes: notes, projects: []).nodes
        #expect(one.contains("2a1") && one.contains("2a"))
        #expect(one.isSubset(of: two) && two.count > one.count)
        #expect(f.isActive)
    }

    @Test func linkTypesAndSourcesDim() {
        var f = GraphFilter()
        f.edges = [.sequence]
        let r = applyGraphFilter(f, graph: graph, notes: notes, projects: [])
        #expect(r.edges.allSatisfy { graph.edges[$0].kind == .sequence })
        f = GraphFilter()
        f.withSource = false
        let kept = applyGraphFilter(f, graph: graph, notes: notes, projects: []).nodes
        #expect(kept.allSatisfy { id in notes.first { $0.id == id }!.source.isEmpty })
    }

    @Test func islandsAndProjects() {
        var f = GraphFilter()
        f.around = .islands
        #expect(applyGraphFilter(f, graph: graph, notes: notes, projects: []).nodes == Set(graph.nodes.filter(\.island).map(\.id)))
        let p = Project(id: "p", kind: "Essay", title: "", items: [.note(id: "1a"), .bridge(text: ""), .note(id: "2a")])
        f.around = .project("p")
        #expect(applyGraphFilter(f, graph: graph, notes: notes, projects: [p]).nodes == ["1a", "2a"])
    }
}
