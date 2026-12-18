// Presentation background: the app's random line pattern (Onboarding/SeededBackground.swift) as a
// 1920×1080 PNG, with the riso grain (Shared/RisoGrain.swift) over it.
//
// Run:  swift make_presentation_background.swift [out.png] [seed] [mesh]
// Fourth argument: a title (e.g. "Take a trek") in BS Abriko, 128 px, in paper (the colour of the
// gaps between the stripes) with a 19 px border filled with its own mesh gradient, a different
// one from the background's, so it contrasts.
// Add `mesh` as the third argument for the colour-sweep version: the blue/orange/pink mesh
// gradient (Onboarding/ColourSweep.swift, SweepMesh.random()) in the beige between the stripes,
// as at the middle of a sweep, when the whole screen is coloured. Without it the beige is plain.
// Third argument `columns` (instead of `mesh`) makes the three-column slide, each column with its own
// stripe pattern: Cardio, Strength and
// Practice, each column flat in its ink (blue, orange, magenta) with the stripes in paper over all
// three, and each name set like the title (96 px) but with a flat border in the column's ink (no gradient).
// Same seed = same pattern; leave the seed off for a new random one (it is printed).
// The pattern is drawn on a 960×540 canvas and doubled, so stripes are 2× their size on a phone.
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

struct Recipe { var angle, turn, distance, shift: CGFloat }
// Same loop as StripeRecipe.cycle.
let cycle: [Recipe] = [
    Recipe(angle: 45, turn: 45, distance: 600, shift: 250), Recipe(angle: 50, turn: 50, distance: 590, shift: 260),
    Recipe(angle: 58, turn: 55, distance: 580, shift: 270), Recipe(angle: 68, turn: 45, distance: 600, shift: 230),
    Recipe(angle: 80, turn: 35, distance: 640, shift: 150), Recipe(angle: 92, turn: 15, distance: 700, shift: 60),
    Recipe(angle: 104, turn: -20, distance: 700, shift: -60), Recipe(angle: 116, turn: -40, distance: 650, shift: -150),
    Recipe(angle: 126, turn: -50, distance: 600, shift: -240), Recipe(angle: 130, turn: -55, distance: 580, shift: -270),
    Recipe(angle: 120, turn: -45, distance: 600, shift: -220), Recipe(angle: 104, turn: -20, distance: 680, shift: -100),
    Recipe(angle: 86, turn: 12, distance: 700, shift: 30), Recipe(angle: 66, turn: 30, distance: 650, shift: 150),
]

struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

let args = CommandLine.arguments
let outPath = args.count > 1 ? args[1] : "presentation-background.png"
let seed = args.count > 2 ? UInt64(args[2]) ?? 1 : UInt64.random(in: 1...999_999)
let withMesh = args.count > 3 && args[3] == "mesh"
let columns = args.count > 3 && args[3] == "columns"
// Fourth argument: a title to set over the pattern (see the end of the stripes section).
let title: String? = args.count > 4 ? args[4] : nil
var rng = SplitMix64(state: seed)

// A random point on the loop: between two neighbouring recipes.
let pos = Double.random(in: 0..<Double(cycle.count), using: &rng)
let i0 = Int(pos), f = CGFloat(pos - Double(i0))
let a = cycle[i0], b = cycle[(i0 + 1) % cycle.count]
func mix(_ x: CGFloat, _ y: CGFloat) -> CGFloat { x + (y - x) * f }
let recipe = Recipe(angle: mix(a.angle, b.angle), turn: mix(a.turn, b.turn),
                    distance: mix(a.distance, b.distance), shift: mix(a.shift, b.shift))
print("seed \(seed)  angle \(recipe.angle)  turn \(recipe.turn)  distance \(recipe.distance)  shift \(recipe.shift)")

let W = 960.0, H = 540.0, scale = 2.0
let pxW = Int(W * scale), pxH = Int(H * scale)
let paper = (r: 1.0, g: 0xFB / 255.0, b: 0xF4 / 255.0)
let cream = (r: 1.0, g: 0xF4 / 255.0, b: 0xE1 / 255.0)

