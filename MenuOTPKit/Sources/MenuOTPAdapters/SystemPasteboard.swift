import AppKit
import MenuOTPCore

/// `NSPasteboard.general` as a `ClearablePasteboard` for `ClipboardClearer`.
@MainActor
public final class SystemPasteboard: ClearablePasteboard {
    private let pasteboard: NSPasteboard

    public init() {
        pasteboard = .general
    }

    public var changeCount: Int { pasteboard.changeCount }

    public func write(_ string: String) {
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
    }

    public func clear() {
        pasteboard.clearContents()
    }
}
