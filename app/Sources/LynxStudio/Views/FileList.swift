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
    @State private var isOpen = false
    @Environment(\.accent) private var accent

    var body: some View {
        if let children = node.children {
            row(symbol: isOpen ? "chevron.down" : "chevron.right", iconColor: Theme.dim) { isOpen.toggle() }
            if isOpen {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(children) { FileRow(workspace: workspace, node: $0) }
                }
                .padding(.leading, 14)
            }
        } else {
            let content = workspace.content(of: node)
            row(symbol: content.symbol, iconColor: content?.color ?? Theme.dim, isSelected: workspace.selection == node.url) {
                workspace.select(node)
            }
            .disabled(node.kind == nil)
        }
    }

    private func row(symbol: String, iconColor: Color, isSelected: Bool = false, action: @escaping () -> Void) -> some View {
        let canOpen = node.isFolder || node.kind != nil
        return Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(Theme.small).frame(width: 16).foregroundStyle(isSelected ? accent.onFill : iconColor)
                Text(node.name).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                if workspace.hasChanges(node) {
                    Circle().frame(width: 6, height: 6).accessibilityLabel("Not applied")
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .foregroundStyle(isSelected ? accent.onFill : canOpen ? Theme.ink : Theme.dim)
            .background(isSelected ? accent.fill : .clear, in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private extension ContentType? {
    var symbol: String {
        switch self {
        case .table: "tablecells"
        case .graph: "point.3.connected.trianglepath.dotted"
        case .map: "list.bullet.indent"
        case .array: "list.number"
        case .script: "chevron.left.forwardslash.chevron.right"
        case .text: "doc.text"
        case nil: "doc"
        }
    }
}
