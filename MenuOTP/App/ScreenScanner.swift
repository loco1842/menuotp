import AppKit
import MenuOTPAdapters
import MenuOTPCore
import Observation

/// Runs Add → Scan from screen: checks the Screen Recording permission, gets the popover and the
/// Manage window out of the way, lets the user drag a region, captures and decodes it, and returns
/// the review form to open (pre-filled, or empty with the reason). Nil when cancelled or not permitted.
@MainActor
@Observable
final class ScreenScanner {
    @ObservationIgnored private let closePopover: () -> Void
    @ObservationIgnored private let hideManage: () -> Void
    @ObservationIgnored private let showManage: () -> Void

    init(closePopover: @escaping () -> Void, hideManage: @escaping () -> Void, showManage: @escaping () -> Void) {
        self.closePopover = closePopover
        self.hideManage = hideManage
        self.showManage = showManage
    }

    func scan() async -> AccountFormRequest? {
        // Checked before the overlay: the first request shows macOS's own prompt.
        let permitted = await ScreenRegionCapture.hasPermission()
        guard permitted || ScreenRegionCapture.requestPermission() else {
            showPermissionAlert()
            return nil
        }

        closePopover()
        hideManage()
        guard let region = await ScreenRegionPicker.pickRegion() else {
            showManage()
            return nil
        }

        let outcome: Result<AccountDraft, ImportSkipReason>
        do {
            let image = try await ScreenRegionCapture.captureImage(of: region)
            let payloads = try await Task.detached { try QRCodeDecoder.payloads(in: image) }.value
            outcome = ScreenScan.draft(fromPayloads: payloads)
        } catch is ScreenRegionCapture.CaptureError {
            outcome = .failure(.unreadableImage)
        } catch {
            // ScreenCaptureKit throws when the permission is missing or was revoked.
            showManage()
            showPermissionAlert()
            return nil
        }

        // The sheet must be set only once the Manage window is back on screen.
        showManage()
        switch outcome {
        case .success(let draft):
            return AccountFormRequest(draft: draft)
        case .failure(.unreadableImage):
            return AccountFormRequest(notice: "The selected area couldn’t be captured. "
                + "Try Scan from screen again, or enter the Account below.")
        case .failure(let reason):
            return AccountFormRequest(notice: "Nothing to add from the selected area: "
                + (reason.errorDescription ?? "")
                + " Try Scan from screen again with the whole QR code inside the selection, or enter the Account below.")
        }
    }

    private func showPermissionAlert() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "MenuOTP needs Screen Recording permission to scan a QR code"
        alert.informativeText = "Scan from screen reads the area you select to find the QR code. "
            + "Allow MenuOTP under System Settings ▸ Privacy & Security ▸ Screen & System Audio Recording, "
            + "then quit and reopen MenuOTP. Nothing is recorded or saved; only the selected area is read once."
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(ScreenRegionCapture.systemSettingsURL)
        }
    }
}
