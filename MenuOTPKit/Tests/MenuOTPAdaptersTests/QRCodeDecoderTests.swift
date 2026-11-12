import Foundation
import Testing
import MenuOTPAdapters
import MenuOTPCore

@Suite("QR decoder")
struct QRCodeDecoderTests {
    /// The fixture was generated once with CoreImage's QR generator and committed (not regenerated at test time).
    @Test func decodesThePayloadOfTheFixtureQRImage() throws {
        let url = try #require(Bundle.module.url(forResource: "otpauth-qr", withExtension: "png", subdirectory: "Fixtures"))

        let payloads = try QRCodeDecoder.payloads(inImageAt: url)

        #expect(payloads == ["otpauth://totp/Example:alice@example.com?secret=JBSWY3DPEHPK3PXP&issuer=Example"])
    }

    @Test func importInputsNameEachFileAndReportFilesThatArentImages() throws {
        let fixture = try #require(Bundle.module.url(forResource: "otpauth-qr", withExtension: "png", subdirectory: "Fixtures"))
        let notAnImage = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).png")
        try Data("not an image".utf8).write(to: notAnImage)
        defer { try? FileManager.default.removeItem(at: notAnImage) }

        let inputs = QRCodeDecoder.importInputs(fromImagesAt: [notAnImage, fixture])

        #expect(inputs == [
            ImportInput(source: notAnImage.lastPathComponent, failure: .unreadableImage),
            ImportInput(source: "otpauth-qr.png",
                        payload: "otpauth://totp/Example:alice@example.com?secret=JBSWY3DPEHPK3PXP&issuer=Example"),
        ])
    }
}
