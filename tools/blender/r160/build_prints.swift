import AppKit
import Foundation

let dest = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".", isDirectory: true)
try FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
let ink = NSColor(srgbRed: 0.88, green: 0.91, blue: 0.92, alpha: 1)
let wrap = NSColor(srgbRed: 0.025, green: 0.031, blue: 0.037, alpha: 1)
let red = NSColor(srgbRed: 0.93, green: 0.19, blue: 0.16, alpha: 1)
let amber = NSColor(srgbRed: 0.94, green: 0.64, blue: 0.22, alpha: 1)

func art(_ file: String, _ w: Int, _ h: Int, _ paint: (NSRect) -> Void) throws {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: image)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    let frame = NSRect(x: 0, y: 0, width: w, height: h)
    wrap.setFill()
    frame.fill()
    paint(frame)
    NSGraphicsContext.restoreGraphicsState()
    try image.representation(using: .png, properties: [:])!.write(to: dest.appendingPathComponent(file + ".png"))
}

func lettering(_ line: String, _ frame: NSRect, _ size: CGFloat, _ color: NSColor, _ mono: Bool = false) {
    let font = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: .semibold)
        : NSFont(name: "HelveticaNeue-Medium", size: size) ?? NSFont.systemFont(ofSize: size, weight: .medium)
    let label = NSAttributedString(string: line, attributes: [.font: font, .foregroundColor: color])
    let metrics = label.size()
    label.draw(at: NSPoint(x: frame.midX - metrics.width * 0.5, y: frame.midY - metrics.height * 0.5))
}

for n in 8843...8852 {
    try art("r160-number-\(n)", 256, 96) { r in lettering("\(n)", r, 69, ink) }
}
try art("route-f", 192, 192) { r in
    let circle = NSBezierPath(ovalIn: r.insetBy(dx: 14, dy: 14))
    red.setStroke()
    circle.lineWidth = 9
    circle.stroke()
    lettering("F", r.insetBy(dx: 0, dy: 10), 98, red, true)
}
try art("side-destination", 480, 128) { r in
    lettering("F   JAMAICA–179 ST", NSRect(x:0,y:57,width:480,height:62), 37, amber, true)
    lettering("6 AV LOCAL", NSRect(x:0,y:6,width:480,height:53), 32, amber, true)
}
try art("saloon-info", 480, 112) { r in
    lettering("F    JAMAICA–179 ST", r, 38, amber, true)
}
try art("find-f", 1024, 192) { r in
    let routeTile = NSRect(x: 8, y: 8, width: 204, height: 176)
    NSColor(srgbRed: 0.075, green: 0.095, blue: 0.111, alpha: 1).setFill()
    routeTile.fill()
    let orange = NSColor(srgbRed: 0.98, green: 0.39, blue: 0.15, alpha: 1)
    orange.setFill()
    NSBezierPath(ovalIn: NSRect(x: 72, y: 102, width: 76, height: 76)).fill()
    lettering("F", NSRect(x: 75, y: 101, width: 70, height: 78), 63, ink)
    lettering("JAMAICA", NSRect(x: 11, y: 50, width: 202, height: 42), 32, ink)
    lettering("179 ST", NSRect(x: 11, y: 10, width: 202, height: 40), 30, ink)
    let stops = ["JAY ST", "YORK ST", "E BROADWAY", "DELANCEY", "2 AV",
                 "BWAY LAF", "W 4 ST", "14 ST", "23 ST", "34 ST"]
    let strip = NSBezierPath()
    strip.move(to: NSPoint(x: 232, y: 75))
    strip.line(to: NSPoint(x: 998, y: 75))
    orange.setStroke()
    strip.lineWidth = 6
    strip.stroke()
    for (i, stop) in stops.enumerated() {
        let x = 253.0 + Double(i) * 81
        (i == 0 ? ink : amber).setFill()
        NSBezierPath(ovalIn: NSRect(x: x - 5, y: 70, width: 10, height: 10)).fill()
        lettering(stop, NSRect(x: x - 42, y: i % 2 == 0 ? 99 : 13, width: 84, height: 32),
                   stop.count > 8 ? 12 : 15, i == 0 ? ink : amber, true)
    }
    lettering("6 AV LOCAL", NSRect(x: 244, y: 140, width: 758, height: 47), 24, ink)
}
try art("emergency-notice", 210, 282) { r in
    let border = NSColor(srgbRed: 0.37, green: 0.10, blue: 0.09, alpha: 1)
    border.setFill()
    r.insetBy(dx: 2, dy: 2).fill()
    NSColor(srgbRed: 0.59, green: 0.18, blue: 0.15, alpha: 1).setFill()
    r.insetBy(dx: 10, dy: 10).fill()
    lettering("Emergency", NSRect(x: 5, y: 178, width: 200, height: 44), 27, ink)
    lettering("Instructions", NSRect(x: 5, y: 141, width: 200, height: 42), 26, ink)
    ink.setFill()
    NSRect(x: 31, y: 122, width: 148, height: 2).fill()
    lettering("Follow crew", NSRect(x: 7, y: 68, width: 196, height: 36), 21, ink)
    lettering("directions", NSRect(x: 7, y: 40, width: 196, height: 36), 21, ink)
}
try art("speaker-grille", 144, 90) { r in
    NSColor(srgbRed: 0.39, green: 0.42, blue: 0.43, alpha: 1).setFill()
    r.fill()
    wrap.setFill()
    for row in 0..<6 {
        for column in 0..<11 {
            NSBezierPath(ovalIn: NSRect(x: 9 + column * 12 + row % 2 * 4,
                                      y: 9 + row * 13, width: 4, height: 4)).fill()
        }
    }
}
try art("hold", 320, 52) { r in lettering("Do not hold doors", r, 37, ink) }
try art("lean", 320, 52) { r in lettering("Do not lean on door", r, 33, ink) }
try art("priority", 320, 56) { r in lettering("Priority Seating", r, 37, ink) }
try art("flag", 247, 130) { r in
    for i in 0..<13 {
        (i%2==0 ? red : ink).setFill()
        NSRect(x:0,y:i*10,width:247,height:10).fill()
    }
    NSColor(srgbRed:0.067, green:0.13, blue:0.31, alpha:1).setFill()
    NSRect(x:0,y:60,width:101,height:70).fill()
    ink.setFill()
    for row in 0..<9 {
        let cols = row%2==0 ? 6 : 5
        for column in 0..<cols {
            NSBezierPath(ovalIn:NSRect(x:7+column*16+(row%2)*8,y:65+row*7,width:3,height:3)).fill()
        }
    }
}
