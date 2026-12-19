import AppKit
import Foundation

guard CommandLine.arguments.count == 3 else {
    fatalError("swift build_service_displays.swift data/nyc_subway_overview.json assets/trains/service_displays")
}
let args = CommandLine.arguments
let input = URL(fileURLWithPath: args[1])
let output = URL(fileURLWithPath: args[2], isDirectory: true)
let data = try JSONSerialization.jsonObject(with: Data(contentsOf: input)) as! [String: Any]
let routes = data["lines"] as! [[String: Any]]
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let ink = NSColor(srgbRed: 0.035, green: 0.047, blue: 0.063, alpha: 1.0)
let amber = NSColor(srgbRed: 0.99, green: 0.64, blue: 0.24, alpha: 1.0)
let red = NSColor(srgbRed: 0.97, green: 0.21, blue: 0.16, alpha: 1.0)
let paper = NSColor(srgbRed: 0.91, green: 0.97, blue: 0.99, alpha: 1.0)
let permitted = [
    "r142": ["2", "4", "5"],
    "r160b": ["E", "F", "FX", "R"],
    "r179": ["J", "Z"],
    "r188": ["7", "7X"],
    "r211a": ["A", "B", "C", "D", "H"],
    "r211t": ["G"],
]
let abbreviations = [
    "Flatbush Av-Brooklyn College": "FLATBUSH AV",
    "Wakefield-241 St": "WAKEFIELD 241 ST",
    "Crown Hts-Utica Av": "UTICA AV",
    "Eastchester-Dyre Av": "DYRE AV",
    "World Trade Center": "WORLD TRADE CTR",
    "Jamaica Center-York College": "JAMAICA CENTER",
    "Coney Island-Stillwell Av": "CONEY ISLAND",
    "Inwood-207 St": "INWOOD 207 ST",
    "Rockaway Park-Beach 116 St": "ROCKAWAY PARK",
    "Far Rockaway-Mott Av": "FAR ROCKAWAY",
    "Ozone Park-Lefferts Blvd": "LEFFERTS BLVD",
    "Forest Hills-71 Av": "FOREST HILLS 71 AV",
    "Whitehall St-South Ferry": "WHITEHALL ST",
]
let captions = [
    "2": "7 AV EXPRESS", "4": "LEXINGTON AV EXPRESS", "5": "LEXINGTON AV EXPRESS",
    "E": "8 AV LOCAL", "F": "6 AV LOCAL", "FX": "CULVER EXPRESS", "R": "BROADWAY LOCAL",
    "A": "8 AV EXPRESS", "B": "6 AV EXPRESS", "C": "8 AV LOCAL",
    "D": "6 AV EXPRESS", "G": "CROSSTOWN LOCAL", "H": "ROCKAWAY SHUTTLE",
    "J": "NASSAU ST LOCAL", "Z": "NASSAU ST SKIP-STOP", "7": "FLUSHING LOCAL", "7X": "FLUSHING EXPRESS",
]

func rect(_ x: Int,_ y: Int,_ w: Int,_ h: Int) -> NSRect {
    NSRect(x:x,y:y,width:w,height:h)
}

func render(_ name: String,_ width: Int,_ height: Int,_ paint: (NSRect) -> Void) throws {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    let frame = rect(0,0,width,height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)!
    ink.setFill()
    frame.fill()
    paint(frame)
    NSGraphicsContext.restoreGraphicsState()
    try image.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name + ".png"))
}

func lettering(_ line: String,_ frame: NSRect,_ initialSize: CGFloat,_ color: NSColor) {
    var size = initialSize
    var value: NSAttributedString
    repeat {
        let typeface = NSFont.monospacedSystemFont(ofSize: size, weight: .semibold)
        value = NSAttributedString(string: line, attributes: [.font: typeface, .foregroundColor: color])
        if value.size().width <= frame.width - 6 { break }
        size -= 1
    } while size > 7
    let measured = value.size()
    value.draw(at: NSPoint(x: frame.midX - measured.width * 0.5, y: frame.midY - measured.height * 0.53))
}

