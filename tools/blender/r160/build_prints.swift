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
try art("find-f", 768, 146) { r in
    let divider=NSBezierPath()
    divider.move(to:NSPoint(x:150,y:0))
    divider.line(to:NSPoint(x:150,y:146))
    NSColor(srgbRed:0.21, green:0.22, blue:0.24, alpha:1).setStroke()
    divider.lineWidth=2
    divider.stroke()
    let circle=NSBezierPath(ovalIn:NSRect(x:56,y:75,width:38,height:38))
    amber.setFill()
    circle.fill()
    lettering("F",NSRect(x:47,y:71,width:56,height:45),33,wrap,true)
    lettering("6 AV LOCAL",NSRect(x:0,y:21,width:150,height:45),18,ink)
    let rail=NSBezierPath()
    rail.move(to:NSPoint(x:190,y:67))
    rail.line(to:NSPoint(x:729,y:67))
    amber.setStroke()
    rail.lineWidth=4
    rail.stroke()
    for i in 0..<8 {
        let x=190.0+Double(i)*77
        amber.setFill()
        NSBezierPath(ovalIn:NSRect(x:x-4,y:63,width:8,height:8)).fill()
    }
    lettering("QUEENS BLVD   •   179 ST",NSRect(x:169,y:77,width:580,height:55),27,ink)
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
