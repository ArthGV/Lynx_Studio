import SwiftUI

/// A data file: just the data in View, and a terminal under it in Script.
struct DataScreen: View {
    let workspace: Workspace
    let document: DataDocument
    /// The column or node whose details are shown.
    @State private var selection: String?

    private var isScripting: Bool { workspace.mode == .script }
    private var shown: DataView? { isScripting ? document.result ?? document.saved : document.saved }

    var body: some View {
        VStack(spacing: 0) {
            HeaderBar(
                workspace: workspace, name: document.url.lastPathComponent,
                type: shown?.typeName ?? "", size: shown?.size ?? "", hasModes: true
            )
            if isScripting {
                VSplitView {
                    data.frame(minHeight: 160, maxHeight: .infinity).layoutPriority(1)
                    Terminal(workspace: workspace, document: document).frame(minHeight: 170, idealHeight: 200)
                }
            } else {
                data
            }
        }
    }

    @ViewBuilder private var data: some View {
        if let shown {
            HStack(alignment: .top, spacing: 20) {
                view(of: shown)
                if let details = shown.details(of: selection) { DetailsPanel(details: details) }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 20)
            .opacity(isScripting && document.showsOldResult ? 0.5 : 1)
        } else {
            Text(document.message?.text ?? "").foregroundStyle(Theme.error).textSelection(.enabled)
                .padding(Theme.gutter).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder private func view(of data: DataView) -> some View {
        switch data {
        case .table(let table): TableView(table: table, selection: $selection).framed()
        case .graph(let graph): GraphView(graph: graph, selection: $selection).framed()
        case .map(let map): MapView(map: map)
        case .array(let array): ArrayView(array: array).framed()
        case .simple(let simple): SimpleValueView(value: simple.value).framed()
        }
    }
}

private extension DataView {
    var size: String {
        switch self {
        case .table(let table):
            [counted(table.total, "row"), counted(table.columns.filter { $0.change != .removed }.count, "column"), cut(table.hidden)]
                .compactMap { $0 }.joined(separator: ", ")
        case .graph(let graph):
            "\(counted(present(graph.nodes.map(\.change)), "node")), \(counted(present(graph.edges.map(\.change)), "edge"))"
        case .map(let map): counted(present(map.entries.map(\.change)), "key")
        case .array(let array): [counted(array.total, "item"), cut(array.hidden)].compactMap { $0 }.joined(separator: ", ")
        case .simple: ""
        }
    }

    private func present(_ changes: [Change]) -> Int { changes.count { $0 != .removed } }
    private func counted(_ count: Int, _ noun: String) -> String { "\(count) \(noun)\(count == 1 ? "" : "s")" }
    private func cut(_ hidden: Int) -> String? { hidden > 0 ? "last \(hidden) not shown" : nil }
}
