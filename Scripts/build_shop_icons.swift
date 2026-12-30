//  Renders the Shop's paid app icons: the pane G and the word "Glass", each in
//  the same seven colours.
//
//      swift Scripts/build_shop_icons.swift
//
//  The two marks are Glass-Award/Glass_G_white.svg and Glass_word_white.svg.
//  Icon IDs are stored on students' phones, so a file keeps its old name
//  ("Michroma" for the G, "Instrument" for the word) whatever it now shows.
//  The free award icon is drawn by Scripts/build_app_icon.swift.

import AppKit

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let app = root.appendingPathComponent("LCVI DECA Study App")

/// The award icon's five blues, and the same five turned to each hue at close
/// to the same lightness. Amber and teal are lifted, or they turn to mud.
/// Order: the four stops down the page, then the glow at the right.
let colours: [(name: String, stops: [String])] = [
    ("White",   []),
    ("Ruby",    ["#2B0008", "#5B001A", "#AE023B", "#E52F5A", "#F56379"]),
    ("Amber",   ["#261200", "#543000", "#A46300", "#D88301", "#EE9101"]),
    ("Emerald", ["#001909", "#00391E", "#017342", "#049E5D", "#04BB6F"]),
    ("Teal",    ["#00181B", "#00393F", "#02747D", "#019DAA", "#06B6C4"]),
    ("Blue",    ["#020A2E", "#061B63", "#0E3DBE", "#2A66EE", "#568CFF"]),
    ("Violet",  ["#16052B", "#340D5D", "#6A24B3", "#8F4EE2", "#A877F2"]),
]

struct Mark {
    let label: String, file: String, path: String, place: String
}

func path(in file: String) -> String {
    guard let svg = try? String(contentsOf: root.appendingPathComponent("Glass-Award/\(file)"), encoding: .utf8),
          let start = svg.range(of: "<path d=\"")?.upperBound
    else { fatalError("Could not read \(file)") }
    return String(svg[start...].prefix { $0 != "\"" })
}

let marks = [
    Mark(label: "G", file: "AppIconMichroma", path: path(in: "Glass_G_white.svg"), place: ""),
    Mark(label: "Glass", file: "AppIconInstrument", path: path(in: "Glass_word_white.svg"),
         place: "translate(92 412.9) scale(.35632)"),
]

/// The page, top to bottom.
func page(_ stops: [(Double, String)]) -> String {
    "<linearGradient id='page' x1='0' y1='0' x2='0' y2='1'>"
        + stops.map { "<stop offset='\($0.0)' stop-color='\($0.1)'/>" }.joined() + "</linearGradient>"
}

func drawing(_ mark: Mark, _ colour: (name: String, stops: [String])) -> NSImage {
    let fill = { (id: String) in "<rect width='1024' height='1024' fill='url(#\(id))'/>" }
    var defs = "", ground = fill("page"), ink = "#fff"
    if colour.name == "White" {
        defs = page([(0, "#FFFFFF"), (1, "#DCE6FF")])
        ink = "#0E3DBE"
    } else {
        defs = page(Array(zip([0, 0.22, 0.58, 1], colour.stops)))
            + "<radialGradient id='glow' gradientUnits='userSpaceOnUse' cx='901' cy='348' r='614'>"
            + "<stop offset='0' stop-color='\(colour.stops[4])' stop-opacity='.42'/>"
            + "<stop offset='1' stop-color='\(colour.stops[4])' stop-opacity='0'/></radialGradient>"
        ground += fill("glow")
    }
    let svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 1024 1024'><defs>\(defs)</defs>\(ground)"
        + "<g transform='\(mark.place)'><path d='\(mark.path)' fill='\(ink)' fill-rule='evenodd'/></g></svg>"
    guard let image = NSImage(data: Data(svg.utf8)) else { fatalError("Could not draw \(mark.label) \(colour.name)") }
    return image
}

func canvas(_ width: Int, _ height: Int) -> CGContext {
    // No alpha channel, which an app icon may not have.
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { fatalError("Could not make a canvas") }
    context.interpolationQuality = .high
    return context
}

/// Drawn large and halved down, so the thin cuts in the letters stay clean.
func render(_ art: NSImage, pixels: Int) -> CGImage {
    var size = 1440
    let full = canvas(size, size)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: full, flipped: false)
    art.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
    var drawn = full.makeImage()!
    while size > pixels {
        size = max(pixels, size / 2)
        let next = canvas(size, size)
        next.draw(drawn, in: CGRect(x: 0, y: 0, width: size, height: size))
        drawn = next.makeImage()!
    }
    return drawn
}

func save(_ image: CGImage, to file: URL) throws {
    guard let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { fatalError("Could not write \(file.lastPathComponent)") }
    try png.write(to: file)
}

let sheet = canvas(1502, 448)
sheet.setFillColor(CGColor(gray: 0.95, alpha: 1))
sheet.fill(CGRect(x: 0, y: 0, width: 1502, height: 448))
for (row, mark) in marks.enumerated() {
    for (column, colour) in colours.enumerated() {
        let art = drawing(mark, colour)
        for scale in [2, 3] {
            try save(render(art, pixels: 60 * scale),
                     to: app.appendingPathComponent("\(mark.file)\(colour.name)@\(scale)x.png"))
        }
        let tile = CGRect(x: 24 + column * 210, y: 236 - row * 212, width: 180, height: 180)
        sheet.saveGState()
        sheet.addPath(CGPath(roundedRect: tile, cornerWidth: 40, cornerHeight: 40, transform: nil))
        sheet.clip()
        sheet.draw(render(art, pixels: 180), in: tile)
        sheet.restoreGState()
    }
}
try save(sheet.makeImage()!, to: root.appendingPathComponent("GeneratedAssets/ShopIconsPreview.png"))
print("Rendered \(marks.count * colours.count) Shop icons")
