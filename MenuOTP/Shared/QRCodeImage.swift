import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

/// A QR code for `payload`, drawn locally with CoreImage (nothing is fetched, ADR-0002).
struct QRCodeImage: View {
    let payload: String
    var size: CGFloat = 220

    var body: some View {
        if let image = Self.makeImage(payload) {
            Image(nsImage: image)
                .interpolation(.none)
                .resizable()
                .frame(width: size, height: size)
                .accessibilityLabel("QR code")
        } else {
            Text("Couldn’t make the QR code.").foregroundStyle(.secondary)
        }
    }

    private static func makeImage(_ payload: String) -> NSImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(payload.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        // Scale the tiny module grid up so it stays crisp; .interpolation(.none) does the rest.
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cgImage = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        return NSImage(cgImage: cgImage, size: NSSize(width: scaled.extent.width, height: scaled.extent.height))
    }
}
