import CoreGraphics
import Foundation
import ScreenCaptureKit

/// Captures a region of the screen with ScreenCaptureKit for Scan from screen (ticket 07).
/// Needs the Screen Recording permission; never exercised by tests.
public enum ScreenRegionCapture {
    public enum CaptureError: Error, Sendable {
        /// The region doesn't lie on any display.
        case noDisplay
        /// The region is too small to capture.
        case emptyRegion
    }

    /// Whether the app may record the screen, without prompting. `CGPreflightScreenCaptureAccess`
    /// can keep answering false until the app is relaunched after the user grants access, so a
    /// false answer is double-checked with ScreenCaptureKit, which reflects the current grant.
    public static func hasPermission() async -> Bool {
        if CGPreflightScreenCaptureAccess() { return true }
        do {
            _ = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            return true
        } catch {
            return false
        }
    }

    /// Asks for the Screen Recording permission. macOS prompts only the first time;
    /// a previously denied app is not re-prompted and this returns false.
    @discardableResult
    public static func requestPermission() -> Bool { CGRequestScreenCaptureAccess() }

    /// Privacy & Security ▸ Screen Recording in System Settings (an undocumented but widely used deep link).
    public static let systemSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!

    /// Captures `rect`, in global Quartz coordinates (points, top-left origin of the main display),
    /// clipped to the display it starts on. The app's own windows are left out of the image.
    public static func captureImage(of rect: CGRect) async throws -> CGImage {
        guard rect.width >= 1, rect.height >= 1 else { throw CaptureError.emptyRegion }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.frame.contains(rect.origin) })
            ?? content.displays.first(where: { $0.frame.intersects(rect) })
        else { throw CaptureError.noDisplay }
        let region = rect.intersection(display.frame)
        guard region.width >= 1, region.height >= 1 else { throw CaptureError.emptyRegion }

        let pid = ProcessInfo.processInfo.processIdentifier
        let ownWindows = content.windows.filter { $0.owningApplication?.processID == pid }
        let filter = SCContentFilter(display: display, excludingWindows: ownWindows)
        let configuration = SCStreamConfiguration()
        configuration.sourceRect = region.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY)
        let scale = CGFloat(filter.pointPixelScale)
        configuration.width = max(1, Int(region.width * scale))
        configuration.height = max(1, Int(region.height * scale))
        configuration.showsCursor = false
        return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
    }
}
