// Draws the app icon. Usage: swift scripts/make-icon.swift <output.iconset>
import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

func draw(_ pixels: Int) throws {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let transform = NSAffineTransform()
    transform.scale(by: CGFloat(pixels) / 1024)
    transform.concat()

    let base = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: NSColor(red: 0.42, green: 0.07, blue: 0.09, alpha: 1), ending: NSColor(white: 0.08, alpha: 1))!
        .draw(in: base, angle: -90)
    NSColor(white: 0.62, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: 262, y: 240, width: 500, height: 500), xRadius: 90, yRadius: 90).fill()
    NSColor(white: 0.95, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: 262, y: 290, width: 500, height: 490), xRadius: 90, yRadius: 90).fill()
    let glyph = NSAttributedString(
        string: "3",
        attributes: [
            .font: NSFont.systemFont(ofSize: 380, weight: .heavy),
            .foregroundColor: NSColor(red: 0.42, green: 0.07, blue: 0.09, alpha: 1),
        ])
    let size = glyph.size()
    glyph.draw(at: NSPoint(x: 512 - size.width / 2, y: 535 - size.height / 2))
    NSGraphicsContext.current?.flushGraphics()

    let png = rep.representation(using: .png, properties: [:])!
    for points in [16, 32, 128, 256, 512] {
        if points == pixels { try png.write(to: folder.appending(path: "icon_\(points)x\(points).png")) }
        if points * 2 == pixels { try png.write(to: folder.appending(path: "icon_\(points)x\(points)@2x.png")) }
    }
}
for pixels in [16, 32, 64, 128, 256, 512, 1024] { try draw(pixels) }
