import CoreGraphics
import Foundation
import ImageIO
import MenuOTPCore
import Vision

/// Finds QR codes in an image with Vision and returns their text payloads.
/// Feeds Import from files… (ticket 05) and Scan from screen (ticket 07, via `payloads(in:)`).
public enum QRCodeDecoder {
    public enum DecodeError: Error, Equatable, Sendable {
        /// The file couldn't be read as an image.
        case unreadableImage
    }

    /// Every QR payload in the image file at `url`, in Vision's order. Empty when there's no readable QR.
    public static func payloads(inImageAt url: URL) throws -> [String] {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw DecodeError.unreadableImage }
        return try payloads(in: image)
    }

    /// Every QR payload in `image` (e.g. a captured screen region). Empty when there's no readable QR.
    public static func payloads(in image: CGImage) throws -> [String] {
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        return (request.results ?? []).compactMap(\.payloadStringValue)
    }

    /// Import inputs for the image files at `urls`: one input per QR payload found, or one failed
    /// input (unreadable image / no QR) per file that yields nothing. The source is the file name.
    public static func importInputs(fromImagesAt urls: [URL]) -> [ImportInput] {
        urls.flatMap { url -> [ImportInput] in
            let source = url.lastPathComponent
            let found: [String]
            do {
                found = try payloads(inImageAt: url)
            } catch {
                return [ImportInput(source: source, failure: .unreadableImage)]
            }
            guard !found.isEmpty else { return [ImportInput(source: source, failure: .noQRCode)] }
            return found.map { ImportInput(source: source, payload: $0) }
        }
    }
}
