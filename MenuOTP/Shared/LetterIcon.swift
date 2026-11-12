import MenuOTPCore
import SwiftUI

/// A coloured rounded square with the first letter of the main line. Generated locally, never fetched (ADR-0002).
struct LetterIcon: View {
    let account: Account
    var size: CGFloat = 22

    private static let tints: [Color] = [.blue, .purple, .pink, .orange, .teal, .green, .indigo, .red, .mint, .brown]

    var body: some View {
        let title = account.mainLine
        Text(title.first.map { String($0).uppercased() } ?? "?")
            .font(.system(size: size * 0.45, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Self.tint(for: title).gradient, in: RoundedRectangle(cornerRadius: size * 0.28))
            .accessibilityHidden(true)
    }

    /// FNV-1a over the title, so the colour is stable across launches (unlike `hashValue`).
    private static func tint(for title: String) -> Color {
        var hash: UInt32 = 2_166_136_261
        for scalar in title.lowercased().unicodeScalars {
            hash = (hash ^ scalar.value) &* 16_777_619
        }
        return tints[Int(hash % UInt32(tints.count))]
    }
}
