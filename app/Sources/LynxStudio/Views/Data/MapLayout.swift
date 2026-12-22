import Foundation

/// Lays a map out as a tree growing to the right, one line per value.
struct MapLayout: Equatable {
    struct Item: Equatable, Identifiable {
        let id: Int
        let entry: MapData.Entry
        let position: CGPoint  // the middle of its left edge
        let parent: CGPoint?  // the middle of the branch's right edge
    }

    static let branchWidth: CGFloat = 130
    static let columnGap: CGFloat = 70
    static let rowHeight: CGFloat = 46
    static let itemHeight: CGFloat = 32

    private(set) var items: [Item] = []
    private(set) var rows = 0
    private(set) var columns = 1

    init(_ entries: [MapData.Entry]) { place(entries, depth: 0) }

    var height: CGFloat { CGFloat(rows) * Self.rowHeight }

    /// Places entries top to bottom; a branch sits level with the middle of what it holds.
    @discardableResult
    private mutating func place(_ entries: [MapData.Entry], depth: Int) -> [CGFloat] {
        columns = max(columns, depth + 1)
        let x = CGFloat(depth) * (Self.branchWidth + Self.columnGap)
        return entries.map { entry in
            var y = (CGFloat(rows) + 0.5) * Self.rowHeight
            if let inner = entry.entries, !inner.isEmpty {
                let first = items.count
                let heights = place(inner, depth: depth + 1)
                y = (heights.first! + heights.last!) / 2
                let joint = CGPoint(x: x + Self.branchWidth, y: y)
                for index in items[first...].indices where items[index].position.x == x + Self.branchWidth + Self.columnGap {
                    let child = items[index]
                    items[index] = Item(id: child.id, entry: child.entry, position: child.position, parent: joint)
                }
            } else {
                rows += 1
            }
            items.append(Item(id: items.count, entry: entry, position: CGPoint(x: x, y: y), parent: nil))
            return y
        }
    }
}
