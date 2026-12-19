import CoreGraphics
import CoreText
import Foundation
import ImageIO

let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let closedEnds = CommandLine.arguments.contains("--closed-ends")
let route = closedEnds ? "A" : "G"
let destination = closedEnds ? "207 ST" : "COURT SQ"
let destinationKey = closedEnds ? "207-st" : "court-sq"
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
let deviceGray = CGColorSpaceCreateDeviceGray()
let atlasWidth = 1024, atlasHeight = 512

typealias Paint = (CGContext, CGFloat, CGFloat) -> Void
struct Tile: Codable {
    let atlas: String
    let x: Int
    let y: Int
    let width: Int
    let height: Int
}

func color(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: Double((hex >> 16) & 255) / 255,
            green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1)
}

func canvas(_ w: Int, _ h: Int) -> CGContext {
    CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4,
              space: rgb, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
}

func fill(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ hex: UInt32) {
    c.setFillColor(color(hex))
    c.fill(CGRect(x: x, y: y, width: w, height: h))
}

func disc(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ hex: UInt32) {
    c.setFillColor(color(hex))
    c.fillEllipse(in: CGRect(x:x-r, y:y-r, width:2*r, height:2*r))
}

func stroke(_ c: CGContext, _ points: [CGPoint], _ width: CGFloat, _ hex: UInt32) {
    c.setStrokeColor(color(hex))
    c.setLineCap(.round)
    c.setLineJoin(.round)
    c.setLineWidth(width)
    c.beginPath()
    c.addLines(between: points)
    c.strokePath()
}

func textPath(_ s: String, _ ps: CGFloat, _ font: String, _ tracking: CGFloat) -> CGPath {
    let attrs: [NSAttributedString.Key: Any] = [
        .init(rawValue: kCTFontAttributeName as String): CTFontCreateWithName(font as CFString, ps, nil),
        .init(rawValue: kCTKernAttributeName as String): tracking,
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string:s, attributes:attrs))
    let path = CGMutablePath()
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
        let n = CTRunGetGlyphCount(run)
        var chars = [CGGlyph](repeating: 0, count:n)
        var pos = [CGPoint](repeating:.zero, count:n)
        CTRunGetGlyphs(run,CFRange(location:0,length:0), &chars)
        CTRunGetPositions(run,CFRange(location:0,length:0), &pos)
        for i in 0..<n {
            if let outline = CTFontCreatePathForGlyph(font,chars[i],nil) {
                path.addPath(outline,transform:CGAffineTransform(translationX:pos[i].x,y:pos[i].y))
            }
        }
    }
    return path
}

func label(_ c: CGContext, _ s: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
           _ hex: UInt32, font: String = "HelveticaNeue-Medium", align: CGFloat = 0.5,
           tracking: CGFloat = 0) {
    let path = textPath(s,100,font,tracking)
    let ink = path.boundingBoxOfPath
    guard !ink.isEmpty else { return }
    let scale = min(w/ink.width,h/ink.height)
    c.saveGState()
    c.translateBy(x:x+(w-ink.width*scale)*align-ink.minX*scale,
                  y:y+(h-ink.height*scale)*0.5-ink.minY*scale)
    c.scaleBy(x:scale,y:scale)
    c.addPath(path)
    c.setFillColor(color(hex))
    c.fillPath()
    c.restoreGState()
}

func save(_ image: CGImage, _ name: String) {
    let png = CGImageDestinationCreateWithURL(output.appendingPathComponent(name).absoluteURL as CFURL,
                                              "public.png" as CFString,1,nil)!
    CGImageDestinationAddImage(png,image,nil)
    precondition(CGImageDestinationFinalize(png), "Could not write \(name)")
}

var tiles = [String:Tile]()
let printed = canvas(atlasWidth, atlasHeight)
let displays = canvas(atlasWidth, atlasHeight)
fill(printed,0,0,1024,512,0x15181B)
fill(displays,0,0,1024,512,0x0C1118)

func tile(_ name: String, _ atlas: String, _ x: Int, _ top: Int, _ w: Int, _ h: Int, _ paint: Paint) {
    let art = canvas(w,h)
    paint(art,CGFloat(w),CGFloat(h))
    let rendered = art.makeImage()!
    save(rendered, name+".png")
    let target = atlas == "print" ? printed : displays
    target.draw(rendered,in:CGRect(x:x,y:atlasHeight-top-h,width:w,height:h))
    tiles[name] = Tile(atlas:atlas,x:x,y:top,width:w,height:h)
}

func printBackground(_ c: CGContext, _ w: CGFloat, _ h: CGFloat) {
    fill(c,0,0,w,h,0x171A1C)
}

for i in 0..<10 {
    tile("serial-\((closedEnds ? 4065 : 4040)+i)","print",12+(i%4)*252,12+(i/4)*89,228,76) { c,w,h in
        printBackground(c,w,h)
        fill(c,0,h-4,w,3,0x242729)
        label(c,String((closedEnds ? 4065 : 4040)+i),13,9,w-26,h-18,0xE7E8E7,font:"HelveticaNeue-Medium",tracking:1.55)
    }
}