func badge(_ line: String,_ frame: NSRect,_ color: NSColor,_ fill: Bool,_ diamond: Bool = false) {
    let dim = min(frame.width, frame.height)
    let radius = dim * 0.42
    let bubble: NSBezierPath
    if diamond {
        bubble = NSBezierPath()
        bubble.move(to: NSPoint(x: frame.midX, y: frame.midY + radius))
        bubble.line(to: NSPoint(x: frame.midX + radius, y: frame.midY))
        bubble.line(to: NSPoint(x: frame.midX, y: frame.midY - radius))
        bubble.line(to: NSPoint(x: frame.midX - radius, y: frame.midY))
        bubble.close()
    } else {
        bubble = NSBezierPath(ovalIn: NSRect(x: frame.midX - radius, y: frame.midY - radius,
            width: radius * 2, height: radius * 2))
    }
    if fill { color.setFill(); bubble.fill() }
    color.setStroke(); bubble.lineWidth = dim * 0.042; bubble.stroke()
    lettering(line, frame, dim * 0.51, fill ? paper : color)
}

func routeColor(_ value: String) -> NSColor {
    let c = UInt32(value.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0x777777
    return NSColor(srgbRed:CGFloat(c >> 16 & 255) / 255, green:CGFloat(c >> 8 & 255) / 255,
                   blue:CGFloat(c & 255) / 255, alpha:1.0)
}

func endpoints(_ row: [String: Any]) -> [String: String] {
    var out = ["default": "SUBWAY SERVICE"]
    let paths = row["path_variants"] as? [[String: Any]] ?? []
    for path in paths {
        let ids = path["stops"] as? [String] ?? []
        let names = path["terminals"] as? [String] ?? []
        guard let first = ids.first, let last = ids.last, let start = names.first, let end = names.last else { continue }
        out[first] = abbreviations[start] ?? start.uppercased()
        out[last] = abbreviations[end] ?? end.uppercased()
    }
    return out
}

for (fleet, known) in permitted.sorted(by: { $0.key < $1.key }) {
    for row in routes {
        guard let route = row["id"] as? String, known.contains(route) else { continue }
        let line = route == "H" ? "S" : (route == "FX" ? "F" : (route == "7X" ? "7" : route))
        let diamond = route == "FX" || route == "7X"
        let color = routeColor(row["color"] as? String ?? "")
        let caption = captions[route]!
        let name = fleet + "-" + route
        if fleet == "r142" || fleet == "r160b" || fleet == "r179" || fleet == "r188" {
            let px = fleet == "r142" ? 128 : 192
            let led = fleet == "r188" && route == "7"
                ? NSColor(srgbRed: 0.30, green: 0.93, blue: 0.47, alpha: 1.0) : red
            try render(name+"-front", px, px) { badge(line, $0, led, fleet == "r142", diamond) }
        }
        for (station, destination) in endpoints(row).sorted(by: { $0.key < $1.key }) {
            let key = name + "-" + station
            switch fleet {
            case "r142":
                try render(key+"-side", 256, 64) { _ in
                    lettering(line+"  "+destination, rect(0,30,256,30), 25, amber)
                    lettering(caption, rect(0,2,256,24), 17, amber)
                }
            case "r160b", "r179", "r188":
                try render(key+"-side", 480, 128) { _ in
                    lettering(line+"  "+destination, rect(0,57,480,63), 36, amber)
                    lettering(caption, rect(0,8,480,48), 28, amber)
                }
                try render(key+"-saloon", 480, 112) { lettering(line+"  "+destination, $0, 38, amber) }
                try render(key+"-find", 768, 146) { _ in
                    badge(line, rect(43,65,58,58), color, true, diamond)
                    lettering(caption, rect(8,10,140,45), 17, paper)
                    lettering(destination, rect(166,50,578,61), 42, paper)
                }
            default:
                // Pixel coordinates match the five display tile UV rectangles of the welded R211 cars.
                try render(key+"-atlas", 1024, 512) { _ in
                    badge(line, rect(12,512-265-154,154,154), color, true)
                    lettering(destination, rect(182,512-265-72,320,72), 40, paper)
                    badge(line, rect(522,512-265-75,70,70), color, true)
                    lettering(destination, rect(597,512-265-76,393,76), 39, paper)
                    badge(line, rect(522,512-357-57,53,53), color, true)
                    lettering(destination, rect(580,512-357-57,412,57), 35, paper)
                    badge(line, rect(30,360,96,96), color, true)
                    lettering(caption, rect(32,290,218,63), 26, paper)
                    lettering(destination, rect(288,310,676,136), 65, paper)
                }
            }
        }
    }
}
