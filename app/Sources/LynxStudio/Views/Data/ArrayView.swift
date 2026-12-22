import SwiftUI

struct ArrayView: View {
    let array: ArrayData
    @Environment(\.accent) private var accent

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(array.items.enumerated()), id: \.offset) { index, item in row(index, item) }
            }
        }
    }

    private func row(_ index: Int, _ item: TableData.Row) -> some View {
        let isMarked = item.change.isMarked
        return HStack(spacing: 14) {
            Text("\(index)").foregroundStyle(Theme.dim).frame(width: 44, alignment: .trailing)
            ForEach(Array(item.cells.enumerated()), id: \.offset) { _, cell in
                if let old = cell.old { Text(old).strikethrough().foregroundStyle(Theme.dim) }
                Text(cell.text).strikethrough(item.change == .removed).foregroundStyle(isMarked ? accent.mark : Theme.ink)
            }
            Spacer()
        }
        .lineLimit(1)
        .monospacedDigit()
        .frame(height: TableView.rowHeight)
        .background(isMarked ? accent.soft : index.isMultiple(of: 2) ? Theme.panel : Theme.stripe)
    }
}
