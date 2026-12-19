import AppKit
import Foundation

let assets = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let staging = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
for folder in [assets,staging] {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
}

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
    NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
}

let ink = rgb(0.92,0.93,0.92)
let black = rgb(0.021,0.025,0.027)
let red = rgb(0.99,0.28,0.13)
let amber = rgb(1.0,0.67,0.19)
let blue = rgb(0.05,0.25,0.57)

func picture(_ name: String, _ w: Int, _ h: Int, _ folder: URL = staging,
             _ paint: (NSRect) -> Void) throws {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: image)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    let frame = NSRect(x: 0,y: 0,width: w,height: h)
    black.setFill(); frame.fill()
    paint(frame)
    NSGraphicsContext.restoreGraphicsState()
    try image.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name + ".png"))
}

func lettering(_ line: String, _ frame: NSRect, _ size: CGFloat, _ color: NSColor, _ mono: Bool = false) {
    let font = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: .semibold)
        : NSFont(name: "HelveticaNeue-Medium", size: size) ?? NSFont.systemFont(ofSize: size, weight: .medium)
    let label = NSAttributedString(string: line, attributes: [.font: font, .foregroundColor: color])
    let metrics = label.size()
    label.draw(at: NSPoint(x: frame.midX - metrics.width * 0.5, y: frame.midY - metrics.height * 0.5))
}

for n in Array(3010...3019) + Array(3050...3057) + Array(3202...3205) {
    try picture("r179-number-\(n)", 256, 96, assets) { r in lettering("\(n)",r,67,ink) }
}
for n in 3010...3011 {
    let serial = "r179-number-\(n).png"
    let output = staging.appendingPathComponent(serial)
    if FileManager.default.fileExists(atPath: output.path) { try FileManager.default.removeItem(at: output) }
    try FileManager.default.copyItem(at: assets.appendingPathComponent(serial), to: output)
}

try picture("route-a", 192, 176) { r in
    let circle = NSBezierPath(ovalIn: r.insetBy(dx: 20,dy: 12))
    red.setStroke(); circle.lineWidth = 7; circle.stroke()
    lettering("A", r.insetBy(dx: 3,dy: 10), 98,red,true)
}
try picture("side-destination", 480, 96) { r in
    lettering("A  FAR ROCKAWAY", NSRect(x: 0,y:46,width:480,height:46),35,red,true)
    lettering("8 AV EXPRESS", NSRect(x: 0,y:1,width:480,height:47),29,amber,true)
}
try picture("bulkhead", 600, 86) { r in
    lettering("A   FAR ROCKAWAY",r,42,amber,true)
}
try picture("find", 1100, 172) { r in
    blue.setFill(); NSBezierPath(ovalIn: NSRect(x: 43,y:69,width:72,height:72)).fill()
    lettering("A",NSRect(x:43,y:69,width:72,height:72),62,ink)
    lettering("EXPRESS",NSRect(x:6,y:15,width:145,height:42),27,ink)
    let stops = ["JAY ST","HOYT","NOSTRAND","UTICA","BWAY JCT","EUCLID","GRANT","80 ST","88 ST"]
    blue.setStroke()
    let route = NSBezierPath(); route.move(to:NSPoint(x:173,y:75))
    route.line(to:NSPoint(x:1071,y:75)); route.lineWidth=7; route.stroke()
    for (i,stop) in stops.enumerated() {
        let x = 183.0 + Double(i)*106.5
        (i==0 ? amber : ink).setFill()
        NSBezierPath(ovalIn:NSRect(x:x-6,y:69,width:12,height:12)).fill()
        lettering(stop,NSRect(x:x-46,y:i%2==0 ? 99 : 13,width:92,height:35),16,i==0 ? amber : ink,true)
    }
    lettering("FAR ROCKAWAY",NSRect(x:220,y:121,width:824,height:50),23,ink)
}
try picture("closed-end", 360, 90) { r in
    lettering("DO NOT PASS BETWEEN CARS",r,22,ink)
}
try picture("lean", 320, 52) { r in lettering("Do not lean on door",r,33,ink) }
try picture("hold", 320, 52) { r in lettering("Do not hold doors",r,34,ink) }
try picture("priority", 320, 56) { r in lettering("Priority Seating",r,37,ink) }
try picture("maker", 256, 72) { r in
    rgb(0.50,0.51,0.51).setFill(); r.fill()
    lettering("BOMBARDIER",r,36,black)
}
try picture("cab-display", 320, 112) { r in
    lettering("READY",NSRect(x:10,y:61,width:300,height:48),25,rgb(0.24,0.91,0.69),true)
    lettering("00 MPH    N",NSRect(x:10,y:14,width:300,height:48),28,ink,true)
}
try picture("flag", 247, 130) { r in
    for i in 0..<13 {
        (i%2==0 ? red : ink).setFill()
        NSRect(x:0,y:i*10,width:247,height:10).fill()
    }
    blue.setFill(); NSRect(x:0,y:60,width:101,height:70).fill()
    ink.setFill()
    for row in 0..<9 {
        let count = row%2==0 ? 6 : 5
        for column in 0..<count {
            NSBezierPath(ovalIn:NSRect(x:7+column*16+(row%2)*8,y:65+row*7,width:3,height:3)).fill()
        }
    }
}

try picture("nyc", 256, 256) { r in
    rgb(0.90,0.90,0.86).setFill(); r.fill()
    blue.setFill(); NSBezierPath(ovalIn: NSRect(x:82,y:111,width:92,height:92)).fill()
    lettering("NYC",NSRect(x:83,y:111,width:90,height:91),39,ink)
    lettering("New York City",NSRect(x:9,y:69,width:238,height:47),31,black)
    lettering("Subway",NSRect(x:21,y:44,width:214,height:37),29,black)
}
try picture("notice", 192, 336) { r in
    rgb(0.73,0.74,0.70).setFill(); r.fill()
    let gray = rgb(0.16,0.18,0.17)
    gray.setFill(); NSRect(x:13,y:258,width:166,height:61).fill()
    lettering("New York City",NSRect(x:18,y:267,width:156,height:43),20,ink)
    lettering("Passenger notice",NSRect(x:9,y:214,width:174,height:31),18,black)
    for i in 0..<13 {
        let w = 151 - (i%4 == 3 ? 32 : i%2 == 0 ? 13 : 0)
        gray.setFill(); NSRect(x:20,y:190-i*11,width:w,height:2).fill()
    }
    lettering("Keep doors clear",NSRect(x:14,y:25,width:164,height:32),17,black)
}
