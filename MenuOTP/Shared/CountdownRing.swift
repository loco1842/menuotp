import SwiftUI

/// A ring that empties over a Period and turns red in the last 5 seconds.
struct CountdownRing: View {
    let secondsRemaining: Int
    let period: Int
    var size: CGFloat = 18

    var body: some View {
        let urgent = secondsRemaining <= 5
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 2.5)
            Circle()
                .trim(from: 0, to: Double(secondsRemaining) / Double(period))
                .stroke(urgent ? Color.red : Color.accentColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.3), value: secondsRemaining)
            if size >= 22 {
                Text("\(secondsRemaining)")
                    .font(.system(size: size * 0.38, weight: .medium).monospacedDigit())
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("\(secondsRemaining) seconds remaining")
    }
}
