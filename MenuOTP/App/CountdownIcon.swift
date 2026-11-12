import AppKit

/// The menubar icon: a ring that empties over the shared Period, like the popover header's ring.
/// It's a template image, so macOS tints it for light and dark menu bars. It never shows a Code.
enum CountdownIcon {
    private static let size = NSSize(width: 18, height: 18)
    private static let lineWidth: CGFloat = 2.2

    static func image(secondsRemaining: Int, period: Int) -> NSImage {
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
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "MenuOTP, \(secondsRemaining) seconds left"
        return image
    }
}
