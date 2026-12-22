import SwiftUI

/// Asks for a file name, with the extension fixed. Used by Apply as and Save script.
struct NewFileSheet: View {
    @State var request: Workspace.NewFile
    let create: (Workspace.NewFile) throws -> Void
    @State private var failure: String?
    @FocusState private var isTyping: Bool
    @Environment(\.dismiss) private var dismiss

    private var problem: String? { request.name.problem ?? failure }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 15, weight: .semibold))
                Text(explanation).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 2) {
                TextField("File name", text: $request.name.stem).textFieldStyle(.plain).focused($isTyping).onSubmit(submit)
                Text(request.name.kind.suffix).foregroundStyle(Theme.dim)
            }
            .font(.system(size: 14))
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(Theme.background, in: .rect(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.faint) }
            Text(problem ?? " ").font(Theme.small).foregroundStyle(Theme.error)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(AccentButton(role: .quiet)).keyboardShortcut(.cancelAction)
                Button(request.purpose == .applyAs ? "Create" : "Save", action: submit)
                    .buttonStyle(AccentButton(role: .main)).disabled(request.name.problem != nil)
            }
        }
        .padding(22)
        .frame(width: 400)
        .font(Theme.body)
        .foregroundStyle(Theme.ink)
        .background(Theme.panel)
        .onAppear { isTyping = true }
        .onChange(of: request.name) { failure = nil }
    }

    private var title: String { request.purpose == .applyAs ? "Apply to a new file" : "Save the script" }

    private var explanation: String {
        let file = request.document.url.lastPathComponent
        return request.purpose == .applyAs ? "It is created next to \(file), which stays unchanged." : "It is saved next to \(file)."
    }

    private func submit() {
        guard request.name.problem == nil else { return }
        do { try create(request) } catch { failure = error.localizedDescription }
    }
}
