import AppKit
import SwiftUI

/// A native table. Clicking a column's title shows its details.
struct TableView: NSViewRepresentable {
    static let rowHeight: CGFloat = 30
    static let headerHeight: CGFloat = 32
    static let minColumnWidth: CGFloat = 80

    let table: TableData
    @Binding var selection: String?

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    func makeNSView(context: Context) -> NSScrollView {
        let view = NSTableView()
        view.style = .plain
        view.rowHeight = Self.rowHeight
        view.intercellSpacing = .zero
        view.backgroundColor = NSColor(Theme.panel)
        view.selectionHighlightStyle = .none
        view.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        view.allowsColumnReordering = false
        view.headerView?.frame.size.height = Self.headerHeight
        view.dataSource = context.coordinator
        view.delegate = context.coordinator

        let scroll = NSScrollView()
        scroll.documentView = view
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        scroll.drawsBackground = false
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? NSTableView else { return }
        context.coordinator.update(view, table: table, selected: selection, accent: context.environment.accent)
    }

    @MainActor final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate {
        private let selection: Binding<String?>
        private var table: TableData?
        private var accent = Accent.viewing

        init(selection: Binding<String?>) { self.selection = selection }

        func update(_ view: NSTableView, table: TableData, selected: String?, accent: Accent) {
            let hasNewColumns = self.table?.columns.map(\.name) != table.columns.map(\.name)
            let hasNewContent = self.table != table || self.accent != accent
            self.table = table
            self.accent = accent
            if hasNewColumns { rebuildColumns(of: view) }
            for (column, tableColumn) in zip(table.columns, view.tableColumns) {
                (tableColumn.headerCell as? HeaderCell)?.look = .init(
                    isSelected: column.name == selected, isNumber: column.isNumber, change: column.change, accent: accent
                )
            }
            view.headerView?.needsDisplay = true
            if hasNewColumns || hasNewContent { view.reloadData() }
        }

        private func rebuildColumns(of view: NSTableView) {
            view.tableColumns.forEach(view.removeTableColumn)
            for (index, column) in (table?.columns ?? []).enumerated() {
                let tableColumn = NSTableColumn(identifier: .init(String(index)))
                tableColumn.headerCell = HeaderCell(textCell: column.name)
                tableColumn.minWidth = TableView.minColumnWidth
                view.addTableColumn(tableColumn)
            }
            view.sizeToFit()
        }

        func numberOfRows(in view: NSTableView) -> Int { table?.rows.count ?? 0 }

        func tableView(_ view: NSTableView, didClick tableColumn: NSTableColumn) {
            guard let table, let index = view.tableColumns.firstIndex(of: tableColumn) else { return }
            let name = table.columns[index].name
            selection.wrappedValue = selection.wrappedValue == name ? nil : name
        }

        func tableView(_ view: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
            guard let table else { return nil }
            let isPainted = [.added, .removed].contains(table.rows[row].change)
            let color = isPainted ? accent.soft : row.isMultiple(of: 2) ? Theme.panel : Theme.stripe
            return RowView(color: NSColor(color))
        }

        func tableView(_ view: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            guard let table, let tableColumn, let index = view.tableColumns.firstIndex(of: tableColumn) else { return nil }
            let cell = view.makeView(withIdentifier: CellView.identifier, owner: nil) as? CellView ?? CellView()
            let column = table.columns[index]
            let change = column.change == .same ? table.rows[row].change : column.change
            cell.show(table.rows[row].cells[index], change: change, alignRight: column.isNumber, accent: accent)
            return cell
        }
    }
}

private extension TableData.Column {
    var isNumber: Bool { type == "Number" }
}

private final class RowView: NSTableRowView {
    private let color: NSColor
    init(color: NSColor) {
        self.color = color
        super.init(frame: .zero)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func drawBackground(in dirtyRect: NSRect) {
        color.setFill()
        bounds.fill()
    }
}

private final class HeaderCell: NSTableHeaderCell {
    struct Look {
        let isSelected: Bool
        let isNumber: Bool
        let change: Change
        let accent: Accent
    }
    var look: Look?

    /// AppKit copies cells byte by byte, which would free `look` twice.
    override func copy(with zone: NSZone? = nil) -> Any {
        let copy = HeaderCell(textCell: stringValue)
        copy.look = look
        return copy
    }

    override func draw(withFrame frame: NSRect, in view: NSView) {
        guard let look else { return }
        NSColor(look.isSelected ? look.accent.fill : look.change.isMarked ? look.accent.soft : Theme.panel).setFill()
        frame.fill()
        NSColor(Theme.line).setFill()
        NSRect(x: frame.minX, y: frame.maxY - 1, width: frame.width, height: 1).fill()
        NSRect(x: frame.maxX - 1, y: frame.minY, width: 1, height: frame.height).fill()

        let color = look.isSelected ? look.accent.onFill : look.change.isMarked ? look.accent.mark : Theme.dim
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = look.isNumber ? .right : .left
        paragraph.lineBreakMode = .byTruncatingTail
        var attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: NSColor(color), .paragraphStyle: paragraph,
        ]
        if look.change == .removed { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        let height = stringValue.size(withAttributes: attributes).height
        let area = NSRect(x: frame.minX + CellView.padding, y: frame.midY - height / 2, width: frame.width - 2 * CellView.padding, height: height)
        stringValue.draw(in: area, withAttributes: attributes)
    }
}

private final class CellView: NSView {
    static let identifier = NSUserInterfaceItemIdentifier("cell")
    static let padding: CGFloat = 14

    private let label = NSTextField(labelWithString: "")

    init() {
        super.init(frame: .zero)
        identifier = Self.identifier
        label.lineBreakMode = .byTruncatingTail
        label.allowsExpansionToolTips = true
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.padding),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.padding),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func show(_ cell: Cell, change: Change, alignRight: Bool, accent: Accent) {
        let isEdited = cell.old != nil
        let color = NSColor(change == .removed || change == .added || isEdited ? accent.mark : Theme.ink)
        let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        let struck: [NSAttributedString.Key: Any] = [.strikethroughStyle: NSUnderlineStyle.single.rawValue]

        let content = NSMutableAttributedString()
        if let old = cell.old { content.append(.init(string: old, attributes: struck)); content.append(.init(string: "  ")) }
        content.append(value(cell))
        let whole = NSRange(location: 0, length: content.length)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignRight ? .right : .left
        paragraph.lineBreakMode = .byTruncatingTail
        content.addAttributes([.font: font, .foregroundColor: color, .paragraphStyle: paragraph], range: whole)
        if let old = cell.old { content.addAttribute(.foregroundColor, value: NSColor(Theme.dim), range: NSRange(location: 0, length: (old as NSString).length)) }
        if change == .removed { content.addAttributes(struck, range: whole) }
        label.attributedStringValue = content
        label.setAccessibilityLabel(cell.text)
    }

    /// True and false are drawn as a checkbox, an empty cell as nothing.
    private func value(_ cell: Cell) -> NSAttributedString {
        switch cell.type {
        case "Boolean":
            let image = NSImage(systemSymbolName: cell.text == "true" ? "checkmark.square" : "square", accessibilityDescription: cell.text)
            let attachment = NSTextAttachment()
            attachment.image = image
            return NSAttributedString(attachment: attachment)
        case "Void": return NSAttributedString()
        default: return NSAttributedString(string: cell.text)
        }
    }
}
