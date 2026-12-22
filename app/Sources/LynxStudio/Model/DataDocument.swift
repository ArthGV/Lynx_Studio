import Foundation
import Observation

/// An open data file: what it holds, the script typed under it, and that script's live result.
@MainActor @Observable
final class DataDocument {
    static let previewDelay: Duration = .milliseconds(300)

    /// One Apply, kept so it can be taken back.
    private struct Applied {
        let before: Data
        let after: Data
    }

    let url: URL
    private(set) var script: LiveScript
    /// The file as it is on disk.
    private(set) var saved: DataView?
    /// The last result that worked. Stays visible, dimmed, while the script has an error.
    private(set) var result: DataView?
    private(set) var printed = ""
    private(set) var message: StatusMessage?
    /// The editor line to underline.
    private(set) var errorLine: Int?

    private var reply: PreviewReply?  // for the script exactly as typed now, nil while waiting
    private var base: Data?  // the bytes the current reply is computed from
    private var needsReload = true
    private var history: [Applied] = []
    private var work: Task<Void, Never>?

    private let engine: any Engine
    private let delay: Duration

    init(url: URL, engine: any Engine, delay: Duration = previewDelay) {
        self.url = url
        self.engine = engine
        self.delay = delay
        script = LiveScript(file: url.lastPathComponent)
        reload()
    }

    var folder: URL { url.deletingLastPathComponent() }
    var kind: FileKind { FileKind(url)! }  // only created for files the tree recognised
    var hasFailed: Bool { message?.isError ?? false }
    /// The script has an error, so what is on screen is from before it.
    var showsOldResult: Bool { hasFailed && reply?.view == nil }
    var hasChanges: Bool { !script.isEmpty && (reply?.changed ?? false) }
    var canApply: Bool { hasChanges && output != nil }
    /// What Apply would write.
    var output: Data? { (reply?.output).map { Data($0.utf8) } }
    var canUndo: Bool { script.isEmpty && base != nil && history.last?.after == base }

    // MARK: Editing

    func edit(_ body: String) {
        guard body != script.body else { return }
        script.body = body
        refresh(after: delay)
    }

    func rename(to name: String) {
        var renamed = script
        if let problem = renamed.rename(to: name) {
            message = .error(problem)
        } else if renamed != script {
            script = renamed
            refresh()
        }
    }

    // MARK: Saving

    func apply() {
        guard canApply, let base, let output else { return }
        guard overwrite(expecting: base, with: output) else { return }
        history.append(Applied(before: base, after: output))
        script.body = ""
        reload(saying: .note("Saved."))
    }

    func undo() {
        guard canUndo, let last = history.last, overwrite(expecting: last.after, with: last.before) else { return }
        history.removeLast()
        reload()
    }

    func say(_ note: String) { message = .note(note) }

    /// Never writes over a version of the file the user has not seen.
    private func overwrite(expecting expected: Data, with new: Data) -> Bool {
        do {
            guard try FileStore.read(url) == expected else {
                reload(saying: .note("The file changed on disk, so nothing was saved. This is the new version."))
                return false
            }
            try FileStore.replace(url, with: new)
            base = new
            return true
        } catch {
            message = .error(error.localizedDescription)
            return false
        }
    }

    // MARK: Previewing

    func close() { work?.cancel() }

    func fileMayHaveChanged() {
        if (try? FileStore.read(url)) != base { reload() }
    }

    private func reload(saying note: StatusMessage? = nil) {
        needsReload = true
        refresh(saying: note)
    }

    /// Recomputes the result. A newer call cancels this one, which also stops its process.
    private func refresh(after delay: Duration = .zero, saying note: StatusMessage? = nil) {
        work?.cancel()
        reply = nil
        message = note
        errorLine = nil
        work = Task {
            do {
                try await Task.sleep(for: delay)
                try await compute()
            } catch where !Task.isCancelled {
                message = .error(error.localizedDescription)
            } catch {}
        }
    }

    private func compute() async throws {
        base = try FileStore.read(url)
        if needsReload || script.isEmpty {
            let opened = try await engine.preview(script.opening, in: folder)
            try Task.checkCancellation()
            needsReload = false
            saved = opened.view
            if script.isEmpty { return accept(opened) }
        }
        let live = try await engine.preview(script.request, in: folder)
        try Task.checkCancellation()
        accept(live)
    }

    private func accept(_ new: PreviewReply) {
        reply = new
        printed = new.printed
        if let view = new.view { result = view }
        if let error = new.error {
            message = .error(error.text)
            errorLine = script.editorLine(error.line)
        }
    }

    /// Waits until nothing is being computed. For tests.
    func settle() async {
        while let waiting = work {
            await waiting.value
            if waiting == work { return }
        }
    }
}
