import AppKit

// Render the TinClean mark using the same 1024-point grid and palette as TinPDF.
// From the repository root:
//   swift Scripts/Icon.swift build/TinClean.iconset
//   iconutil -c icns build/TinClean.iconset -o TinClean.icns
let iconset = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
    NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
}

let graphite = NSGradient(starting: rgb(0.25, 0.30, 0.34), ending: rgb(0.055, 0.066, 0.082))!
let teal = NSGradient(starting: rgb(0.27, 0.73, 0.72), ending: rgb(0.08, 0.35, 0.45))!
let mint = NSGradient(starting: rgb(0.65, 1, 0.89), ending: rgb(0.15, 0.80, 0.70))!

func layer(_ path: NSBezierPath, _ gradient: NSGradient) {
    gradient.draw(in: path, angle: -70)
    NSColor.white.withAlphaComponent(0.23).setStroke()
    path.lineWidth = 3
    path.stroke()
}

func rounded(_ rect: CGRect, _ radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
}

func sparkle(at center: CGPoint, radius: CGFloat) {
    let path = NSBezierPath()
    path.move(to: CGPoint(x: -0.09, y: 0.91))
    for _ in 0..<4 {
        path.curve(to: CGPoint(x: 0.09, y: 0.91),
                   controlPoint1: CGPoint(x: -0.065, y: 1.03), controlPoint2: CGPoint(x: 0.065, y: 1.03))
        path.curve(to: CGPoint(x: 0.91, y: 0.09),
                   controlPoint1: CGPoint(x: 0.23, y: 0.34), controlPoint2: CGPoint(x: 0.34, y: 0.23))
        path.transform(using: AffineTransform(rotationByDegrees: 90))
    }
    path.close()
    var placement = AffineTransform()
    placement.translate(x: center.x, y: center.y)
    placement.scale(radius)
    path.transform(using: placement)
    layer(path, mint)
}

func drawIcon(_ context: CGContext, pixels: Int) {
    let scale = CGFloat(pixels) / 1024
    context.scaleBy(x: scale, y: scale)
    context.setShadow(offset: CGSize(width: 0, height: -10), blur: 21,
                      color: NSColor.black.withAlphaComponent(0.38).cgColor)
    layer(rounded(CGRect(x: 92, y: 92, width: 840, height: 840), 190), graphite)

    context.saveGState()
    context.translateBy(x: 501, y: 494)
    context.rotate(by: -0.42)
    layer(rounded(CGRect(x: -53, y: -12, width: 106, height: 350), 53), mint)

    let brush = NSBezierPath()
    brush.move(to: CGPoint(x: -155, y: 0))
    brush.curve(to: CGPoint(x: -237, y: -221),
                controlPoint1: CGPoint(x: -155, y: -100), controlPoint2: CGPoint(x: -181, y: -172))
    brush.curve(to: CGPoint(x: -219, y: -266),
                controlPoint1: CGPoint(x: -258, y: -239), controlPoint2: CGPoint(x: -249, y: -265))
    brush.curve(to: CGPoint(x: 170, y: -221),
                controlPoint1: CGPoint(x: -60, y: -275), controlPoint2: CGPoint(x: 137, y: -274))
    brush.curve(to: CGPoint(x: 155, y: 0),
                controlPoint1: CGPoint(x: 190, y: -182), controlPoint2: CGPoint(x: 155, y: -80))
    brush.close()
    layer(brush, mint)

    layer(rounded(CGRect(x: -187, y: -44, width: 374, height: 110), 44), teal)
    context.setShadow(offset: .zero, blur: 0, color: nil)
    brush.addClip()
    rgb(0.06, 0.17, 0.20).setStroke()
    for x: CGFloat in [-49, 47] {
        let groove = NSBezierPath()
        groove.move(to: CGPoint(x: x, y: -108))
        groove.curve(to: CGPoint(x: x - 36, y: -285),
                     controlPoint1: CGPoint(x: x, y: -175), controlPoint2: CGPoint(x: x - 9, y: -229))
        groove.lineWidth = 34
        groove.lineCapStyle = .round
        groove.stroke()
    }
    context.restoreGState()

    sparkle(at: CGPoint(x: 733, y: 529), radius: 87)
    if pixels >= 32 { sparkle(at: CGPoint(x: 372, y: 710), radius: 54) }
}

for points in [16, 32, 128, 256, 512] {
    for factor in 1...2 {
        let size = points * factor
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                            isPlanar: false, colorSpaceName: .deviceRGB,
                                            bytesPerRow: 0, bitsPerPixel: 32),
              let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else { exit(1) }
        NSGraphicsContext.current = graphics
        drawIcon(graphics.cgContext, pixels: size)
        let suffix = factor == 2 ? "@2x" : ""
        let name = "icon_\(points)x\(points)\(suffix).png"
        guard let png = bitmap.representation(using: .png, properties: [:]) else { exit(1) }
        try png.write(to: iconset.appendingPathComponent(name))
    }
}
