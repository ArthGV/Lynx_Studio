import SwiftUI

@main
struct LynxStudioApp: App {
    @State private var workspace = Workspace(engine: PythonEngine.installed())
    @AppStorage("folder") private var lastFolder = ""

    var body: some Scene {
        Window("Lynx Studio", id: "main") {
            MainWindow(workspace: workspace, openFolder: chooseFolder)
                .preferredColorScheme(.light)
                .onAppear(perform: reopen)
                .onReceive(notification(NSApplication.willResignActiveNotification)) { _ in workspace.saveScripts() }
                .onReceive(notification(NSApplication.willTerminateNotification)) { _ in workspace.close() }
        }
        .defaultSize(width: 1180, height: 760)
        .commands { StudioCommands(workspace: workspace, openFolder: chooseFolder) }
    }

    private func notification(_ name: Notification.Name) -> NotificationCenter.Publisher {
        NotificationCenter.default.publisher(for: name)
    }

    private func reopen() {
        guard workspace.folder == nil, FileManager.default.fileExists(atPath: lastFolder) else { return }
        workspace.open(URL(filePath: lastFolder, directoryHint: .isDirectory))
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        workspace.open(folder)
        lastFolder = folder.path
    }
}

struct StudioCommands: Commands {
    @Bindable var workspace: Workspace
    let openFolder: () -> Void

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Open Folder…", action: openFolder).keyboardShortcut("o")
        }
        CommandGroup(before: .sidebar) {
            Button("View Data") { workspace.mode = .view }.keyboardShortcut("1")
            Button("Script Data") { workspace.mode = .script }.keyboardShortcut("2")
            Button(workspace.showsFiles ? "Hide Files" : "Show Files") { workspace.showsFiles.toggle() }.keyboardShortcut("0")
            Divider()
        }
    }
}
