import Foundation
import Observation

/// The open folder and everything opened in it.
@MainActor @Observable
final class Workspace {
    enum Mode: Equatable { case view, script }

    enum Document {
        case data(DataDocument)
        case script(ScriptDocument)
    }

    /// A question for the user: what should the new file be called?
    struct NewFile: Identifiable {
        enum Purpose { case applyAs, saveScript }
        let purpose: Purpose
        let document: DataDocument
        /// Fixed when asked, so what is created is what was on screen.
        let contents: Data
        var name: NewFileName
        var id: URL { document.url }
    }

    private(set) var folder: URL?
    private(set) var tree: [FileNode] = []
    private(set) var selection: URL?
    private(set) var documents: [URL: Document] = [:]
    var mode = Mode.view
    var showsFiles = true
    var newFile: NewFile?

    private let engine: any Engine
    private var watcher: FolderWatcher?

    init(engine: any Engine) { self.engine = engine }

    var current: Document? { selection.flatMap { documents[$0] } }

    func open(_ folder: URL) {
        close()
        self.folder = folder
        selection = nil
        tree = FileTree.scan(folder)
        watcher = FolderWatcher(folder) { [weak self] in self?.refresh() }
    }

    /// Saves scripts and stops everything still running.
    func close() {
        documents.values.forEach(Self.close)
        documents = [:]
        newFile = nil
    }

    private static func close(_ document: Document) {
        switch document {
        case .data(let data): data.close()
        case .script(let script): script.close()
        }
    }

    func select(_ file: FileNode) {
        guard let kind = file.kind else { return }
        saveScripts()
        if documents[file.url] == nil {
            documents[file.url] = kind.isScript
                ? .script(ScriptDocument(url: file.url, engine: engine))
                : .data(DataDocument(url: file.url, engine: engine))
        }
        selection = file.url
    }

    /// Picks up what changed on disk, whoever changed it.
    func refresh() {
        guard let folder else { return }
        tree = FileTree.scan(folder)
        let existing = Set(tree.flatMap(\.files).map(\.url))
        for (url, document) in documents {
            guard existing.contains(url) else {
                Self.close(document)
                documents[url] = nil
                if selection == url { selection = nil }
                continue
            }
            switch document {
            case .data(let data): data.fileMayHaveChanged()
            case .script(let script): script.fileMayHaveChanged()
            }
        }
    }

    func saveScripts() {
        for case .script(let script) in documents.values { script.save() }
    }

    func content(of file: FileNode) -> ContentType? {
        if case .data(let data) = documents[file.url], let type = data.saved?.typeName {
            return ContentType(rawValue: type) ?? .text
        }
        return file.content
    }

    func hasChanges(_ file: FileNode) -> Bool {
        if case .data(let data) = documents[file.url] { data.hasChanges } else { false }
    }

    // MARK: New files

    func ask(_ purpose: NewFile.Purpose, for document: DataDocument) {
        let stem = document.url.deletingPathExtension().lastPathComponent
        switch purpose {
        case .applyAs:
            guard document.canApply, let output = document.output else { return }
            let name = NewFileName.suggestion(stem + "_edited", kind: document.kind, in: document.folder)
            newFile = NewFile(purpose: purpose, document: document, contents: output, name: name)
        case .saveScript:
            let name = NewFileName.suggestion(stem, kind: .lx, in: document.folder)
            newFile = NewFile(purpose: purpose, document: document, contents: Data((document.script.source + "\n").utf8), name: name)
        }
    }

    /// Creates the file asked for. Throws when it cannot be written, for the pop-up to show.
    func create(_ request: NewFile) throws {
        let created = request.name.url.standardizedFileURL
        try FileStore.create(created, with: request.contents)
        newFile = nil
        refresh()
        switch request.purpose {
        case .saveScript:
            request.document.say("Script saved as \(created.lastPathComponent).")
        case .applyAs:
            mode = .view
            if let file = tree.flatMap(\.files).first(where: { $0.url == created }) { select(file) }
        }
    }
}
