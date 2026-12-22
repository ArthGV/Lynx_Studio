import SwiftUI

/// Where the script of a data file is typed, under a fixed line that reads the file.
struct Terminal: View {
    let workspace: Workspace
    let document: DataDocument
    @State private var name = ""
    @FocusState private var isNaming: Bool
    @Environment(\.accent) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            fixedLine
            HStack(alignment: .top, spacing: 8) {
                Text(">").font(Theme.code).foregroundStyle(accent.mark).frame(width: 12).padding(.top, CodeEditor.inset)
                CodeEditor(
                    text: document.script.body, placeholder: document.hint, errorLine: document.errorLine,
                    onChange: document.edit
                )
            }
            if !document.printed.isEmpty { OutputText(output: document.printed).frame(maxHeight: 90) }
            footer
        }
        .padding(.horizontal, Theme.gutter)
        .background(Theme.background)
        .onAppear { name = document.script.name }
        .onChange(of: document.script.name) { name = document.script.name }
    }

    private var fixedLine: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock").font(Theme.small).foregroundStyle(Theme.dim).frame(width: 12)
                .accessibilityLabel("Fixed line")
            HStack(spacing: 0) {
                TextField("Name", text: $name)
                    .textFieldStyle(.plain)
                    .fixedSize()
                    .focused($isNaming)
                    .overlay(alignment: .bottom) {
                        DashedLine(color: isNaming ? accent.fill : Theme.faint).offset(y: 2)
                    }
                    .help("Rename")
                    .onSubmit { isNaming = false }
                    .onExitCommand {
                        name = document.script.name
                        isNaming = false
                    }
                    .onChange(of: isNaming) { if !isNaming { commitName() } }
                Text(document.script.header).foregroundStyle(Theme.dim).lineLimit(1).truncationMode(.middle)
            }
            .font(Theme.code)
            Spacer()
            IconButton(title: "Save script", symbol: "square.and.arrow.down") { workspace.ask(.saveScript, for: document) }
                .disabled(document.script.isEmpty)
                .opacity(document.script.isEmpty ? 0.45 : 1)
        }
        .padding(.top, 8)
    }

    private func commitName() {
        document.rename(to: name)
        name = document.script.name  // back to the old one if refused
    }

    private var footer: some View {
        HStack(spacing: 8) {
            StatusLine(message: document.message)
            if document.canApply {
                Button("Apply as") { workspace.ask(.applyAs, for: document) }.buttonStyle(AccentButton(role: .quiet))
                Button("Apply", action: document.apply).buttonStyle(AccentButton(role: .main))
                    .keyboardShortcut(.return, modifiers: .command)
            } else if document.canUndo {
                Button("Undo", action: document.undo).buttonStyle(AccentButton(role: .quiet))
            }
        }
        .frame(height: 52)
    }
}

private struct DashedLine: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            var line = Path()
            line.move(to: CGPoint(x: 0, y: size.height / 2))
            line.addLine(to: CGPoint(x: size.width, y: size.height / 2))
            context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
        }
        .frame(height: 1)
    }
}

struct StatusLine: View {
    let message: StatusMessage?

    var body: some View {
        HStack(spacing: 7) {
            if let message {
                if message.isError { Image(systemName: "exclamationmark.triangle") }
                Text(message.text).lineLimit(2).textSelection(.enabled)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(message?.isError == true ? Theme.error : Theme.dim)
    }
}

struct OutputText: View {
    let output: String
    var error = ""

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 4) {
                if !output.isEmpty { Text(output) }
                if !error.isEmpty { Text(error).foregroundStyle(Theme.error) }
            }
            .font(Theme.code)
            .textSelection(.enabled)
            .fixedSize()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .defaultScrollAnchor(.topLeading)
    }
}

private extension DataDocument {
    /// A line that would work on this very file, shown while the script is empty.
    var hint: String {
        let name = script.name
        switch saved {
        case .table(let table):
            guard let column = table.columns.last(where: { $0.type == "Number" }) ?? table.columns.first else { return "" }
            return column.type == "Number" ? "\(name): where \(name) '\(column.name)' > 100" : "\(name): order \(name) '\(column.name)'"
        case .graph(let graph): return graph.nodes.first.map { "\(name) '\($0.id)': 'new value'" } ?? ""
        case .map(let map): return map.entries.first { $0.entries == nil }.map { "\(name) '\($0.key)': 'new value'" } ?? ""
        case .array: return "\(name) <: 'new item'"
        case .simple, nil: return ""
        }
    }
}
