import SwiftUI

/// A map as a tree: each name leads to its value, or to another branch.
struct MapView: View {
    let map: MapData
    @Environment(\.accent) private var accent

    var body: some View {
        let layout = MapLayout(map.entries)
        ScrollView([.horizontal, .vertical]) {
            ZStack(alignment: .topLeading) {
                ForEach(layout.items) { item in
                    if let parent = item.parent { link(from: parent, to: item) }
                }
                // Laid out in rows and columns so long values make the canvas grow.
                ForEach(layout.items) { item in
                    ItemView(entry: item.entry, accent: accent)
                        .frame(height: MapLayout.itemHeight)
                        .padding(.leading, item.position.x)
                        .padding(.top, item.position.y - MapLayout.itemHeight / 2)
                }
            }
            .padding(2)
            .frame(minHeight: layout.height, alignment: .topLeading)
        }
        .defaultScrollAnchor(.topLeading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func link(from start: CGPoint, to item: MapLayout.Item) -> some View {
        Path { path in
            let middle = (start.x + item.position.x) / 2
            path.move(to: start)
            path.addCurve(
                to: item.position, control1: CGPoint(x: middle, y: start.y), control2: CGPoint(x: middle, y: item.position.y)
            )
        }
        .stroke(item.entry.change.isMarked ? accent.fill : Theme.faint, lineWidth: 2)
    }
}

private struct ItemView: View {
    let entry: MapData.Entry
    let accent: Accent
    private let shape = RoundedRectangle(cornerRadius: MapLayout.itemHeight / 2, style: .circular)

    var body: some View {
        let isMarked = entry.change.isMarked
        HStack(spacing: 8) {
            Text(entry.key).font(Theme.strong).foregroundStyle(accent.mark).lineLimit(1)
                .padding(.horizontal, 13)
                .frame(minWidth: entry.entries == nil ? nil : MapLayout.branchWidth, maxHeight: .infinity)
                .frame(maxWidth: entry.entries == nil ? nil : MapLayout.branchWidth)
                .background(accent.soft, in: shape)
            if entry.entries == nil {
                if let old = entry.old { Text(old).strikethrough().foregroundStyle(Theme.dim) }
                Text(entry.value.text).monospacedDigit().foregroundStyle(isMarked ? accent.mark : Theme.ink)
                    .strikethrough(entry.change == .removed).lineLimit(1).textSelection(.enabled).padding(.trailing, 14)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .background(Theme.panel, in: shape)
        .overlay { shape.strokeBorder(isMarked ? accent.fill : Theme.line, lineWidth: isMarked ? 2 : 1) }
    }
}