func doorNotice(_ c: CGContext, _ w: CGFloat, _ h: CGFloat, _ title: String, _ lean: Bool) {
    printBackground(c,w,h)
    fill(c,2,h-6,w-4,2,0xD6D9D9)
    let cx: CGFloat = 28, cy = h*0.46
    disc(c,cx,cy,14,0xBA4248)
    disc(c,cx,cy,11.3,0x171A1C)
    stroke(c,[CGPoint(x:cx+4,y:cy-8),CGPoint(x:cx+4,y:cy+8)],1.8,0xDAE0DF)
    disc(c,cx-3,cy+4.0,2.1,0xDAE0DF)
    stroke(c,[CGPoint(x:cx-7,y:cy-7),CGPoint(x:cx-2,y:cy),CGPoint(x:cx+2,y:cy+(lean ? 2 : 5))],2.2,0xDAE0DF)
    stroke(c,[CGPoint(x:cx-10,y:cy+10),CGPoint(x:cx+10,y:cy-10)],2.3,0xBA4248)
    label(c,title,51,9,w-67,h-19,0xEBECEB,font:"HelveticaNeue-Medium",align:0)
}
tile("door-hold","print",12,283,428,46) { c,w,h in doorNotice(c,w,h,"Do not hold doors",false) }
tile("door-lean","print",12,345,428,46) { c,w,h in doorNotice(c,w,h,"Do not lean on door",true) }
tile("priority","print",460,283,384,100) { c,w,h in
    printBackground(c,w,h)
    fill(c,3,h-6,w-6,2,0xD6D9D9)
    label(c,"Priority Seating",20,42,w-40,43,0xF5F5F1,font:"HelveticaNeue-Bold",align:0)
    label(c,"for persons with disabilities",20,10,w-40,24,0xE3E4E2,align:0)
}
tile("step","print",460,399,384,92) { c,w,h in
    fill(c,0,0,w,h,0xDFB627)
    for x in stride(from:0,to:Int(w),by:34) {
        stroke(c,[CGPoint(x:x,y:0),CGPoint(x:x+11,y:7)],5,0x2E2B23)
        stroke(c,[CGPoint(x:x,y:Int(h)-7),CGPoint(x:x+11,y:Int(h))],5,0x2E2B23)
    }
    label(c,"CAUTION",15,36,w-30,39,0x27241D,font:"HelveticaNeue-Bold")
    label(c,"Watch your step",15,12,w-30,20,0x332D20,font:"HelveticaNeue-Bold")
}

if closedEnds {
    tile("closed-end-warning","print",864,283,136,208) { c,w,h in
        fill(c,0,0,w,h,0xF5F3E9)
        let red: UInt32 = 0xBF2635
        let ink: UInt32 = 0x272A2A
        disc(c,w/2,135,49,red)
        disc(c,w/2,135,40,0xF5F3E9)
        fill(c,32,106,13,64,ink)
        fill(c,91,106,13,64,ink)
        disc(c,62,151,7,ink)
        stroke(c,[CGPoint(x:62,y:140),CGPoint(x:69,y:125),CGPoint(x:64,y:114)],6,ink)
        stroke(c,[CGPoint(x:32,y:170),CGPoint(x:102,y:101)],8,red)
        label(c,"DO NOT PASS",10,57,w-20,20,ink,font:"HelveticaNeue-Bold")
        label(c,"BETWEEN CARS",6,32,w-12,18,ink,font:"HelveticaNeue-Bold")
    }
}

func matrix(_ c: CGContext, _ w: Int, _ h: Int, step: Int, mask: Paint,
            colors: [(UInt8,UInt32)]) {
    let sample = canvas(w,h)
    mask(sample,CGFloat(w),CGFloat(h))
    let bytes = sample.data!.assumingMemoryBound(to: UInt8.self)
    for y in stride(from:step/2,to:h,by:step) {
        for x in stride(from:step/2,to:w,by:step) {
            let code = ((h-1-y)*w+x)*4
            var red = bytes[code]
            var green = bytes[code+1]
            for (dx,dy) in [(0,1),(0,-1),(1,0),(-1,0)] {
                let index = code+(dy*w+dx)*4
                red = max(red,bytes[index])
                green = max(green,bytes[index+1])
            }
            let sampleCode: UInt8 = red >= 110 ? 255 : (green > red+28 && green >= 46 ? 90 : (red >= 35 ? 27 : 0))
            if let match = colors.first(where:{ sampleCode >= $0.0 }) {
                disc(c,CGFloat(x)+0.5,CGFloat(y)+0.5,CGFloat(step)*0.42,match.1)
            }
        }
    }
}

