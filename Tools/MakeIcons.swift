// Single source of the logo. Generates every icon; from the project folder run: swift Tools/MakeIcons.swift
import AppKit

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func gradient(_ colors: [CGColor]) -> CGGradient { CGGradient(colorsSpace: sRGB, colors: colors as CFArray, locations: nil)! }

let white = [color(0xFFFFFF), color(0xD5DEEE)]
let navy = [color(0x17386F), color(0x0A1C42)]

// MARK: Logo (1024 × 1024 canvas, y up)

/// A map pin shaped like an alarm clock.
struct Logo {
    static let center = CGPoint(x: 512, y: 566)
    var domeOffset: CGFloat = 250
    var dialRadius: CGFloat = 158
    var handScale: CGFloat = 0.95
    var handWidth: CGFloat = 32
    var hammerRadius: CGFloat = 34
    var hammerStem: CGFloat = 24

    static let regular = Logo()
    /// 32 pixels and below: wider gaps, thicker strokes.
    static let small = Logo(domeOffset: 262, dialRadius: 160, handScale: 1, handWidth: 48, hammerRadius: 46, hammerStem: 40)
    /// Menu bar: no dial, the hands are cut out of the body.
    static let glyph = Logo(domeOffset: 272, dialRadius: 0, handScale: 1.2, handWidth: 60, hammerRadius: 50, hammerStem: 48)

    private func circle(_ center: CGPoint, _ r: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2), transform: nil)
    }

    private func stroke(_ path: CGPath, _ width: CGFloat) -> CGPath {
        path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 4)
    }

    var pin: CGPath {
        let c = Self.center, r: CGFloat = 222, tip: CGFloat = 188, angle = asin(r / (c.y - tip)), path = CGMutablePath()
        path.addArc(center: c, radius: r, startAngle: -angle, endAngle: .pi + angle, clockwise: false)
        path.addLine(to: CGPoint(x: c.x, y: tip))
        path.closeSubpath()
        return path
    }

    private func dome(_ degrees: CGFloat) -> CGPath {
        let c = Self.center, path = CGMutablePath()
        path.addArc(center: CGPoint(x: c.x, y: c.y + domeOffset), radius: 88, startAngle: 0, endAngle: .pi, clockwise: false)
        path.closeSubpath()
        var turn = CGAffineTransform(translationX: c.x, y: c.y).rotated(by: degrees * .pi / 180).translatedBy(x: -c.x, y: -c.y)
        return path.union(stroke(path, 16)).copy(using: &turn)!
    }

    var bells: CGPath {
        let c = Self.center, stem = CGMutablePath()
        stem.move(to: CGPoint(x: c.x, y: c.y + 200))
        stem.addLine(to: CGPoint(x: c.x, y: c.y + 262))
        return dome(46).union(dome(-46)).union(stroke(stem, hammerStem)).union(circle(CGPoint(x: c.x, y: c.y + 274), hammerRadius))
    }

    var dial: CGPath { circle(Self.center, dialRadius) }

    var hands: CGPath {
        let c = Self.center, path = CGMutablePath()
        path.move(to: CGPoint(x: c.x, y: c.y + 108 * handScale))
        path.addLine(to: c)
        path.addLine(to: CGPoint(x: c.x + 71 * handScale, y: c.y - 38 * handScale))
        return stroke(path, handWidth)
    }
}

// MARK: Drawing

func fill(_ c: CGContext, _ path: CGPath, _ colors: [CGColor], shadow: Bool = false) {
    let box = path.boundingBox
    if shadow {
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -14 * c.ctm.d), blur: 34 * c.ctm.d, color: color(0x020817, 0.55))
        c.addPath(path); c.setFillColor(colors.last!); c.fillPath()
        c.restoreGState()
    }
    c.saveGState()
    c.addPath(path); c.clip()
    c.drawLinearGradient(gradient(colors), start: CGPoint(x: box.midX, y: box.maxY), end: CGPoint(x: box.midX, y: box.minY), options: [])
    c.restoreGState()
}

func drawBackground(_ c: CGContext) {
    let edges: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    c.drawLinearGradient(gradient([color(0x1D3B78), color(0x0C1F48), color(0x060F28)]), start: CGPoint(x: 300, y: 924), end: CGPoint(x: 720, y: 100), options: edges)
    let light = CGPoint(x: 360, y: 900)
    c.drawRadialGradient(gradient([color(0x6FA0FF, 0.28), color(0x6FA0FF, 0)]), startCenter: light, startRadius: 0, endCenter: light, endRadius: 620, options: [])
}

func drawLogo(_ c: CGContext, _ logo: Logo, shadow: Bool) {
    fill(c, logo.bells, white, shadow: shadow)
    fill(c, logo.pin, white, shadow: shadow)
    fill(c, logo.dial, navy)
    fill(c, logo.hands, white)
}

func scaled(_ c: CGContext, _ factor: CGFloat, _ draw: () -> Void) {
    c.saveGState()
    c.translateBy(x: 512, y: 512); c.scaleBy(x: factor, y: factor); c.translateBy(x: -512, y: -531)
    draw()
    c.restoreGState()
}

