import AppKit

/// The menubar icon: a ring that empties over the shared Period with the seconds left in the middle,
/// like the popover header's ring. It's a template image, so macOS tints it for light and dark menu
/// bars (which is why it isn't the coloured SwiftUI `CountdownRing`). It never shows a Code.
@MainActor
enum CountdownIcon {
    private static let size = NSSize(width: 20, height: 20)
    private static let lineWidth: CGFloat = 2

    /// One image per (seconds left, Period); there are only `period` distinct states.
    private static var cache: [[Int]: NSImage] = [:]

    static func image(secondsRemaining: Int, period: Int) -> NSImage {
        let key = [secondsRemaining, period]
        if let cached = cache[key] { return cached }
        let image = draw(secondsRemaining: secondsRemaining, period: period)
        cache[key] = image
        return image
    }

    private static func draw(secondsRemaining: Int, period: Int) -> NSImage {
        let fraction = period > 0 ? CGFloat(secondsRemaining) / CGFloat(period) : 0
        let image = NSImage(size: size, flipped: false) { rect in
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let radius = (min(rect.width, rect.height) - lineWidth) / 2 - 0.5

            // Faint full track.
            let track = NSBezierPath()
            track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
            track.lineWidth = lineWidth
            NSColor.black.withAlphaComponent(0.3).setStroke()
            track.stroke()

            // Time left, clockwise from 12 o'clock.
            let arc = NSBezierPath()
            arc.appendArc(withCenter: center, radius: radius,
                          startAngle: 90, endAngle: 90 - 360 * fraction, clockwise: true)
            arc.lineWidth = lineWidth
            arc.lineCapStyle = .round
            NSColor.black.setStroke()
            arc.stroke()

            // Seconds left, centred inside the ring.
            let text = "\(secondsRemaining)" as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: secondsRemaining >= 10 ? 9 : 10, weight: .bold),
                .foregroundColor: NSColor.black,
            ]
            let textSize = text.size(withAttributes: attributes)
            text.draw(at: CGPoint(x: center.x - textSize.width / 2, y: center.y - textSize.height / 2),
                      withAttributes: attributes)
            return true
        }
        image.isTemplate = true
        return image
    }
}
