import SwiftUI

struct HeaderBar: View {
    @Bindable var workspace: Workspace
    let name: String
    let type: String
    var size = ""
    var hasModes = false
    @Environment(\.accent) private var accent

    var body: some View {
        HStack(spacing: 12) {
            Text(name).font(Theme.title).lineLimit(1).truncationMode(.middle)
            if !type.isEmpty {
                Text(type).font(Theme.strong).foregroundStyle(accent.mark)
                    .padding(.horizontal, 9).padding(.vertical, 3)
                    .background(accent.soft, in: .rect(cornerRadius: 7))
            }
            Text(size).foregroundStyle(Theme.dim).lineLimit(1)
            Spacer()
            if hasModes { modes }
            IconButton(title: workspace.showsFiles ? "Hide files" : "Show files", symbol: "sidebar.right") {
                workspace.showsFiles.toggle()
            }
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.vertical, 14)
    }

    private var modes: some View {
        HStack(spacing: 0) {
            mode("View", .view)
            mode("Script", .script)
        }
        .padding(3)
        .background(Theme.sidebar, in: .rect(cornerRadius: 9))
    }

    private func mode(_ title: String, _ mode: Workspace.Mode) -> some View {
        let isOn = workspace.mode == mode
        return Button { workspace.mode = mode } label: {
            Text(title).font(Theme.strong).padding(.horizontal, 15).frame(height: 26)
                .foregroundStyle(isOn ? accent.onFill : Theme.dim)
                .background(isOn ? accent.fill : .clear, in: .rect(cornerRadius: 7))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
