import Cocoa

let size = 1024
guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: size, pixelsHigh: size,
    bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0
), let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
    fputs("Failed to create bitmap context\n", stderr)
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = ctx

NSColor(calibratedRed: 0.13, green: 0.16, blue: 0.24, alpha: 1).setFill()
NSBezierPath(roundedRect: NSRect(x: 60, y: 60, width: 904, height: 904), xRadius: 200, yRadius: 200).fill()

let cols = [
    NSColor(calibratedRed: 0.35, green: 0.65, blue: 1, alpha: 1),
    NSColor(calibratedRed: 0.5, green: 0.85, blue: 0.7, alpha: 1),
]
let tiles = [
    NSRect(x: 180, y: 524, width: 320, height: 320),
    NSRect(x: 524, y: 524, width: 320, height: 320),
    NSRect(x: 180, y: 180, width: 320, height: 320),
    NSRect(x: 524, y: 180, width: 320, height: 320),
]
for (i, b) in tiles.enumerated() {
    (i == 1 ? cols[1] : cols[0].withAlphaComponent(i == 0 ? 1 : 0.35)).setFill()
    NSBezierPath(roundedRect: b, xRadius: 40, yRadius: 40).fill()
}

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode PNG\n", stderr)
    exit(1)
}
try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
