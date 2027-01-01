// Draws the Floatsy logo into Resources/AppIcon.icns and Resources/MenuIcon.pdf.
// Run from the project folder: swift scripts/make-icons.swift
import AppKit

let canvas: CGFloat = 1024
let iconMargin: CGFloat = 100
let yellowTop = NSColor(srgbRed: 1, green: 0.847, blue: 0.29, alpha: 1)
let yellowBottom = NSColor(srgbRed: 1, green: 0.776, blue: 0.1, alpha: 1)

func drawMark(color: NSColor, lineWidth: CGFloat) {
    let mark = NSBezierPath()
    mark.move(to: NSPoint(x: 680, y: 742))
    mark.curve(to: NSPoint(x: 502, y: 582), controlPoint1: NSPoint(x: 578, y: 778), controlPoint2: NSPoint(x: 502, y: 712))
    mark.line(to: NSPoint(x: 502, y: 254))
    mark.move(to: NSPoint(x: 330, y: 462))
    mark.curve(to: NSPoint(x: 502, y: 490), controlPoint1: NSPoint(x: 376, y: 552), controlPoint2: NSPoint(x: 440, y: 544))
    mark.curve(to: NSPoint(x: 674, y: 518), controlPoint1: NSPoint(x: 564, y: 436), controlPoint2: NSPoint(x: 628, y: 428))
    mark.lineWidth = lineWidth
    mark.lineCapStyle = .round
    mark.lineJoinStyle = .round
    color.setStroke()
    mark.stroke()
}

func iconPNG(pixels: Int) -> Data {
    let image = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
    let scale = NSAffineTransform()
    scale.scale(by: CGFloat(pixels) / (canvas - 2 * iconMargin))
    scale.translateX(by: -iconMargin, yBy: -iconMargin)
    scale.concat()
    // Fills the whole square: macOS 26 rounds the corners, and would tint the f if they were already round.
    let background = NSRect(x: 0, y: 0, width: canvas, height: canvas)
    NSGradient(starting: yellowTop, ending: yellowBottom)!.draw(in: background, angle: -90)
    let isSmall = pixels <= 32
    drawMark(color: .black, lineWidth: isSmall ? 100 : 82)
    return image.representation(using: .png, properties: [:])!
}

let resources = URL(filePath: "Resources")
let iconset = FileManager.default.temporaryDirectory.appending(path: "Floatsy-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try iconPNG(pixels: size).write(to: iconset.appending(path: "icon_\(size)x\(size).png"))
    try iconPNG(pixels: size * 2).write(to: iconset.appending(path: "icon_\(size)x\(size)@2x.png"))
}
let iconutil = Process()
iconutil.executableURL = URL(filePath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", resources.appending(path: "AppIcon.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
try FileManager.default.removeItem(at: iconset)
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }

let menuSize: CGFloat = 18
let margin: CGFloat = 190
var page = CGRect(x: 0, y: 0, width: menuSize, height: menuSize)
let pdf = CGContext(resources.appending(path: "MenuIcon.pdf") as CFURL, mediaBox: &page, nil)!
pdf.beginPDFPage(nil)
pdf.scaleBy(x: menuSize / (canvas - 2 * margin), y: menuSize / (canvas - 2 * margin))
pdf.translateBy(x: -margin, y: -margin)
NSGraphicsContext.current = NSGraphicsContext(cgContext: pdf, flipped: false)
drawMark(color: .black, lineWidth: 92)
pdf.endPDFPage()
pdf.closePDF()
