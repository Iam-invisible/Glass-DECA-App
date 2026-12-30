//  Renders the app icon from the drawings in Glass-Award/.
//
//      swift Scripts/build_app_icon.swift
//
//  Writes the three 1024 pt icons in the asset catalog and the two copies the
//  Shop shows for the default icon. App Store icons may not carry an alpha
//  channel, so every file is written without one.

import AppKit

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let source = root.appendingPathComponent("Glass-Award")
let app = root.appendingPathComponent("LCVI DECA Study App")
let catalog = app.appendingPathComponent("Assets.xcassets/AppIcon.appiconset")

func canvas(_ pixels: Int) -> CGContext {
    guard let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { fatalError("Could not make a \(pixels) px canvas") }
    context.interpolationQuality = .high
    return context
}

/// Drawn at 4096 and scaled down, because the curve is cut with a mask and a
/// mask drawn straight at 120 px has a rough edge.
func render(_ name: String, to file: URL, pixels: Int) throws {
    guard let art = NSImage(contentsOf: source.appendingPathComponent(name + ".svg"))
    else { fatalError("Could not read \(name).svg") }
    let full = canvas(4096)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: full, flipped: false)
    art.draw(in: NSRect(x: 0, y: 0, width: 4096, height: 4096))
    var size = 4096
    var drawn = full.makeImage()!
    while size > pixels {
        size = max(pixels, size / 2)
        let next = canvas(size)
        next.draw(drawn, in: CGRect(x: 0, y: 0, width: size, height: size))
        drawn = next.makeImage()!
    }
    guard let png = NSBitmapImageRep(cgImage: drawn).representation(using: .png, properties: [:])
    else { fatalError("Could not draw \(name)") }
    try png.write(to: file)
    print("\(file.lastPathComponent)  \(pixels) px")
}

for name in ["AppIcon", "AppIconDark", "AppIconTinted"] {
    try render(name, to: catalog.appendingPathComponent(name + ".png"), pixels: 1024)
}
for scale in [2, 3] {
    try render("AppIcon", to: app.appendingPathComponent("AppIconDefaultPreview@\(scale)x.png"), pixels: 60 * scale)
}
