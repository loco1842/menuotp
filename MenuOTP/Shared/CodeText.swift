import MenuOTPCore
import SwiftUI

/// A Code grouped for reading (`123 456`), red in the last 5 seconds of its Period.
struct CodeText: View {
    let code: Code
    var size: CGFloat = 18

    var body: some View {
        Text(code.grouped)
            .font(.system(size: size, weight: .semibold, design: .monospaced))
            .foregroundStyle(code.isExpiringSoon ? Color.red : Color.primary)
            .contentTransition(.numericText())
    }
}
