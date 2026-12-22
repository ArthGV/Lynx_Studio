import Foundation

/// The script typed under a data file: a fixed line that reads the file, then the user's own lines.
struct LiveScript: Equatable {
    static let defaultName = "data"
    /// The fixed line comes first, so the user's first line is line 2 of the program.
    static let headerLines = 1

    let file: String
    private(set) var name = defaultName
    var body = ""

    var isEmpty: Bool { body.allSatisfy(\.isWhitespace) }

    /// The fixed line after the name: `: read 'sales.csv'`.
    var header: String {
        let escaped = file.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
        return ": read '\(escaped)'"
    }

    var source: String { "\(name)\(header)\n\(body)" }

    var request: PreviewRequest { PreviewRequest(file: file, name: name, source: source) }

    /// The same script with nothing typed: opens the file as it is.
    var opening: PreviewRequest { LiveScript(file: file).request }

    func editorLine(_ programLine: Int?) -> Int? {
        guard let programLine, programLine > Self.headerLines else { return nil }
        return programLine - Self.headerLines
    }

    /// Renames the data everywhere in the script, or explains why the name is refused.
    mutating func rename(to newName: String) -> String? {
        let newName = newName.trimmingCharacters(in: .whitespaces)
        guard newName != name else { return nil }
        let tokens = Tokenizer.tokens(in: newName)
        guard tokens.count == 1, tokens[0].string == newName, [.identifier, .keyword].contains(tokens[0].kind) else {
            return "A name starts with a letter and has only letters, numbers and single _."
        }
        if tokens[0].kind == .keyword { return "“\(newName)” is a Lynx keyword, pick another name." }

        let names = Tokenizer.tokens(in: body).filter { $0.kind == .identifier }
        if names.contains(where: { $0.string == newName }) { return "“\(newName)” is already used in this script." }
        let renamed = NSMutableString(string: body)
        for token in names.reversed() where token.string == name {
            renamed.replaceCharacters(in: token.range, with: newName)
        }
        body = renamed as String
        name = newName
        return nil
    }
}
