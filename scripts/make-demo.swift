// Assembles the README demo from the frames MenuOTP's demo mode captures (DemoMode.swift):
// `swift scripts/make-demo.swift <frames folder> <output folder>` writes demo.mp4
// (1600×1000, 30 fps) and demo.gif (smaller, holds as single frames). Run through
// scripts/make-demo.sh. Adapted from textier's.
import AppKit
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

let frames = URL(fileURLWithPath: CommandLine.arguments[1])
let output = URL(fileURLWithPath: CommandLine.arguments[2])

let width = 1600, height = 1000
let fps = 30
/// How long one shot fades into the next.
let fade = 0.4

// MARK: The script

enum Layout {
    /// The title or end card.
    case card(title: String, tagline: String, footer: String)
    /// A popover frame on the right, under a stand-in menu bar, the caption left.
    case popover(String)
    /// A window frame under the caption.
    case window(String)
}

struct Shot {
    var layout: Layout
    var caption = ""
    var detail = ""
    var seconds: Double
}

let filter = "Find an Account by Issuer, Label or Display Name. Return copies the first."
let shots = [
    Shot(layout: .card(title: "MenuOTP", tagline: "Your 2FA Codes, one click from the menu bar.",
                       footer: "Opens from any app. Secrets stay in your Keychain."), seconds: 2.6),
    Shot(layout: .popover("popover-1-all"), caption: "Every Code, one click away",
         detail: "Click an Account or press ⌘1–⌘9 to copy its Code. The clipboard clears itself.", seconds: 3.0),
    Shot(layout: .popover("popover-2-folder"), caption: "Folders",
         detail: "Keep Work, Personal and Testing apart. Switch with one click.", seconds: 2.6),
    Shot(layout: .popover("popover-3-filter-1"), caption: "Type to filter", detail: filter, seconds: 0.7),
    Shot(layout: .popover("popover-3-filter-2"), caption: "Type to filter", detail: filter, seconds: 0.7),
    Shot(layout: .popover("popover-3-filter-3"), caption: "Type to filter", detail: filter, seconds: 2.2),
    Shot(layout: .window("manage-1-accounts"), caption: "Manage every Account",
         detail: "Folders, drag and drop, and a Secret shown only after Touch ID.", seconds: 3.0),
    Shot(layout: .window("manage-2-quickcode"), caption: "Quick Code",
         detail: "Paste a Secret or an otpauth:// link for a Code, with nothing saved.", seconds: 2.8),
    Shot(layout: .window("manage-3-settings"), caption: "Backups that stay yours",
         detail: "Encrypted Backups, a password-protected export, no network but the update check.", seconds: 3.0),
    Shot(layout: .card(title: "MenuOTP", tagline: "Native · Private · Open source",
                       footer: "github.com/loco1842/menuotp"), seconds: 3.2),
]

// MARK: Drawing

let background = [CGColor(srgbRed: 0x3a / 255, green: 0x2c / 255, blue: 0x12 / 255, alpha: 1),
                  CGColor(srgbRed: 0x10 / 255, green: 0x0f / 255, blue: 0x0d / 255, alpha: 1)]
let white = CGColor(gray: 1, alpha: 1)
let dim = CGColor(gray: 1, alpha: 0.62)
let accent = CGColor(srgbRed: 0xf5 / 255, green: 0xc8 / 255, blue: 0x4b / 255, alpha: 1)

func load(_ name: String) -> CGImage {
    let url = frames.appendingPathComponent(name + ".png")
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { fatalError("No frame \(url.path)") }
    return image
}

func makeContext(_ w: Int, _ h: Int) -> CGContext {
    CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
              space: CGColorSpace(name: CGColorSpace.sRGB)!,
              bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
}

/// A line of text; `x` is its left edge, or its center when `centered`. y is the baseline, from the top.
func text(_ string: String, in ctx: CGContext, x: CGFloat, y: CGFloat, size: CGFloat,
          weight: NSFont.Weight = .regular, color: CGColor = white, centered: Bool = false, mono: Bool = false) {
    let font = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight)
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: [
        .font: font, .foregroundColor: NSColor(cgColor: color)!,
    ]))
    let lineWidth = CTLineGetTypographicBounds(line, nil, nil, nil)
    ctx.saveGState()
    ctx.textPosition = CGPoint(x: centered ? x - lineWidth / 2 : x, y: CGFloat(height) - y)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

/// Words wrapped to `maxWidth`, one baseline every `leading`.
func paragraph(_ string: String, in ctx: CGContext, x: CGFloat, y: CGFloat, size: CGFloat, maxWidth: CGFloat,
               leading: CGFloat, color: CGColor) {
    let font = NSFont.systemFont(ofSize: size)
    var lines: [String] = [], current = ""
    for word in string.split(separator: " ") {
        let candidate = current.isEmpty ? String(word) : current + " " + word
        if (candidate as NSString).size(withAttributes: [.font: font]).width > maxWidth, !current.isEmpty {
            lines.append(current)
            current = String(word)
        } else {
            current = candidate
        }
    }
    lines.append(current)
    for (index, line) in lines.enumerated() {
        text(line, in: ctx, x: x, y: y + CGFloat(index) * leading, size: size, color: color)
    }
}

