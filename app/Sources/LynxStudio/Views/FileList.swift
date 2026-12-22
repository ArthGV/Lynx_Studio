import SwiftUI

struct FileList: View {
    let workspace: Workspace

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                Text(workspace.folder?.lastPathComponent ?? "")
                    .font(Theme.strong).foregroundStyle(Theme.dim).lineLimit(1).padding(.horizontal, 10).padding(.bottom, 8)
                ForEach(workspace.tree) { FileRow(workspace: workspace, node: $0) }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.sidebar)
    }
}

private struct FileRow: View {
    let workspace: Workspace
    let node: FileNode
    @State private var isOpen = true
    @Environment(\.accent) private var accent

    var body: some View {
        if let children = node.children {
            row(symbol: isOpen ? "chevron.down" : "chevron.right", isSelected: false) { isOpen.toggle() }
            if isOpen {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(children) { FileRow(workspace: workspace, node: $0) }
                }
                .padding(.leading, 14)
            }
        } else {
            row(symbol: symbol, isSelected: workspace.selection == node.url) { workspace.select(node) }
        }
    }

    private func row(symbol: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(Theme.small).frame(width: 16)
                Text(node.name).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                if workspace.hasChanges(node) {
                    Circle().frame(width: 6, height: 6).accessibilityLabel("Not applied")
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .foregroundStyle(isSelected ? accent.onFill : Theme.ink)
            .background(isSelected ? accent.fill : .clear, in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var symbol: String {
        switch workspace.content(of: node) {
        case .table: "tablecells"
        case .graph: "point.3.connected.trianglepath.dotted"
        case .map: "list.bullet.indent"
        case .array: "list.number"
        case .script: "chevron.left.forwardslash.chevron.right"
        case .text, nil: "doc.text"
        }
    }
}
