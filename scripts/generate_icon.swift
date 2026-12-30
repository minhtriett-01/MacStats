import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: swift generate_icon.swift <output-icns-path>\n", stderr)
    exit(1)
}

let outputICNS = URL(fileURLWithPath: CommandLine.arguments[1])

func renderIconPNG(pixels: Int) throws -> Data {
    let size = CGFloat(pixels)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: pixels,
        height: pixels,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        throw NSError(domain: "IconGen", code: 1)
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))

    let inset = size * 0.08
    let cardRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let cornerRadius = cardRect.width * 0.225
    let squircle = CGPath(roundedRect: cardRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.02),
        blur: size * 0.045,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.35)
    )
    ctx.addPath(squircle)
    ctx.setFillColor(CGColor(red: 0.07, green: 0.09, blue: 0.14, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    // Deep obsidian-midnight gradient background
    let bgColors = [
        CGColor(red: 0.05, green: 0.07, blue: 0.13, alpha: 1),
        CGColor(red: 0.09, green: 0.13, blue: 0.22, alpha: 1),
        CGColor(red: 0.12, green: 0.09, blue: 0.18, alpha: 1)
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.55, 1.0]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: cardRect.minX, y: cardRect.maxY),
            end: CGPoint(x: cardRect.maxX, y: cardRect.minY),
            options: []
        )
    }

    // Ambient radial glow (cool cyan top-left, warm coral bottom-right)
    let cyanGlow = [
        CGColor(red: 0.14, green: 0.72, blue: 0.96, alpha: 0.34),
        CGColor(red: 0.14, green: 0.72, blue: 0.96, alpha: 0.0)
    ] as CFArray
    if let g1 = CGGradient(colorsSpace: colorSpace, colors: cyanGlow, locations: [0, 1]) {
        ctx.drawRadialGradient(
            g1,
            startCenter: CGPoint(x: size * 0.28, y: size * 0.74),
            startRadius: 0,
            endCenter: CGPoint(x: size * 0.28, y: size * 0.74),
            endRadius: size * 0.52,
            options: []
        )
    }

    let warmGlow = [
        CGColor(red: 0.98, green: 0.42, blue: 0.22, alpha: 0.30),
        CGColor(red: 0.98, green: 0.42, blue: 0.22, alpha: 0.0)
    ] as CFArray
    if let g2 = CGGradient(colorsSpace: colorSpace, colors: warmGlow, locations: [0, 1]) {
        ctx.drawRadialGradient(
            g2,
            startCenter: CGPoint(x: size * 0.76, y: size * 0.26),
            startRadius: 0,
            endCenter: CGPoint(x: size * 0.76, y: size * 0.26),
            endRadius: size * 0.48,
            options: []
        )
    }

    // Circular gauge track
    let center = CGPoint(x: size * 0.5, y: size * 0.5)
    let radius = size * 0.29
    let strokeW = max(1.0, size * 0.052)

    ctx.setLineCap(.round)
    ctx.setLineWidth(strokeW)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.12))
    ctx.addArc(center: center, radius: radius, startAngle: .pi * 1.22, endAngle: -.pi * 0.22, clockwise: true)
    ctx.strokePath()

    // Gradient gauge arc
    ctx.saveGState()
    let arcPath = CGMutablePath()
    arcPath.addArc(center: center, radius: radius, startAngle: .pi * 1.22, endAngle: -.pi * 0.04, clockwise: true)
    let strokedArc = arcPath.copy(strokingWithWidth: strokeW, lineCap: .round, lineJoin: .round, miterLimit: 10)
    ctx.addPath(strokedArc)
    ctx.clip()

    let arcColors = [
        CGColor(red: 0.16, green: 0.78, blue: 0.98, alpha: 1),
        CGColor(red: 0.20, green: 0.86, blue: 0.62, alpha: 1),
        CGColor(red: 0.98, green: 0.70, blue: 0.18, alpha: 1),
        CGColor(red: 0.98, green: 0.36, blue: 0.22, alpha: 1)
    ] as CFArray
    if let arcGrad = CGGradient(colorsSpace: colorSpace, colors: arcColors, locations: [0.0, 0.35, 0.70, 1.0]) {
        ctx.drawLinearGradient(
            arcGrad,
            start: CGPoint(x: center.x - radius, y: center.y),
            end: CGPoint(x: center.x + radius, y: center.y),
            options: []
        )
    }
    ctx.restoreGState()

    // Luminous pulse heartbeat wave inside gauge
    let wave = CGMutablePath()
    wave.move(to: CGPoint(x: size * 0.25, y: size * 0.50))
    wave.addLine(to: CGPoint(x: size * 0.36, y: size * 0.50))
    wave.addLine(to: CGPoint(x: size * 0.415, y: size * 0.38))
    wave.addLine(to: CGPoint(x: size * 0.495, y: size * 0.67))
    wave.addLine(to: CGPoint(x: size * 0.575, y: size * 0.34))
    wave.addLine(to: CGPoint(x: size * 0.625, y: size * 0.50))
    wave.addLine(to: CGPoint(x: size * 0.75, y: size * 0.50))

    ctx.saveGState()
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.setLineWidth(max(1.0, size * 0.044))
    ctx.setShadow(offset: .zero, blur: size * 0.03, color: CGColor(red: 0.28, green: 0.88, blue: 0.98, alpha: 0.85))
    ctx.addPath(wave)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.96))
    ctx.strokePath()
    ctx.restoreGState()

    // Subtle top specular glass sheen
    let sheenRect = CGRect(x: cardRect.minX, y: cardRect.midY, width: cardRect.width, height: cardRect.height * 0.52)
    let sheenColors = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.14),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
    ] as CFArray
    if let sg = CGGradient(colorsSpace: colorSpace, colors: sheenColors, locations: [0, 1]) {
        ctx.drawLinearGradient(
            sg,
            start: CGPoint(x: sheenRect.midX, y: sheenRect.maxY),
            end: CGPoint(x: sheenRect.midX, y: sheenRect.minY),
            options: []
        )
    }

    ctx.restoreGState()

    // Crisp outer glass rim
    ctx.addPath(squircle)
    ctx.setLineWidth(max(0.75, size * 0.008))
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.22))
    ctx.strokePath()

    guard let cgImage = ctx.makeImage() else {
        throw NSError(domain: "IconGen", code: 2)
    }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    guard let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 3)
    }
    return png
}

