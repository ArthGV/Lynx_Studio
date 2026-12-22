import Foundation

enum FileKind: String, CaseIterable, Sendable {
    case csv, yaml, txt, lx

    init?(_ url: URL) { self.init(rawValue: url.pathExtension) }

    var isScript: Bool { self == .lx }
    var suffix: String { ".\(rawValue)" }
}

/// What a file holds, for its icon. A CSV's extension is not enough: it can be a Table, a Graph or an Array.
enum ContentType: String, Sendable {
    case table = "Table", graph = "Graph", map = "Map", array = "Array", text = "Text", script = "Script"

    static let sniffedBytes = 4096

    /// A quick guess from the first lines. Opening the file gives the real answer.
    static func guess(_ url: URL, kind: FileKind) -> ContentType {
        switch kind {
        case .lx: return .script
        case .yaml: return .map
        case .txt: return .text
        case .csv:
            guard let file = try? FileHandle(forReadingFrom: url), let start = try? file.read(upToCount: sniffedBytes) else { return .table }
            let lines = String(decoding: start, as: UTF8.self).split(whereSeparator: \.isNewline)
            if lines.first.map(String.init) == Language.lynx.graphHeader.joined(separator: ",") { return .graph }
            return lines.count == 1 && start.count < sniffedBytes ? .array : .table
        }
    }
}

/// A folder or a file. Only files with a `kind` can be opened.
struct FileNode: Identifiable, Equatable, Sendable {
    let url: URL
    /// `nil` for a folder, and for a file Lynx cannot open.
    let kind: FileKind?
    let content: ContentType?
    /// `nil` for a file.
    let children: [FileNode]?

    var isFolder: Bool { children != nil }
    var id: URL { url }
    var name: String { url.lastPathComponent }
    /// This file, or every file under this folder.
    var files: [FileNode] { children?.flatMap(\.files) ?? [self] }
}

enum FileTree {
    /// Folders first, then files, each in Finder's order. Hidden files are left out.
    static func scan(_ folder: URL) -> [FileNode] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey]
        let urls = try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: keys, options: .skipsHiddenFiles
        )
        let nodes = (urls ?? []).map { url in
            let values = try? url.resourceValues(forKeys: Set(keys))
            if values?.isDirectory == true, values?.isSymbolicLink != true {
                return FileNode(url: url.standardizedFileURL, kind: nil, content: nil, children: scan(url))
            }
            let kind = FileKind(url)
            let content = kind.map { ContentType.guess(url, kind: $0) }
            return FileNode(url: url.standardizedFileURL, kind: kind, content: content, children: nil)
        }
        return nodes.sorted { a, b in
            a.isFolder == b.isFolder
                ? a.name.localizedStandardCompare(b.name) == .orderedAscending
                : a.isFolder
        }
    }
}
