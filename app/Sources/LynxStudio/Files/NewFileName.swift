import Foundation

/// A name typed for a new file whose extension is fixed.
struct NewFileName: Equatable {
    static let forbidden = CharacterSet(charactersIn: "/\\:'")

    let folder: URL
    let kind: FileKind
    var stem: String

    /// The typed name, without an extension typed out of habit.
    private var cleanStem: String {
        let typed = stem.trimmingCharacters(in: .whitespaces)
        return typed.lowercased().hasSuffix(kind.suffix) ? String(typed.dropLast(kind.suffix.count)) : typed
    }

    var url: URL { folder.appending(path: cleanStem + kind.suffix) }

    var problem: String? {
        if cleanStem.isEmpty { return "Enter a file name." }
        if cleanStem.rangeOfCharacter(from: Self.forbidden) != nil { return "A file name can't contain / \\ : or '" }
        if cleanStem.hasPrefix(".") { return "A file name can't start with a dot." }
        if FileManager.default.fileExists(atPath: url.path) { return "\(url.lastPathComponent) already exists." }
        return nil
    }

    /// The first free name: `sales_edited`, then `sales_edited_2`…
    static func suggestion(_ stem: String, kind: FileKind, in folder: URL) -> NewFileName {
        var name = NewFileName(folder: folder, kind: kind, stem: stem)
        var number = 2
        while FileManager.default.fileExists(atPath: name.url.path) {
            name.stem = "\(stem)_\(number)"
            number += 1
        }
        return name
    }
}