let ctx = CGContext(data: nil, width: pxW, height: pxH, bitsPerComponent: 8, bytesPerRow: pxW * 4,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.translateBy(x: 0, y: CGFloat(pxH)); ctx.scaleBy(x: scale, y: -scale)   // top-left origin, points
ctx.setFillColor(red: cream.r, green: cream.g, blue: cream.b, alpha: 1)
ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
// The three inks (Layer.startingLayers): Cardio blue, Strength orange, Practice magenta.
let columnNames = ["Cardio", "Strength", "Practice"]
let columnInks: [(r: Double, g: Double, b: Double)] = [
    (0x1E / 255.0, 0x23 / 255.0, 0xA3 / 255.0), (0xFD / 255.0, 0x71 / 255.0, 0x4D / 255.0), (0xF9 / 255.0, 0x09 / 255.0, 0x9F / 255.0)]
if columns {
    for (i, ink) in columnInks.enumerated() {
        ctx.setFillColor(red: ink.r, green: ink.g, blue: ink.b, alpha: 1)
        ctx.fill(CGRect(x: W / 3 * Double(i), y: 0, width: W / 3, height: H))
    }
}

// --- Colour sweep: same maths as SweepMesh.random() ---
/// A random blue/orange/pink mesh, `w` × `h` points, as at the middle of a sweep: the area sits on
/// the band's fully coloured middle (the band is 2.6× as tall as the area; rows at 0, 30%, 70%, 100%).
func makeMesh(_ w: Double, _ h: Double, _ rng: inout SplitMix64, orangeLeads: Bool = false) -> CGImage {
    func rand(_ r: ClosedRange<Float>) -> Float { Float.random(in: r, using: &rng) }
    let columns = 5, rows = 4
    let rowY: [Float] = [0, 0.30, 0.70, 1]
    var points: [SIMD2<Float>] = []
    for (row, y) in rowY.enumerated() {
        for column in 0..<columns {
            let x = Float(column) / Float(columns - 1)
            let nudgeX = (column == 0 || column == columns - 1) ? 0 : rand(-0.06...0.06)
            let nudgeY = (row == 0 || row == rows - 1) ? 0 : rand(-0.05...0.05)
            points.append([x + nudgeX, y + nudgeY])
        }
    }
    let pink = Color(red: 0xF9 / 255.0, green: 0x09 / 255.0, blue: 0x9F / 255.0)
    let orange = Color(red: 0xFD / 255.0, green: 0x71 / 255.0, blue: 0x4D / 255.0)
    let blue = Color(red: 0x1E / 255.0, green: 0x23 / 255.0, blue: 0xA3 / 255.0)
    // 7 pink, 2 orange, 1 blue over the ten fully coloured points, shuffled. (For the title, the
    // 7 and the 2 trade places: 7 orange, 2 pink, so it stands out from the pink background.)
    let mix = orangeLeads ? Array(repeating: orange, count: 7) + [pink, pink, blue]
                          : Array(repeating: pink, count: 7) + [orange, orange, blue]
    let middle = mix.shuffled(using: &rng)
    let upper = Array(middle[0..<columns]), lower = Array(middle[columns...])
    let colours = upper.map { $0.opacity(0) } + upper + lower + lower.map { $0.opacity(0) }
    let band = MeshGradient(width: columns, height: rows, points: points, colors: colours)
        .frame(width: w, height: h * 2.6)
        .frame(width: w, height: h)   // centred: the band's coloured middle
        .clipped()
    return MainActor.assumeIsolated {
        let renderer = ImageRenderer(content: band)
        renderer.scale = scale
        return renderer.cgImage!
    }
}

/// Draws an image upright into `rect` (the context is flipped to a top-left origin).
func drawUpright(_ image: CGImage, in rect: CGRect) {
    ctx.saveGState()
    ctx.translateBy(x: 0, y: rect.minY + rect.maxY); ctx.scaleBy(x: 1, y: -1)
    ctx.draw(image, in: rect)
    ctx.restoreGState()
}
if withMesh { drawUpright(makeMesh(W, H, &rng), in: CGRect(x: 0, y: 0, width: W, height: H)) }

// --- Stripes: same maths as BendStripes ---
let gap = 47 / CGFloat(2).squareRoot(), clearance: CGFloat = 40, legLength: CGFloat = 3000
/// Draws one stripe pattern as if `area` were the whole screen, clipped to it.
func drawStripes(_ recipe: Recipe, in area: CGRect) {
    let screenRadius = CGFloat((area.width * area.width + area.height * area.height).squareRoot() / 2)
    let distance = max(recipe.distance, screenRadius + clearance)
    let shift = min(max(recipe.shift, -distance / 2), distance / 2)
    let turnRad = recipe.turn * .pi / 180
    let side: CGFloat = turnRad >= 0 ? 1 : -1
    let midAngle = (recipe.angle + recipe.turn / 2) * .pi / 180
    let along = CGPoint(x: cos(midAngle), y: sin(midAngle))
    let inside = CGPoint(x: -sin(midAngle) * side, y: cos(midAngle) * side)
    let centre = CGPoint(x: area.midX + inside.x * distance + along.x * shift,
                         y: area.midY + inside.y * distance + along.y * shift)
    let reach = (distance * distance + shift * shift).squareRoot()
    let firstK = Int(((reach - screenRadius - distance) / gap).rounded(.down)) - 1
    let lastK = Int(((reach + screenRadius - distance) / gap).rounded(.up)) + 1
    let centreToMiddle = atan2(-inside.y, -inside.x)
    let halfTurn = abs(turnRad) / 2
    let steps = max(2, Int((abs(turnRad) / (1.5 * .pi / 180)).rounded(.up)))

    ctx.saveGState()
    ctx.clip(to: area)
    ctx.setStrokeColor(red: paper.r, green: paper.g, blue: paper.b, alpha: 1)
    ctx.setLineWidth(10)
    for k in firstK...lastK {
        let radius = distance + CGFloat(k) * gap
        guard radius > 1 else { continue }
        func onArc(_ t: CGFloat) -> (p: CGPoint, h: CGPoint) {
            let th = centreToMiddle + side * t
            return (CGPoint(x: centre.x + radius * cos(th), y: centre.y + radius * sin(th)),
                    CGPoint(x: -side * sin(th), y: side * cos(th)))
        }
        let s = onArc(-halfTurn), e = onArc(halfTurn)
        ctx.move(to: CGPoint(x: s.p.x - s.h.x * legLength, y: s.p.y - s.h.y * legLength))
        ctx.addLine(to: s.p)
        for i in 1...steps { ctx.addLine(to: onArc(-halfTurn + 2 * halfTurn * CGFloat(i) / CGFloat(steps)).p) }
        ctx.addLine(to: CGPoint(x: e.p.x + e.h.x * legLength, y: e.p.y + e.h.y * legLength))
        ctx.strokePath()
    }
    ctx.restoreGState()
}
if columns {
    // Each column gets its own pattern: three recipes well apart on the loop (0, 4.5 and 8.5 steps from a random start), so they differ.
    for i in 0..<3 {
        let at = (pos + [0, 4.5, 8.5][i]).truncatingRemainder(dividingBy: Double(cycle.count))
        let j = Int(at), t = CGFloat(at - Double(j))
        let p = cycle[j], q = cycle[(j + 1) % cycle.count]
        func lerp(_ x: CGFloat, _ y: CGFloat) -> CGFloat { x + (y - x) * t }
        let r = Recipe(angle: lerp(p.angle, q.angle), turn: lerp(p.turn, q.turn),
                       distance: lerp(p.distance, q.distance), shift: lerp(p.shift, q.shift))
        print("\(columnNames[i]): angle \(Int(r.angle))  turn \(Int(r.turn))")
        drawStripes(r, in: CGRect(x: W / 3 * Double(i), y: 0, width: W / 3, height: H))
    }
} else {
    drawStripes(recipe, in: CGRect(x: 0, y: 0, width: W, height: H))
}

// --- Title: BS Abriko 128 px (64 pt on this canvas), paper letters, 19 px border outside them
// painted with a mesh of its own (a different random one from the background's). ---
func drawTitle(_ title: String, centreX: Double, points: CGFloat = 64, flatBorder: (r: Double, g: Double, b: Double)?) {
    let fontURL = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("Fonts/BSAbrikoTRIAL-Sunshine.otf").standardized
    guard let descriptor = (CTFontManagerCreateFontDescriptorsFromURL(fontURL as CFURL) as? [CTFontDescriptor])?.first
    else { fatalError("Can't load \(fontURL.path)") }
    let font = CTFontCreateWithFontDescriptor(descriptor, points, nil)
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: title, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): font]))
    let glyphs = CGMutablePath()
    for run in (CTLineGetGlyphRuns(line) as! [CTRun]) {
        let runFont = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
        for i in 0..<CTRunGetGlyphCount(run) {
            var glyph = CGGlyph(), position = CGPoint()
            CTRunGetGlyphs(run, CFRange(location: i, length: 1), &glyph)
            CTRunGetPositions(run, CFRange(location: i, length: 1), &position)
            if let outline = CTFontCreatePathForGlyph(runFont, glyph, nil) {
                glyphs.addPath(outline, transform: CGAffineTransform(translationX: position.x, y: position.y))
            }
        }
    }
    // Glyph paths are y-up; flip into the canvas and centre the letters' box on the slide.
    let box = glyphs.boundingBoxOfPath
    var place = CGAffineTransform(scaleX: 1, y: -1)
        .concatenating(CGAffineTransform(translationX: centreX - box.midX, y: H / 2 + box.midY))
    let path = glyphs.copy(using: &place)!
    let area = path.boundingBoxOfPath

    // The border carries the gradient: clip to the stroked outline and paint the mesh into it.
    // (The stroke is centred, 19 px wide outside plus 19 px inside; the paper letters cover the inside.)
    var titleRng = SplitMix64(state: UInt64(ProcessInfo.processInfo.environment["TITLE_SEED"] ?? "") ?? seed &+ 777)
    let reach = CGFloat(19)
    let strokeArea = area.insetBy(dx: -reach, dy: -reach)
    print("\(title): letters \(Int(area.width * scale)) px wide, with border \(Int((area.width + reach) * scale)) px")
    ctx.saveGState()
    ctx.addPath(path)
    ctx.setLineWidth(reach)                     // centred on the edge: 9.5 pt = 19 px outside
    ctx.setLineJoin(.round)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    if let flat = flatBorder {
        ctx.setFillColor(red: flat.r, green: flat.g, blue: flat.b, alpha: 1)
        ctx.fill(strokeArea)
    } else {
        drawUpright(makeMesh(strokeArea.width, strokeArea.height, &titleRng), in: strokeArea)
    }
    ctx.restoreGState()

    // The letters are the colour of the gaps between the stripes (paper).
    ctx.saveGState()
    ctx.addPath(path)
    ctx.setFillColor(red: paper.r, green: paper.g, blue: paper.b, alpha: 1)
    ctx.fillPath()
    ctx.restoreGState()
}
if let title { drawTitle(title, centreX: W / 2, flatBorder: nil) }
if columns {
    for (i, name) in columnNames.enumerated() {
        drawTitle(name, centreX: W / 3 * (Double(i) + 0.5), points: 48, flatBorder: columnInks[i])
    }
}

