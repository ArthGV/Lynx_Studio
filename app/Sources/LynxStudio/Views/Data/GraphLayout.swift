import Foundation

/// Places nodes in rows: those nothing points to on top, then the ones they lead to.
struct GraphLayout: Equatable {
    static let nodeSize = CGSize(width: 144, height: 56)
    static let spacing = CGSize(width: 200, height: 130)
    static let margin: CGFloat = 40

    let positions: [String: CGPoint]
    let size: CGSize

    init(_ graph: GraphData) {
        let rows = Self.rows(graph)
        let widest = CGFloat(rows.map(\.count).max() ?? 0)
        let width = max(widest - 1, 0) * Self.spacing.width + Self.nodeSize.width + 2 * Self.margin
        let height = CGFloat(max(rows.count - 1, 0)) * Self.spacing.height + Self.nodeSize.height + 2 * Self.margin
        var positions: [String: CGPoint] = [:]
        for (y, row) in rows.enumerated() {
            let start = width / 2 - CGFloat(row.count - 1) / 2 * Self.spacing.width
            for (x, id) in row.enumerated() {
                positions[id] = CGPoint(
                    x: start + CGFloat(x) * Self.spacing.width,
                    y: Self.margin + Self.nodeSize.height / 2 + CGFloat(y) * Self.spacing.height
                )
            }
        }
        self.positions = positions
        size = CGSize(width: width, height: height)
    }

    private static func rows(_ graph: GraphData) -> [[String]] {
        let targets = Dictionary(grouping: graph.edges, by: \.from).mapValues { $0.map(\.to) }
        let reached = Set(graph.edges.map(\.to))
        let ids = graph.nodes.map(\.id)
        var depth: [String: Int] = [:]
        var rows: [[String]] = []
        // Starting points first; what is left after them only sits on cycles.
        for root in ids.filter({ !reached.contains($0) }) + ids where depth[root] == nil {
            depth[root] = 0
            var queue = [root]
            var next = 0
            while next < queue.count {
                let id = queue[next]
                next += 1
                let level = depth[id]!
                if rows.count == level { rows.append([]) }
                rows[level].append(id)
                for target in targets[id] ?? [] where depth[target] == nil {
                    depth[target] = level + 1
                    queue.append(target)
                }
            }
        }
        return rows
    }
}

/// A curved arrow between two nodes, stopping at the edge of the second.
struct GraphArrow {
    static let bend: CGFloat = 24
    static let gap: CGFloat = 6
    static let head: CGFloat = 9

    let start: CGPoint
    let control: CGPoint
    let tip: CGPoint
    let direction: CGVector
    let label: CGPoint

    init(from start: CGPoint, to end: CGPoint) {
        let length = max(hypot(end.x - start.x, end.y - start.y), 1)
        // Bending to one side of its own direction keeps a → b and b → a apart.
        control = CGPoint(
            x: (start.x + end.x) / 2 + (end.y - start.y) / length * Self.bend,
            y: (start.y + end.y) / 2 - (end.x - start.x) / length * Self.bend
        )
        let far = max(hypot(end.x - control.x, end.y - control.y), 1)
        direction = CGVector(dx: (end.x - control.x) / far, dy: (end.y - control.y) / far)
        let stop = min(
            (GraphLayout.nodeSize.width / 2 + Self.gap) / max(abs(direction.dx), 0.001),
            (GraphLayout.nodeSize.height / 2 + Self.gap) / max(abs(direction.dy), 0.001)
        )
        self.start = start
        tip = CGPoint(x: end.x - direction.dx * stop, y: end.y - direction.dy * stop)
        label = CGPoint(x: (start.x + 2 * control.x + end.x) / 4, y: (start.y + 2 * control.y + end.y) / 4)
    }
}
