import AppKit

/// The drag-to-select overlay of Scan from screen: one dimmed, borderless window per screen.
/// Drag a rectangle to select; Esc (or a click without a drag) cancels.
@MainActor
final class ScreenRegionPicker {
    private var windows: [NSWindow] = []
    private var continuation: CheckedContinuation<CGRect?, Never>?

    /// The selected region in global Quartz coordinates (points, top-left origin of the main display),
    /// or nil when cancelled. A selection never spans displays.
    static func pickRegion() async -> CGRect? {
        let picker = ScreenRegionPicker()
        return await withCheckedContinuation { continuation in
            picker.continuation = continuation
            picker.present()
        }
    }

    private func present() {
        let mouse = NSEvent.mouseLocation
        for screen in NSScreen.screens {
            let window = OverlayWindow(screen: screen)
            let view = SelectionView(frame: CGRect(origin: .zero, size: screen.frame.size))
            view.onFinish = { [self, weak window] selection in
                guard let selection, let window else { return self.finish(nil) }
                self.finish(Self.quartzRect(fromScreenRect: window.convertToScreen(selection)))
            }
            window.contentView = view
            windows.append(window)
            window.orderFrontRegardless()
            if screen.frame.contains(mouse) {
                window.makeKey()
                window.makeFirstResponder(view)
            }
        }
        NSApp.activate(ignoringOtherApps: true)
        if windows.allSatisfy({ !$0.isKeyWindow }), let first = windows.first {
            first.makeKey()
            first.makeFirstResponder(first.contentView)
        }
    }

    private func finish(_ rect: CGRect?) {
        for window in windows {
            (window.contentView as? SelectionView)?.onFinish = nil   // breaks the view → picker cycle
            window.orderOut(nil)
        }
        windows.removeAll()
        continuation?.resume(returning: rect)
        continuation = nil
    }

    /// AppKit's global coordinates have a bottom-left origin; Quartz/ScreenCaptureKit use top-left.
    private static func quartzRect(fromScreenRect rect: CGRect) -> CGRect {
        let mainHeight = NSScreen.screens.first?.frame.height ?? 0
        return CGRect(x: rect.minX, y: mainHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}

/// A borderless window that can still become key, so it receives Esc.
private final class OverlayWindow: NSWindow {
    init(screen: NSScreen) {
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        setFrame(screen.frame, display: false)
        level = .screenSaver
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    }

    override var canBecomeKey: Bool { true }
}

/// Dims the screen, shows the dragged rectangle undimmed, and reports it (or nil on cancel).
private final class SelectionView: NSView {
    /// Drags smaller than this (in points) count as a click, i.e. a cancel.
    private static let minimumSide: CGFloat = 8

    var onFinish: ((CGRect?) -> Void)?
    private var start: CGPoint?
    private var selection: CGRect?

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.3).setFill()
        bounds.fill()
        guard let selection else { return }
        NSColor.clear.setFill()
        selection.fill(using: .copy)
        NSColor.white.setStroke()
        let outline = NSBezierPath(rect: selection.insetBy(dx: 0.5, dy: 0.5))
        outline.lineWidth = 1
        outline.stroke()
    }

    override func mouseDown(with event: NSEvent) {
        start = clamped(convert(event.locationInWindow, from: nil))
        selection = nil
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start else { return }
        let point = clamped(convert(event.locationInWindow, from: nil))
        selection = CGRect(x: min(start.x, point.x), y: min(start.y, point.y),
                           width: abs(point.x - start.x), height: abs(point.y - start.y))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard let selection, selection.width >= Self.minimumSide, selection.height >= Self.minimumSide else {
            return finish(nil)
        }
        finish(selection)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { finish(nil) } else { super.keyDown(with: event) }   // 53 = Esc
    }

    override func cancelOperation(_ sender: Any?) {
        finish(nil)
    }

    private func finish(_ rect: CGRect?) {
        let onFinish = self.onFinish
        self.onFinish = nil
        onFinish?(rect)
    }

    private func clamped(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(max(point.x, bounds.minX), bounds.maxX), y: min(max(point.y, bounds.minY), bounds.maxY))
    }
}
