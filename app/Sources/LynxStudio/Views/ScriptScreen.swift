import SwiftUI

/// A `.lx` file: its text, a Run button, and what it printed.
struct ScriptScreen: View {
    let workspace: Workspace
    let document: ScriptDocument

    var body: some View {
        VStack(spacing: 0) {
            HeaderBar(workspace: workspace, name: document.url.lastPathComponent, type: ContentType.script.rawValue)
            if let result = document.result {
                VSplitView {
                    editor.frame(minHeight: 120, maxHeight: .infinity).layoutPriority(1)
                    output(result).frame(minHeight: 200)
                }
            } else {
                editor
            }
            HStack(spacing: 8) {
                StatusLine(message: document.message)
                if document.isRunning {
                    ProgressView().controlSize(.small)
                    Button("Stop", action: document.stop).buttonStyle(AccentButton(role: .main))
                } else {
                    Button("Run", action: document.run).buttonStyle(AccentButton(role: .main))
                        .keyboardShortcut(.return, modifiers: .command)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .frame(height: 56)
        }
    }

    private var editor: some View {
        CodeEditor(text: document.text, onChange: document.edit).padding(.horizontal, Theme.gutter)
    }

    private func output(_ result: RunResult) -> some View {
        let isSilent = result.output.isEmpty && result.error.isEmpty
        return OutputText(output: isSilent ? "Finished with no output." : result.output, error: result.error)
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 12)
            .background(Theme.background)
    }
}