// --- Riso grain: same recipe as RisoGrain.makeMask (coverage .78, speckle .07, blotch .2), one
// texel per point (2 px), 18×10 blotch cells; paper shows through where coverage < 1. ---
let gw = Int(W), gh = Int(H), cellsX = 16, cellsY = 9
let grid = (0...cellsY).map { _ in (0...cellsX).map { _ in Double.random(in: 0...1, using: &rng) } }
func smooth(_ t: Double) -> Double { t * t * (3 - 2 * t) }
let pixels = ctx.data!.assumingMemoryBound(to: UInt8.self)
for py in 0..<pxH {
    for px in 0..<pxW {
        let x = px / 2, y = py / 2
        let fx = Double(x) / Double(gw) * Double(cellsX), fy = Double(y) / Double(gh) * Double(cellsY)
        let ix = min(Int(fx), cellsX - 1), iy = min(Int(fy), cellsY - 1)
        let tx = smooth(fx - Double(ix)), ty = smooth(fy - Double(iy))
        let top = grid[iy][ix] * (1 - tx) + grid[iy][ix + 1] * tx
        let bottom = grid[iy + 1][ix] * (1 - tx) + grid[iy + 1][ix + 1] * tx
        let blotch = top * (1 - ty) + bottom * ty
        // Speckle is per texel, so hash the texel (not the pixel) to keep it 2 px grain.
        var h = SplitMix64(state: seed &* 31 &+ UInt64(y * gw + x))
        let speckle = Double(h.next() >> 11) / Double(1 << 53)
        let cov = max(0, min(1, 0.78 + 0.07 * (speckle - 0.5) + 0.2 * (blotch - 0.5)))
        let o = (py * pxW + px) * 4
        let bg = [paper.r, paper.g, paper.b].map { $0 * 255 }
        for c in 0..<3 { pixels[o + c] = UInt8(Double(pixels[o + c]) * cov + bg[c] * (1 - cov)) }
    }
}

let url = URL(fileURLWithPath: outPath)
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
precondition(CGImageDestinationFinalize(dest))
print("wrote \(outPath) \(pxW)×\(pxH)")
