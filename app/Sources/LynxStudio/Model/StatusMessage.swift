/// The one line shown at the bottom of the terminal.
enum StatusMessage: Equatable {
    case note(String)
    case error(String)

    var text: String {
        switch self {
        case .note(let text), .error(let text): text
        }
    }

    var isError: Bool {
        if case .error = self { true } else { false }
    }
}
