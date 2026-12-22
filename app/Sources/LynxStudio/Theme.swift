import SwiftUI

/// Every colour, font and size of the app.
enum Theme {
    static let background = Color(hex: 0xFEFDFB)
    static let sidebar = Color(hex: 0xFAF8F5)
    static let panel = Color(hex: 0xFFFEFD)
    static let stripe = Color(hex: 0xFBFAF7)
    static let ink = Color(hex: 0x262422)
    static let dim = Color(hex: 0x67635D)
    static let line = Color(hex: 0xECE9E3)
    static let dot = Color(hex: 0xE2DFD8)
    static let faint = Color(hex: 0xC8C4BC)
    static let error = Color(hex: 0xC00013)

    static let title = Font.system(size: 20, weight: .semibold)
    static let body = Font.system(size: 13)
    static let strong = Font.system(size: 13, weight: .semibold)
    static let small = Font.system(size: 12)
    static let code = Font.system(size: codeSize, design: .monospaced)
    static let codeSize: CGFloat = 13

    static let radius: CGFloat = 10
    static let gutter: CGFloat = 28
    static let filesWidth: CGFloat = 220
    static let detailsWidth: CGFloat = 210
}

/// The colour of what the user is doing. This is the only place yellow, red and blue are chosen.
struct Accent: Equatable {
    let fill: Color
    let onFill: Color
    /// A pale background.
    let soft: Color
    /// Text on a pale background.
    let mark: Color

    static let viewing = Accent(fill: Color(hex: 0xFFCC00), onFill: Theme.ink, soft: Color(hex: 0xFFF3C4), mark: Theme.ink)
    static let editing = Accent(fill: Color(hex: 0xD70015), onFill: .white, soft: Color(hex: 0xFCECEA), mark: Color(hex: 0xC00013))
    static let running = Accent(fill: Color(hex: 0x0A64D6), onFill: .white, soft: Color(hex: 0xE8F0FA), mark: Color(hex: 0x0A5BC4))
}

private struct AccentKey: EnvironmentKey {
    static let defaultValue = Accent.viewing
}

extension EnvironmentValues {
    var accent: Accent {
        get { self[AccentKey.self] }
        set { self[AccentKey.self] = newValue }
    }
}

extension Color {
    init(hex: UInt32) {
        let part = { (shift: UInt32) in Double((hex >> shift) & 0xFF) / 255 }
        self.init(red: part(16), green: part(8), blue: part(0))
    }
}

extension ContentType {
    /// The colour of its icon in the file list.
    var color: Color {
        switch self {
        case .table: Color(hex: 0x1F8A4C)
        case .graph: Color(hex: 0x8944AB)
        case .map: Color(hex: 0xC25E00)
        case .array: Color(hex: 0x0B7F8C)
        case .text: Color(hex: 0xB8336A)
        case .script: Accent.running.fill
        }
    }
}

extension Change {
    var isMarked: Bool { self != .same }
}

struct AccentButton: ButtonStyle {
    enum Role { case main, quiet }
    @Environment(\.accent) private var accent
    @Environment(\.isEnabled) private var isEnabled
    let role: Role

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.strong)
            .padding(.horizontal, 18)
            .frame(height: 32)
            .foregroundStyle(role == .main ? accent.onFill : Theme.ink)
            .background(role == .main ? accent.fill : Theme.panel, in: .rect(cornerRadius: 8))
            .overlay { if role == .quiet { RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line) } }
            .opacity(!isEnabled ? 0.45 : configuration.isPressed ? 0.75 : 1)
    }
}

/// An icon with no frame, for actions that stay out of the way.
struct IconButton: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 15)).frame(width: 34, height: 30).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.dim)
        .help(title)
        .accessibilityLabel(title)
    }
}

extension View {
    /// The rounded frame around tables, lists and canvases.
    func framed() -> some View {
        background(Theme.panel)
            .clipShape(.rect(cornerRadius: Theme.radius))
            .overlay { RoundedRectangle(cornerRadius: Theme.radius).strokeBorder(Theme.line) }
    }
}
