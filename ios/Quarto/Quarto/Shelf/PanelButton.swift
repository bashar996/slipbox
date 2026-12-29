import SwiftUI

/// A button on an open panel: a white pill, or the app's second colour. At least 52 pt high.
struct PanelButton: View {
    let title: Text
    var symbol: String?
    let primary: Bool
    /// The text on the white pill, and the fill of the other kind.
    var tint = ShelfColor.slipboxSecond
    var fill = ShelfColor.slipboxSecond
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if let symbol {
                    Label { title } icon: { Image(systemName: symbol).imageScale(.medium) }
                        .padding(.leading, 18)
                        .padding(.trailing, 22)
                } else {
                    title.padding(.horizontal, 24)
                }
            }
            .shelfText(weight: 600, size: 18, style: .body)
            .foregroundStyle(primary ? tint : .white)
            .frame(minHeight: 52)
            .background(primary ? Color.white : fill, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}