func led(_ c: CGContext, _ w: CGFloat, _ h: CGFloat, _ title: String, _ hasBullet: Bool) {
    fill(c,0,0,w,h,0x0C1118)
    fill(c,3,3,w-6,h-6,0x101723)
    matrix(c,Int(w),Int(h),step:4,mask:{ m,tx,ty in
        fill(m,0,0,tx,ty,0)
        if hasBullet {
            disc(m,ty*0.57,ty*0.50,ty*0.37,0x00B000)
            label(m,route,ty*0.26,ty*0.24,ty*0.62,ty*0.53,0xFFFFFF,font:"HelveticaNeue-Bold")
        }
        let start = hasBullet ? ty*1.13 : tx*0.065
        label(m,title,start,ty*0.12,tx-start-tx*0.055,ty*0.76,0xFFFFFF,
              font:"HelveticaNeue-CondensedBold",align:hasBullet ? 0 : 0.5,tracking:3.0)
    },colors:[(216,0xE6F3FF),(70,closedEnds ? 0x69AFFF : 0x65D894),(16,0x4C647B),(0,0x151E29)])
}
tile("cab-route-\(route.lowercased())","display",12,265,154,154) { c,w,h in
    fill(c,0,0,w,h,0x0E141B)
    disc(c,w/2,h/2,w*0.485,0x142829)
    matrix(c,Int(w),Int(h),step:4,mask:{ m,tx,ty in
        fill(m,0,0,tx,ty,0)
        disc(m,tx/2,ty/2,tx*0.454,0x00B000)
        label(m,route,tx*0.12,ty*0.15,tx*0.75,ty*0.70,0xFFFFFF,font:"HelveticaNeue-Bold")
    },colors:[(216,0xECFFF8),(63,closedEnds ? 0x4D9CFF : 0x42DB91),(8,0x60847C)])
}
tile("cab-\(destinationKey)","display",182,265,320,72) { c,w,h in led(c,w,h,destination,false) }
if !closedEnds {
    tile("cab-church-av","display",182,353,320,72) { c,w,h in led(c,w,h,"CHURCH AV",false) }
}
tile("side-\(destinationKey)","display",518,265,476,76) { c,w,h in led(c,w,h,destination,true) }
tile("saloon-\(destinationKey)","display",518,357,476,57) { c,w,h in led(c,w,h,destination,true) }
if !closedEnds {
    tile("side-church-av","display",518,430,476,68) { c,w,h in led(c,w,h,"CHURCH AV",true) }
}

tile("fcsd-\(destinationKey)","display",12,12,1000,232) { c,w,h in
    fill(c,0,0,w,h,0x10171F)
    fill(c,6,6,w-12,h-12,0x12212B)
    fill(c,6,6,264,h-12,0x101B25)
    fill(c,269,22,2,h-44,0x344953)
    let green: UInt32 = closedEnds ? 0x58A6F3 : 0x7AD14F
    let white: UInt32 = 0xECF5F2
    disc(c,61,170,32,green)
    label(c,route,41,151,40,38,white,font:"HelveticaNeue-Bold")
    label(c,closedEnds ? "8 Av Express" : "Crosstown Local",25,96,226,28,white,align:0)
    label(c,closedEnds ? "to 207 St" : "to Court Sq",25,63,193,23,white,font:"HelveticaNeue",align:0)
    label(c,closedEnds ? "MANHATTAN" : "BROOKLYN  /  QUEENS",26,31,217,14,0xA4B8BF,align:0,tracking:3.0)
    label(c,"LAST STOP",308,169,223,22,green,font:"HelveticaNeue-Bold",align:0,tracking:2.5)
    label(c,closedEnds ? "Inwood–207 St" : "Court Sq",307,125,311,42,white,font:"HelveticaNeue-Medium",align:0)
    let row = [CGPoint(x:331,y:88),CGPoint(x:683,y:88),CGPoint(x:710,y:116),CGPoint(x:953,y:116)]
    stroke(c,row,8,green)
    disc(c,333,88,9,green)
    disc(c,333,88,4,0x10212C)
    disc(c,951,116,7,green)
    disc(c,951,116,3,0x10212C)
    if !closedEnds { label(c,"Transfer",312,39,94,15,0xB9CBD1,align:0) }
    for (index,route) in (closedEnds ? [] : ["E","M","7"]).enumerated() {
        let x = CGFloat(425+index*29)
        disc(c,x,48,11,[0x3569AA,0xD07833,0x8759A3][index])
        label(c,route,x-7,41,14,14,white,font:"HelveticaNeue-Bold")
    }
    label(c,closedEnds ? "Inwood" : "Court Square",753,149,201,23,white,align:1)
    label(c,closedEnds ? "MANHATTAN" : "QUEENS",794,70,160,17,0x9BB0B9,align:1,tracking:5.0)
}

save(printed.makeImage()!,"print.png")
save(displays.makeImage()!,"display.png")
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
try encoder.encode(tiles).write(to:output.appendingPathComponent("tiles.json"))
