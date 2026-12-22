import SwiftUI

/// A text file, or a script result that is a single value.
struct SimpleValueView: View {
    let value: Cell

    var body: some View {
        ScrollView {
            Text(value.text).font(Theme.code).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .topLeading).padding(16)
        }
    }
}
