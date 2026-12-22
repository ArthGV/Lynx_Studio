import Foundation

/// The messages exchanged with the Python engine. `contract/cases` holds real examples.

struct PreviewRequest: Encodable, Equatable, Sendable {
    let file: String
    let name: String
    let source: String
}

struct PreviewReply: Decodable, Equatable, Sendable {
    let view: DataView?
    let changed: Bool
    let printed: String
    let output: String?
    let error: ScriptError?
}

struct ScriptError: Decodable, Equatable, Sendable {
    let kind: String
    let line: Int?
    let message: String

    /// Worded like Lynx in a terminal: `SyntaxError on line 2: unexpected NEWLINE`.
    var text: String {
        let place = line.map { " on line \($0)" } ?? ""
        return message.isEmpty ? kind + place : "\(kind)\(place): \(message)"
    }
}

enum Change: String, Decodable, Sendable {
    case same, added, removed, changed
}

struct Cell: Decodable, Equatable, Sendable {
    let type: String
    let text: String
    var old: String?
}

/// What to draw, one case per kind of Lynx value.
enum DataView: Decodable, Equatable, Sendable {
    case table(TableData)
    case graph(GraphData)
    case map(MapData)
    case array(ArrayData)
    case simple(SimpleData)

    private enum Key: CodingKey { case type }
    private enum Kind: String { case table = "Table", graph = "Graph", map = "Map", array = "Array" }

    init(from decoder: Decoder) throws {
        let type = try decoder.container(keyedBy: Key.self).decode(String.self, forKey: .type)
        self = switch Kind(rawValue: type) {
        case .table: .table(try TableData(from: decoder))
        case .graph: .graph(try GraphData(from: decoder))
        case .map: .map(try MapData(from: decoder))
        case .array: .array(try ArrayData(from: decoder))
        case nil: .simple(try SimpleData(from: decoder))
        }
    }

    var typeName: String {
        switch self {
        case .table: Kind.table.rawValue
        case .graph: Kind.graph.rawValue
        case .map: Kind.map.rawValue
        case .array: Kind.array.rawValue
        case .simple(let data): data.value.type
        }
    }
}

struct TableData: Decodable, Equatable, Sendable {
    struct Column: Decodable, Equatable, Sendable {
        let name: String
        let type: String
        let change: Change
        let summary: Summary
    }
    struct Row: Decodable, Equatable, Sendable {
        let change: Change
        let cells: [Cell]
    }
    let total: Int
    let hidden: Int
    let columns: [Column]
    let rows: [Row]
}

struct Summary: Decodable, Equatable, Sendable {
    struct Fact: Decodable, Equatable, Sendable {
        let label: String
        let value: String
    }
    struct Bar: Decodable, Equatable, Sendable {
        let label: String
        let count: Int
    }
    let facts: [Fact]
    let bars: [Bar]
}

struct ArrayData: Decodable, Equatable, Sendable {
    let total: Int
    let hidden: Int
    let items: [TableData.Row]
}

struct GraphData: Decodable, Equatable, Sendable {
    struct Node: Decodable, Equatable, Sendable {
        let id: String
        let value: Cell
        let old: String?
        let change: Change
    }
    struct Edge: Decodable, Equatable, Sendable {
        let from: String
        let to: String
        let value: Cell
        let old: String?
        let change: Change
    }
    let nodes: [Node]
    let edges: [Edge]
}

struct MapData: Decodable, Equatable, Sendable {
    struct Entry: Decodable, Equatable, Sendable {
        let key: String
        let value: Cell
        let old: String?
        let change: Change
        /// Set when the value is itself a branch.
        let entries: [Entry]?
    }
    let entries: [Entry]
}

struct SimpleData: Decodable, Equatable, Sendable {
    let value: Cell
}
