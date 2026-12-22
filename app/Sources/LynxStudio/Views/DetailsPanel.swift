import SwiftUI

struct Details: Equatable {
    let title: String
    let subtitle: String
    let facts: [Summary.Fact]
    var bars: [Summary.Bar] = []
}

extension DataView {
    func details(of selection: String?) -> Details? {
        switch self {
        case .table(let table):
            table.columns.first { $0.name == selection }.map {
                Details(title: $0.name, subtitle: $0.type, facts: $0.summary.facts, bars: $0.summary.bars)
            }
        case .graph(let graph):
            graph.nodes.first { $0.id == selection }.map { node in
                let targets = graph.edges.filter { $0.from == node.id && $0.change != .removed }.map(\.to)
                let sources = graph.edges.filter { $0.to == node.id && $0.change != .removed }.map(\.from)
                return Details(title: node.id, subtitle: "Node", facts: [
                    .init(label: "Value", value: node.value.text),
                    .init(label: "Points to", value: targets.joined(separator: ", ")),
                    .init(label: "Reached from", value: sources.joined(separator: ", ")),
                ].filter { !$0.value.isEmpty })
            }
        case .map, .array, .simple: nil
        }
    }
}

struct DetailsPanel: View {
    let details: Details
    @Environment(\.accent) private var accent

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(details.title).font(Theme.strong)
                    Text(details.subtitle).foregroundStyle(Theme.dim)
                }
                ForEach(details.facts, id: \.label) { fact in
                    HStack(alignment: .top) {
                        Text(fact.label).foregroundStyle(Theme.dim)
                        Spacer()
                        Text(fact.value).multilineTextAlignment(.trailing).monospacedDigit().textSelection(.enabled)
                    }
                }
                ForEach(details.bars, id: \.label) { bar($0) }
            }
            .padding(.top, 8)
        }
        .frame(width: Theme.detailsWidth)
    }

    private func bar(_ bar: Summary.Bar) -> some View {
        let most = details.bars.map(\.count).max() ?? 1
        return VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(bar.label).lineLimit(1)
                Spacer()
                Text("\(bar.count)").foregroundStyle(Theme.dim)
            }
            .font(Theme.small.monospacedDigit())
            Capsule().fill(Theme.line).frame(height: 6).overlay(alignment: .leading) {
                GeometryReader { space in
                    Capsule().fill(accent.fill).frame(width: space.size.width * CGFloat(bar.count) / CGFloat(max(most, 1)))
                }
            }
        }
    }
}
