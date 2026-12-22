import Foundation

/// Every write to the user's project goes through here.
enum FileStore {
    static func read(_ url: URL) throws -> Data {
        try Data(contentsOf: url)
    }

    static func replace(_ url: URL, with data: Data) throws {
        try data.write(to: url, options: .atomic)
    }

    /// Fails if the file exists, even if it appeared a moment ago.
    static func create(_ url: URL, with data: Data) throws {
        try data.write(to: url, options: .withoutOverwriting)
    }
}