func appendUInt32BE(_ value: UInt32, to data: inout Data) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

let chunks: [(String, Int)] = [
    ("icp4", 16),
    ("ic11", 32),
    ("icp5", 32),
    ("ic12", 64),
    ("icp6", 64),
    ("ic07", 128),
    ("ic13", 256),
    ("ic08", 256),
    ("ic14", 512),
    ("ic09", 512),
    ("ic10", 1024)
]

var pngCache: [Int: Data] = [:]
var body = Data()
for (osType, px) in chunks {
    let pngData: Data
    if let cached = pngCache[px] {
        pngData = cached
    } else {
        let rendered = try renderIconPNG(pixels: px)
        pngCache[px] = rendered
        pngData = rendered
    }
    precondition(osType.utf8.count == 4)
    body.append(contentsOf: osType.utf8)
    appendUInt32BE(UInt32(8 + pngData.count), to: &body)
    body.append(pngData)
}

var icnsData = Data()
icnsData.append(contentsOf: "icns".utf8)
appendUInt32BE(UInt32(8 + body.count), to: &icnsData)
icnsData.append(body)

try FileManager.default.createDirectory(
    at: outputICNS.deletingLastPathComponent(),
    withIntermediateDirectories: true
)
try icnsData.write(to: outputICNS)
print("Generated icon: \(outputICNS.path) (\(icnsData.count) bytes)")
