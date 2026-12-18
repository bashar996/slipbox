import SwiftUI
import SlipboxCore

extension OriginKind {
    /// The SF Symbol for where a slip came from.
    var symbol: String {
        switch self {
        case .phone: "iphone"
        case .voice: "mic"
        case .siri: "waveform"
        case .actionButton: "bolt"
        case .lockScreen: "lock"
        case .controlCenter: "switch.2"
        case .shortcuts: "square.stack.3d.up"
        case .shared: "square.and.arrow.up"
        case .web: "globe"
        case .desktop: "desktopcomputer"
        case .book: "book"
        case .literature: "text.book.closed"
        case .camera: "camera"
        case .other: "note.text"
        }
    }
}

/// The small icon before a slip's origin. VoiceOver reads it as "From Siri" with the origin's words.
struct OriginIcon: View {
    let origin: String
    var size: CGFloat = 13

    var body: some View {
        Image(systemName: OriginKind(label: origin).symbol)
            .font(.system(size: size, weight: .medium))
            .frame(width: size + 6)
            .accessibilityLabel(Text("From \(LocalizedStringResource(stringLiteral: origin))"))
    }
}
