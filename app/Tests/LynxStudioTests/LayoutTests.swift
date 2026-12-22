import Foundation
import Testing

@testable import LynxStudio

@Suite struct GraphLayoutTests {
    func graph(_ nodes: [String], _ edges: [(String, String)]) -> GraphData {
        let nothing = Cell(type: "Void", text: "")
        return GraphData(
            nodes: nodes.map { .init(id: $0, value: nothing, old: nil, change: .same) },
            edges: edges.map { .init(from: $0.0, to: $0.1, value: nothing, old: nil, change: .same) }
        )
    }

    @Test func nodesFollowTheArrowsDown() {
        let places = GraphLayout(graph(["b", "a", "c"], [("a", "b"), ("b", "c")])).positions
        #expect(places["a"]!.y < places["b"]!.y && places["b"]!.y < places["c"]!.y)
    }

    @Test func cyclesAndLonelyNodesAllHaveAPlaceOfTheirOwn() {
        let places = GraphLayout(graph(["a", "b", "c", "d"], [("a", "b"), ("b", "a"), ("c", "c")])).positions
        #expect(places.count == 4)
        #expect(Set(places.values.map { "\($0.x),\($0.y)" }).count == 4)
    }

    @Test func anEmptyGraphIsFine() {
        #expect(GraphLayout(graph([], [])).positions.isEmpty)
    }
}

@Suite struct MapLayoutTests {
    @Test func nestedEntriesHangFromTheirBranch() throws {
        guard case .map(let map) = try contractReply("map_edit").view else { Issue.record("not a map"); return }
        let layout = MapLayout(map.entries)
        let branch = try #require(layout.items.first { $0.entry.entries != nil })
        let children = layout.items.filter { $0.parent != nil }
        #expect(children.count == branch.entry.entries?.count)
        #expect(children.allSatisfy { $0.position.x > branch.position.x && $0.parent?.y == branch.position.y })
        #expect(Set(layout.items.map(\.id)).count == layout.items.count)
    }
}
