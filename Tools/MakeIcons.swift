// Kullanım: swift Tools/MakeIcons.swift Yolvakti/Assets.xcassets
import AppKit

let catalog = URL(fileURLWithPath: CommandLine.arguments[1])

func render(_ pixels: Int, to url: URL, draw: (CGContext) -> Void) throws {
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    draw(context)
    try NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!.write(to: url)
}

/// Başı (cx, cy) merkezli, ucu aşağıda konum iğnesi.
func pin(cx: CGFloat, cy: CGFloat, r: CGFloat, tip: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let angle = asin(r / (cy - tip))
    path.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: -angle, endAngle: .pi + angle, clockwise: false)
    path.addLine(to: CGPoint(x: cx, y: tip))
    path.closeSubpath()
    return path
}

func hands(_ c: CGContext, cx: CGFloat, cy: CGFloat, r: CGFloat, width: CGFloat) {
    c.setLineWidth(width); c.setLineCap(.round); c.setLineJoin(.round)
    c.move(to: CGPoint(x: cx, y: cy + r * 0.66))
    c.addLine(to: CGPoint(x: cx, y: cy))
    c.addLine(to: CGPoint(x: cx + r * 0.46, y: cy - r * 0.26))
    c.strokePath()
}

func color(_ hex: Int) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func appIcon(_ c: CGContext, _ pixels: Int) {
    c.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    c.addPath(CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil))
    c.clip()
    let gradient = CGGradient(colorsSpace: nil, colors: [color(0x1F4E96), color(0x0B1F45)] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    c.setFillColor(color(0xFFFFFF))
    c.addPath(pin(cx: 512, cy: 580, r: 230, tip: 205)); c.fillPath()
    c.setFillColor(color(0x12305F))
    c.fillEllipse(in: CGRect(x: 512 - 162, y: 580 - 162, width: 324, height: 324))
    c.setStrokeColor(color(0xFFFFFF))
    hands(c, cx: 512, cy: 580, r: 162, width: 34)
}

func menuIcon(_ c: CGContext, _ pixels: Int) {
    c.scaleBy(x: CGFloat(pixels) / 18, y: CGFloat(pixels) / 18)
    c.addPath(pin(cx: 9, cy: 10.6, r: 6.2, tip: 1)); c.fillPath()
    c.setBlendMode(.clear)
    hands(c, cx: 9, cy: 10.6, r: 5.2, width: 1.5)
}

func write(_ json: String, _ url: URL) throws { try json.write(to: url, atomically: true, encoding: .utf8) }
let info = #""info":{"author":"xcode","version":1}"#

let app = catalog.appending(path: "AppIcon.appiconset"), menu = catalog.appending(path: "MenuBarIcon.imageset")
for folder in [app, menu] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
try write("{\(info)}", catalog.appending(path: "Contents.json"))

for pixels in [16, 32, 64, 128, 256, 512, 1024] { try render(pixels, to: app.appending(path: "\(pixels).png")) { appIcon($0, pixels) } }
let images = [16, 32, 128, 256, 512].flatMap { size in [1, 2].map { scale in
    #"{"idiom":"mac","size":"\#(size)x\#(size)","scale":"\#(scale)x","filename":"\#(size * scale).png"}"#
} }
try write("{\"images\":[\(images.joined(separator: ","))],\(info)}", app.appending(path: "Contents.json"))

for scale in [1, 2] { try render(18 * scale, to: menu.appending(path: "\(scale)x.png")) { menuIcon($0, 18 * scale) } }
try write(#"{"images":[{"idiom":"universal","scale":"1x","filename":"1x.png"},{"idiom":"universal","scale":"2x","filename":"2x.png"}],"properties":{"template-rendering-intent":"template"},\#(info)}"#, menu.appending(path: "Contents.json"))