func fillBackground(_ ctx: CGContext) {
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: background as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: height), end: CGPoint(x: width, y: 0), options: [])
    // A soft glow behind the content.
    let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                          colors: [CGColor(srgbRed: 0.96, green: 0.78, blue: 0.29, alpha: 0.16), CGColor(srgbRed: 0.96, green: 0.78, blue: 0.29, alpha: 0)] as CFArray,
                          locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: width / 2, y: height / 2), startRadius: 0,
                           endCenter: CGPoint(x: width / 2, y: height / 2), endRadius: 760, options: [])
}

/// `image` in `rect` (from the top), with a drop shadow.
func drawShadowed(_ image: CGImage, in rect: CGRect, _ ctx: CGContext) {
    let flipped = CGRect(x: rect.minX, y: CGFloat(height) - rect.maxY, width: rect.width, height: rect.height)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 50, color: CGColor(gray: 0, alpha: 0.55))
    ctx.interpolationQuality = .high
    ctx.draw(image, in: flipped)
    ctx.restoreGState()
}

/// Keycaps for a shortcut, centered on x.
func keycaps(_ keys: [String], in ctx: CGContext, centerX: CGFloat, y: CGFloat) {
    let size: CGFloat = 46, gap: CGFloat = 12
    let total = CGFloat(keys.count) * size + CGFloat(keys.count - 1) * gap
    for (index, key) in keys.enumerated() {
        let x = centerX - total / 2 + CGFloat(index) * (size + gap)
        let rect = CGRect(x: x, y: CGFloat(height) - y - size, width: size, height: size)
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.1))
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 10, cornerHeight: 10, transform: nil))
        ctx.fillPath()
        ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.25))
        ctx.setLineWidth(1.5)
        ctx.addPath(CGPath(roundedRect: rect.insetBy(dx: 0.75, dy: 0.75), cornerWidth: 10, cornerHeight: 10, transform: nil))
        ctx.strokePath()
        text(key, in: ctx, x: x + size / 2, y: y + 32, size: 24, weight: .medium, centered: true)
    }
}

/// MenuOTP's mark: the menu bar's countdown ring (CountdownIcon), `fraction` of it left, centered on
/// `center` (from the top).
func ring(in ctx: CGContext, center: CGPoint, radius: CGFloat, lineWidth: CGFloat, fraction: CGFloat, seconds: String?) {
    let c = CGPoint(x: center.x, y: CGFloat(height) - center.y)
    ctx.setLineWidth(lineWidth)
    ctx.setLineCap(.round)
    ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.18))
    ctx.addArc(center: c, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()
    ctx.setStrokeColor(accent)
    ctx.addArc(center: c, radius: radius, startAngle: .pi / 2, endAngle: .pi / 2 - .pi * 2 * fraction, clockwise: true)
    ctx.strokePath()
    if let seconds {
        text(seconds, in: ctx, x: center.x, y: center.y + radius * 0.36, size: radius, weight: .semibold, centered: true, mono: true)
    }
}

func render(_ shot: Shot) -> CGImage {
    let ctx = makeContext(width, height)
    fillBackground(ctx)
    switch shot.layout {
    case let .card(title, tagline, footer):
        ring(in: ctx, center: CGPoint(x: CGFloat(width) / 2, y: 290), radius: 82, lineWidth: 16, fraction: 0.7, seconds: "21")
        text(title, in: ctx, x: CGFloat(width) / 2, y: 500, size: 92, weight: .bold, centered: true)
        text(tagline, in: ctx, x: CGFloat(width) / 2, y: 580, size: 38, weight: .semibold, color: accent, centered: true)
        if footer.hasPrefix("github") {
            text(footer, in: ctx, x: CGFloat(width) / 2, y: 680, size: 30, weight: .medium, color: dim, centered: true, mono: true)
        } else {
            keycaps(["⌥", "⌘", "T"], in: ctx, centerX: CGFloat(width) / 2, y: 625)
            text(footer, in: ctx, x: CGFloat(width) / 2, y: 755, size: 28, color: dim, centered: true)
        }
    case let .popover(name):
        // A stand-in menu bar with MenuOTP's ring, the popover hanging from it.
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.08))
        ctx.fill(CGRect(x: 0, y: CGFloat(height) - 34, width: CGFloat(width), height: 34))
        let image = load(name)
        let drawHeight: CGFloat = CGFloat(height) - 40
        let drawWidth = drawHeight * CGFloat(image.width) / CGFloat(image.height)
        let rect = CGRect(x: 1180 - drawWidth / 2, y: 22, width: drawWidth, height: drawHeight)
        ctx.draw(image, in: CGRect(x: rect.minX, y: CGFloat(height) - rect.maxY, width: rect.width, height: rect.height))
        let highlight = CGRect(x: 1180 - 20, y: CGFloat(height) - 31, width: 40, height: 28)
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.2))
        ctx.addPath(CGPath(roundedRect: highlight, cornerWidth: 7, cornerHeight: 7, transform: nil))
        ctx.fillPath()
        ring(in: ctx, center: CGPoint(x: 1180, y: 17), radius: 9, lineWidth: 2.5, fraction: 0.7, seconds: nil)
        text(shot.caption, in: ctx, x: 110, y: 430, size: 56, weight: .bold)
        paragraph(shot.detail, in: ctx, x: 112, y: 500, size: 28, maxWidth: 640, leading: 40, color: dim)
    case let .window(name):
        let image = load(name)
        text(shot.caption, in: ctx, x: CGFloat(width) / 2, y: 88, size: 50, weight: .bold, centered: true)
        text(shot.detail, in: ctx, x: CGFloat(width) / 2, y: 136, size: 26, color: dim, centered: true)
        let maxW: CGFloat = 1420, maxH: CGFloat = 810
        let scale = min(maxW / CGFloat(image.width), maxH / CGFloat(image.height))
        let w = CGFloat(image.width) * scale, h = CGFloat(image.height) * scale
        drawShadowed(image, in: CGRect(x: (CGFloat(width) - w) / 2, y: 172, width: w, height: h), ctx)
    }
    return ctx.makeImage()!
}

