// Zeichnet das App-Icon (1024 × 1024 px) als PNG.
// Aufruf: swift Support/make-icon.swift <ausgabe.png>
// Wird von Support/make-icon.sh verwendet, das daraus AppIcon.icns baut.
import AppKit

let size: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext   // Achtung: Ursprung unten links

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
}

// 1. Grundfläche nach Apples Icon-Raster: 824 px groß, abgerundet, mit leichtem Schatten
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let bodyPath = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
rgb(20, 12, 38).setFill(); bodyPath.fill()
ctx.restoreGState()

// 2. Hintergrund-Verlauf wie das aufgeklappte Panel: oben dunkel, unten Lila
ctx.saveGState()
bodyPath.addClip()
NSGradient(colors: [rgb(92, 52, 170), rgb(48, 26, 96), rgb(30, 18, 58)],
           atLocations: [0, 0.55, 1], colorSpace: .sRGB)!.draw(in: body, angle: 90)

// 3. Die Notch: schwarz, hängt oben in der Mitte, mit kleinen "Ohren"
let notchW: CGFloat = 400, notchH: CGFloat = 104, ear: CGFloat = 22, r: CGFloat = 48
let top = body.maxY, left = body.midX - notchW / 2, right = body.midX + notchW / 2
let notch = NSBezierPath()
notch.move(to: CGPoint(x: left - ear, y: top))
notch.curve(to: CGPoint(x: left, y: top - ear), controlPoint1: CGPoint(x: left, y: top), controlPoint2: CGPoint(x: left, y: top))
notch.line(to: CGPoint(x: left, y: top - notchH + r))
notch.curve(to: CGPoint(x: left + r, y: top - notchH), controlPoint1: CGPoint(x: left, y: top - notchH), controlPoint2: CGPoint(x: left, y: top - notchH))
notch.line(to: CGPoint(x: right - r, y: top - notchH))
notch.curve(to: CGPoint(x: right, y: top - notchH + r), controlPoint1: CGPoint(x: right, y: top - notchH), controlPoint2: CGPoint(x: right, y: top - notchH))
notch.line(to: CGPoint(x: right, y: top - ear))
notch.curve(to: CGPoint(x: right + ear, y: top), controlPoint1: CGPoint(x: right, y: top), controlPoint2: CGPoint(x: right, y: top))
notch.close()
NSColor.black.setFill(); notch.fill()

// 4. Kacheln (2 Reihen × 3) mit den Akzentfarben der Widgets
let accents = [rgb(255, 69, 58), rgb(255, 159, 10), rgb(99, 230, 190),   // Kalender, To-dos, Gebete
               rgb(100, 210, 255), rgb(10, 132, 255), rgb(191, 90, 242)]  // Wetter, Projekte, Klausuren
let gap: CGFloat = 28, gridX: CGFloat = 178, gridW: CGFloat = 668
let tileW = (gridW - 2 * gap) / 3, tileH: CGFloat = 196
for i in 0..<6 {
    let col = CGFloat(i % 3), row = CGFloat(i / 3)
    let tile = CGRect(x: gridX + col * (tileW + gap), y: 470 - row * (tileH + gap), width: tileW, height: tileH)
    NSColor.white.withAlphaComponent(0.13).setFill()
    NSBezierPath(roundedRect: tile, xRadius: 34, yRadius: 34).fill()
    // farbiger Punkt oben links + zwei angedeutete Textzeilen
    accents[i].setFill()
    NSBezierPath(ovalIn: CGRect(x: tile.minX + 26, y: tile.maxY - 58, width: 32, height: 32)).fill()
    NSColor.white.withAlphaComponent(0.35).setFill()
    NSBezierPath(roundedRect: CGRect(x: tile.minX + 26, y: tile.maxY - 104, width: tileW - 52, height: 16), xRadius: 8, yRadius: 8).fill()
    NSColor.white.withAlphaComponent(0.2).setFill()
    NSBezierPath(roundedRect: CGRect(x: tile.minX + 26, y: tile.maxY - 136, width: (tileW - 52) * 0.6, height: 16), xRadius: 8, yRadius: 8).fill()
}
ctx.restoreGState()

// 5. Feiner heller Rand für Tiefe
NSColor.white.withAlphaComponent(0.12).setStroke()
bodyPath.lineWidth = 3; bodyPath.stroke()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
print("✓ Icon gezeichnet:", CommandLine.arguments[1])
