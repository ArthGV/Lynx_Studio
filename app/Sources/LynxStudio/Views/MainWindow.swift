import SwiftUI

struct MainWindow: View {
    @Bindable var workspace: Workspace
    let openFolder: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
            if workspace.folder != nil && workspace.showsFiles {
                Rectangle().fill(Theme.line).frame(width: 1)
                FileList(workspace: workspace).frame(width: Theme.filesWidth)
            }
        }
        .font(Theme.body)
        .foregroundStyle(Theme.ink)
        .background(Theme.background)
        .environment(\.accent, accent)
        .frame(minWidth: 760, minHeight: 480)
        .sheet(item: $workspace.newFile) { request in
            NewFileSheet(request: request, create: workspace.create).environment(\.accent, accent)
        }
    }

    @ViewBuilder private var content: some View {
        switch workspace.current {
        case .data(let document): DataScreen(workspace: workspace, document: document).id(document.url)
        case .script(let document): ScriptScreen(workspace: workspace, document: document).id(document.url)
        case nil: StartScreen(hasFolder: workspace.folder != nil, openFolder: openFolder)
        }
    }

    private var accent: Accent {
        switch workspace.current {
        case .script: .running
        case .data where workspace.mode == .script: .editing
        default: .viewing
        }
    }
}

struct StartScreen: View {
    let hasFolder: Bool
    let openFolder: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text(hasFolder ? "Choose a file" : "Lynx Studio").font(Theme.title)
            if !hasFolder {
                Text("Open a folder with your data and scripts.").foregroundStyle(Theme.dim)
                Button("Open Folder", action: openFolder).buttonStyle(AccentButton(role: .main))
            }
        }
    }
}