/// `a` faded into `b` by `t` (0…1).
func blend(_ a: CGImage, _ b: CGImage, _ t: CGFloat, width w: Int, height h: Int) -> CGImage {
    let ctx = makeContext(w, h)
    ctx.interpolationQuality = .high
    ctx.draw(a, in: CGRect(x: 0, y: 0, width: w, height: h))
    ctx.setAlpha(t)
    ctx.draw(b, in: CGRect(x: 0, y: 0, width: w, height: h))
    return ctx.makeImage()!
}

func scaled(_ image: CGImage, width w: Int, height h: Int) -> CGImage {
    let ctx = makeContext(w, h)
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    return ctx.makeImage()!
}

/// A smooth start and stop for the fades.
func ease(_ t: Double) -> CGFloat { CGFloat(t * t * (3 - 2 * t)) }

// MARK: Writing

let rendered = shots.map(render)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

// The MP4: each shot held, then faded into the next.
func writeMovie() throws {
    let url = output.appendingPathComponent("demo.mp4")
    try? FileManager.default.removeItem(at: url)
    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 4_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
    ])
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: width,
        kCVPixelBufferHeightKey as String: height,
    ])
    writer.add(input)
    writer.startWriting()
    writer.startSession(atSourceTime: .zero)
    var frame: Int64 = 0
    func append(_ image: CGImage) {
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &buffer)
        let pixels = buffer!
        CVPixelBufferLockBaseAddress(pixels, [])
        let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pixels), width: width, height: height, bitsPerComponent: 8,
                            bytesPerRow: CVPixelBufferGetBytesPerRow(pixels), space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        CVPixelBufferUnlockBaseAddress(pixels, [])
        while !input.isReadyForMoreMediaData { usleep(1000) }
        adaptor.append(pixels, withPresentationTime: CMTime(value: frame, timescale: CMTimeScale(fps)))
        frame += 1
    }
    for (index, shot) in shots.enumerated() {
        let isLast = index == shots.count - 1
        let hold = Int((shot.seconds - (isLast ? 0 : fade)) * Double(fps))
        for _ in 0..<hold { append(rendered[index]) }
        guard !isLast else { break }
        let steps = Int(fade * Double(fps))
        for step in 1...steps {
            append(blend(rendered[index], rendered[index + 1], ease(Double(step) / Double(steps + 1)), width: width, height: height))
        }
    }
    input.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    if writer.status != .completed { throw writer.error ?? CocoaError(.fileWriteUnknown) }
    print("Wrote \(url.path): \(frame) frames")
}

// The GIF: smaller, each hold one frame with a long delay, and a short fade.
func writeGIF() throws {
    let gifWidth = 1200, gifHeight = 750, fadeSteps = 3
    let url = output.appendingPathComponent("demo.gif")
    var images: [(CGImage, Double)] = []
    let small = rendered.map { scaled($0, width: gifWidth, height: gifHeight) }
    for (index, shot) in shots.enumerated() {
        let isLast = index == shots.count - 1
        images.append((small[index], shot.seconds - (isLast ? 0 : fade)))
        guard !isLast else { break }
        for step in 1...fadeSteps {
            images.append((blend(small[index], small[index + 1], ease(Double(step) / Double(fadeSteps + 1)),
                                 width: gifWidth, height: gifHeight), fade / Double(fadeSteps)))
        }
    }
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, images.count, nil)!
    CGImageDestinationSetProperties(destination, [
        kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0],
    ] as CFDictionary)
    for (image, delay) in images {
        CGImageDestinationAddImage(destination, image, [
            kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay, kCGImagePropertyGIFUnclampedDelayTime: delay],
        ] as CFDictionary)
    }
    guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
    print("Wrote \(url.path): \(images.count) frames")
}

try writeMovie()
try writeGIF()
