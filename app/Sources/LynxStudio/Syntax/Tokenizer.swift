import Foundation

/// Lynx's surface syntax, generated from Lynx itself (`make language`).
struct Language: Decodable {
    struct Patterns: Decodable {
        let text: String
        let number: String
        let identifier: String
    }
    let comment: String
    let blockComment: String
    let keywords: Set<String>
    let symbols: [String]
    let patterns: Patterns
    let graphHeader: [String]

    static let lynx: Language = {
        // Shipped inside the app: failing to load it is a build mistake, not something to recover from.
        let url = resources.url(forResource: "language", withExtension: "json")!
        return try! JSONDecoder().decode(Language.self, from: Data(contentsOf: url))
    }()

    /// The built app keeps resources in its own Resources folder; tests use the package's.
    private static var resources: Bundle {
        Bundle.main.url(forResource: "language", withExtension: "json") == nil ? .module : .main
    }
}

struct Token: Equatable {
    enum Kind: CaseIterable {
        case comment, text, number, keyword, identifier, symbol
    }
    let kind: Kind
    let range: NSRange
    let string: String
}

/// Splits source into tokens, for colouring and for renaming. Goes line by line, like Lynx's own lexer,
/// and skips characters it does not know.
enum Tokenizer {
    private static let kinds: [Token.Kind] = [.comment, .text, .number, .symbol, .identifier]
    private static let regex: NSRegularExpression = {
        let language = Language.lynx
        let groups = [
            NSRegularExpression.escapedPattern(for: language.comment) + ".*",
            uncaptured(language.patterns.text),
            uncaptured(language.patterns.number),
            language.symbols.map(NSRegularExpression.escapedPattern).joined(separator: "|"),
            language.patterns.identifier,
        ]
        return try! NSRegularExpression(pattern: groups.map { "(\($0))" }.joined(separator: "|"))
    }()

    static func tokens(in source: String) -> [Token] {
        let whole = source as NSString
        let block = Language.lynx.blockComment
        var tokens: [Token] = []
        var insideBlock = false
        whole.enumerateSubstrings(in: NSRange(location: 0, length: whole.length), options: .byLines) { line, range, _, _ in
            let line = line ?? ""
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if insideBlock || trimmed.hasPrefix(block) {
                tokens.append(Token(kind: .comment, range: range, string: line))
                insideBlock = !insideBlock || !trimmed.hasSuffix(block)
            } else {
                tokens += Self.tokens(in: whole, line: range)
            }
        }
        return tokens
    }

    private static func tokens(in source: NSString, line: NSRange) -> [Token] {
        regex.matches(in: source as String, range: line).compactMap { match in
            guard let index = kinds.indices.first(where: { match.range(at: $0 + 1).location != NSNotFound }) else { return nil }
            let string = source.substring(with: match.range)
            let isKeyword = kinds[index] == .identifier && Language.lynx.keywords.contains(string)
            return Token(kind: isKeyword ? .keyword : kinds[index], range: match.range, string: string)
        }
    }

    /// Lynx's patterns have groups of their own, which would shift the numbering above.
    private static func uncaptured(_ pattern: String) -> String {
        pattern.replacingOccurrences(of: "(?<!\\\\)\\((?!\\?)", with: "(?:", options: .regularExpression)
    }
}
