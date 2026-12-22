import SwiftUI

struct GraphView: View {
    let graph: GraphData
    @Binding var selection: String?
    @Environment(\.accent) private var accent

    var body: some View {
        let layout = GraphLayout(graph)
        GeometryReader { space in
            ScrollView([.horizontal, .vertical]) {
                ZStack {
                    ForEach(graph.edges, id: \.key) { edge in
                        if let from = layout.positions[edge.from], let to = layout.positions[edge.to] {
                            EdgeView(edge: edge, arrow: GraphArrow(from: from, to: to), accent: accent)
                        }
                    }
                    ForEach(graph.nodes, id: \.id) { node in
                        NodeView(node: node, isSelected: node.id == selection, accent: accent) {
                            selection = selection == node.id ? nil : node.id
                        }
                        .position(layout.positions[node.id] ?? .zero)
                    }
                }
                .frame(width: layout.size.width, height: layout.size.height)
                .frame(minWidth: space.size.width, minHeight: space.size.height)
            }
        }
        .background(DottedBackground())
    }
}

private extension GraphData.Edge {
    var key: [String] { [from, to] }
}

private struct EdgeView: View {
    let edge: GraphData.Edge
    let arrow: GraphArrow
    let accent: Accent

    var body: some View {
        let color = edge.change.isMarked ? accent.fill : Theme.faint
        ZStack {
            Path { path in
                path.move(to: arrow.start)
                path.addQuadCurve(to: point(back: GraphArrow.head, side: 0), control: arrow.control)
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2, dash: edge.change == .removed ? [5, 4] : []))
            Path { path in
                path.move(to: arrow.tip)
                path.addLine(to: point(back: GraphArrow.head, side: 5))
                path.addLine(to: point(back: GraphArrow.head, side: -5))
                path.closeSubpath()
            }
            .fill(color)
            if edge.value.type != "Void" || edge.old != nil {
                HStack(spacing: 5) {
                    if let old = edge.old { Text(old).strikethrough().foregroundStyle(Theme.dim) }
                    Text(edge.value.text).strikethrough(edge.change == .removed)
                        .foregroundStyle(edge.change.isMarked ? accent.mark : Theme.ink)
                }
                .font(Theme.small)
                .lineLimit(1)
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(Theme.panel, in: .capsule)
                .overlay { Capsule().strokeBorder(Theme.line) }
                .fixedSize()
                .position(arrow.label)
            }
        }
    }

    private func point(back: CGFloat, side: CGFloat) -> CGPoint {
        CGPoint(
            x: arrow.tip.x - arrow.direction.dx * back - arrow.direction.dy * side,
            y: arrow.tip.y - arrow.direction.dy * back + arrow.direction.dx * side
        )
    }
}

private struct NodeView: View {
    let node: GraphData.Node
    let isSelected: Bool
    let accent: Accent
    let select: () -> Void

    var body: some View {
        let isLit = isSelected || node.change.isMarked
        Button(action: select) {
            HStack(spacing: 9) {
                Text(node.id.prefix(1)).font(Theme.strong).foregroundStyle(isLit ? accent.onFill : accent.mark)
                    .frame(width: 32, height: 32).background(isLit ? accent.fill : accent.soft, in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(node.id).font(Theme.strong).strikethrough(node.change == .removed)
                    if node.value.type != "Void" { Text(node.value.text).font(Theme.small).foregroundStyle(Theme.dim) }
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 11)
            .frame(width: GraphLayout.nodeSize.width, height: GraphLayout.nodeSize.height)
            .background(Theme.panel, in: .rect(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(isLit ? accent.fill : Theme.line, lineWidth: isLit ? 2 : 1) }
            .shadow(color: .black.opacity(0.07), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
        .help(node.old.map { "Was \($0)" } ?? node.id)
    }
}

private struct DottedBackground: View {
    static let step: CGFloat = 20

    var body: some View {
        Canvas { context, size in
            var dots = Path()
            for x in stride(from: Self.step / 2, to: size.width, by: Self.step) {
                for y in stride(from: Self.step / 2, to: size.height, by: Self.step) {
                    dots.addEllipse(in: CGRect(x: x, y: y, width: 1.5, height: 1.5))
                }
            }
            context.fill(dots, with: .color(Theme.dot))
        }
    }
}