/// macOS: rounded square with margins.
func drawMacIcon(_ c: CGContext, pixels: Int) {
    let isSmall = pixels <= 32
    let body = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)
    c.saveGState()
    if !isSmall { c.setShadow(offset: CGSize(width: 0, height: -10 * c.ctm.d), blur: 24 * c.ctm.d, color: color(0, 0.35)) }
    c.addPath(body); c.setFillColor(color(0x0A1A3C)); c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.addPath(body); c.clip()
    drawBackground(c)
    scaled(c, isSmall ? 1.08 : 1) { drawLogo(c, isSmall ? .small : .regular, shadow: !isSmall) }
    if !isSmall {
        let rim = CGPath(roundedRect: CGRect(x: 103, y: 103, width: 818, height: 818), cornerWidth: 182, cornerHeight: 182, transform: nil)
        fill(c, rim.copy(strokingWithWidth: 5, lineCap: .butt, lineJoin: .round, miterLimit: 4), [color(0xFFFFFF, 0.42), color(0xFFFFFF, 0.03)])
    }
    c.restoreGState()
}

/// 16 pixels: background aligned to pixels, hands cut out of the body.
func drawTinyIcon(_ c: CGContext) {
    c.saveGState()
    c.addPath(CGPath(roundedRect: CGRect(x: 64, y: 64, width: 896, height: 896), cornerWidth: 200, cornerHeight: 200, transform: nil)); c.clip()
    drawBackground(c)
    scaled(c, 1.16) { fill(c, Logo.glyph.bells.union(Logo.glyph.pin).subtracting(Logo.glyph.hands), [color(0xFFFFFF), color(0xFFFFFF)]) }
    c.restoreGState()
}

/// Single-color glyph; the system supplies the color.
func drawGlyph(_ c: CGContext) {
    scaled(c, 1.38) {
        c.addPath(Logo.glyph.bells.union(Logo.glyph.pin).subtracting(Logo.glyph.hands))
        c.setFillColor(color(0)); c.fillPath()
    }
}

// MARK: Files

func render(_ path: String, width: Int, height: Int? = nil, unit: CGFloat, opaque: Bool = false, _ draw: (CGContext) -> Void) throws {
    let height = height ?? width
    let alpha: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
    let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB, bitmapInfo: alpha.rawValue)!
    c.scaleBy(x: unit, y: unit)
    draw(c)
    let url = URL(fileURLWithPath: path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: url)
}

func write(_ json: String, _ path: String) throws { try json.write(toFile: path, atomically: true, encoding: .utf8) }
let info = #""info":{"author":"xcode","version":1}"#

func glyphSet(_ folder: String, points: Int) throws {
    for scale in [1, 2] {
        try render("\(folder)/\(scale)x.png", width: points * scale, unit: CGFloat(points * scale) / 1024, drawGlyph)
    }
    try write(#"{"images":[{"idiom":"universal","scale":"1x","filename":"1x.png"},{"idiom":"universal","scale":"2x","filename":"2x.png"}],"properties":{"template-rendering-intent":"template"},\#(info)}"#, "\(folder)/Contents.json")
}

let app = "Yolvakti/Assets.xcassets", widget = "YolvaktiWidget/Assets.xcassets"
for pixels in [16, 32, 64, 128, 256, 512, 1024] {
    try render("\(app)/AppIcon.appiconset/\(pixels).png", width: pixels, unit: CGFloat(pixels) / 1024) { pixels == 16 ? drawTinyIcon($0) : drawMacIcon($0, pixels: pixels) }
}
let images = [16, 32, 128, 256, 512].flatMap { size in [1, 2].map { scale in
    #"{"idiom":"mac","size":"\#(size)x\#(size)","scale":"\#(scale)x","filename":"\#(size * scale).png"}"#
} }
try write("{\"images\":[\(images.joined(separator: ","))],\(info)}", "\(app)/AppIcon.appiconset/Contents.json")
try glyphSet("\(app)/MenuBarIcon.imageset", points: 18)
try glyphSet("\(app)/Logo.imageset", points: 36)
try glyphSet("\(widget)/Logo.imageset", points: 28)
for catalog in [app, widget] { try write("{\(info)}", "\(catalog)/Contents.json") }

// iOS and stores: full bleed, no transparency; the system rounds the corners.
try render("docs/logo/ios-1024.png", width: 1024, unit: 1, opaque: true) { c in
    scaledBackground(c)
    scaled(c, 1.16) { drawLogo(c, .regular, shadow: true) }
}
func scaledBackground(_ c: CGContext) {
    c.saveGState()
    c.translateBy(x: 512, y: 512); c.scaleBy(x: 1.25, y: 1.25); c.translateBy(x: -512, y: -512)
    drawBackground(c)
    c.restoreGState()
}

// GitHub link preview (Settings › Social preview).
try render("docs/logo/github-preview.png", width: 1280, height: 640, unit: 1, opaque: true) { c in
    c.saveGState(); c.scaleBy(x: 1.25, y: 1.25); drawBackground(c); c.restoreGState()
    c.saveGState(); c.translateBy(x: 90, y: 65); c.scaleBy(x: 0.5, y: 0.5); scaled(c, 1.3) { drawLogo(c, .regular, shadow: true) }; c.restoreGState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
    ("Yolvakti" as NSString).draw(at: NSPoint(x: 610, y: 310), withAttributes: [.font: NSFont.systemFont(ofSize: 116, weight: .bold), .foregroundColor: NSColor.white])
    ("Know when your drive gets shorter." as NSString).draw(at: NSPoint(x: 616, y: 240), withAttributes: [.font: NSFont.systemFont(ofSize: 36, weight: .medium), .foregroundColor: NSColor(white: 1, alpha: 0.72)])
}
