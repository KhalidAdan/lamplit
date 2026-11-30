import SceneKit
import UIKit

/// A video cassette in its box, as it stands on a shelf: a printed cardboard slipcase, its corners crisp and its ink a
/// little glossy; or a plastic clamshell, rounder at the edges and shiny all over. Laid out as `BookModel` lays out a
/// book, so the shelf, the hand and the cover treat it alike: T thick (the spine's width), H tall, D deep (a cover's
/// width); the spine faces +z, the back cover's outer face is x = 0, the front cover's x = T, and it stands on y = 0.
public enum TapeModel {
    /// How deep a tape's box is, as a part of its height: a slipcase is 104 by 188 mm, a clamshell 128 by 205.
    public static func depthRatio(clamshell: Bool) -> CGFloat { clamshell ? 128.0 / 205 : 104.0 / 188 }

    /// The name of the back cover's material, for painting the back of the box on it (`TurnedOver`).
    public static let backBoard = "back board"

    /// `wear` (0 to 1) rounds a card sleeve's corners as handling does; `wrapped` puts it in the shop's plastic: a thin
    /// glossy skin over everything, crinkled, so the lamp catches it in broken lines.
    public static func make(T: CGFloat, H: CGFloat, D: CGFloat, look: BookLook, clamshell: Bool, wear: CGFloat = 0.5, wrapped: Bool = false) -> SCNNode {
        // Edges rounded just enough to catch a line of the lamp: a card sleeve's softened by handling, a clamshell's moulded.
        let soft = min(max(wear, 0), 1)
        let box = SCNBox(width: T, height: H, length: D,
                         chamferRadius: clamshell ? min(3, T * 0.09) : min(0.6 + 1.6 * soft, T * (0.02 + 0.06 * soft)))
        let rough: CGFloat = clamshell ? 0.14 : 0.4
        // Printed card is semi-gloss, a thin sheen over the ink; a clamshell is clear plastic over its paper, glossy all over.
        let print = { (contents: Any) -> SCNMaterial in
            let m = BookModel.material(contents, rough: rough as NSNumber)
            m.clearCoat.contents = clamshell ? 1.0 : 0.35
            m.clearCoatRoughness.contents = clamshell ? 0.04 : 0.28
            if wrapped { Self.wrap(m) }
            return m
        }

        let spine = print(look.spine)
        if let place = look.spinePlace { spine.diffuse.contentsTransform = place }
        let front = print(look.front)
        front.name = BookModel.frontBoard
        let side = print(look.cloth)
        let back = print(look.cloth.darker(0.82))
        back.name = backBoard
        // A slipcase is open at its foot, where the cassette's black plastic shows.
        let foot = clamshell ? side : BookModel.material(UIColor(white: 0.06, alpha: 1), rough: 0.35 as NSNumber)
        if wrapped, !clamshell { Self.wrap(foot) }
        // SCNBox's faces, in its order: +z, +x, -z, -x, +y, -y.
        box.materials = [spine, front, side, back, side, foot]

        let shape = SCNNode(geometry: box)
        shape.position = SCNVector3(Float(T / 2), Float(H / 2), Float(-D / 2))
        shape.castsShadow = true
        let node = SCNNode()
        node.addChildNode(shape)
        return node
    }

    /// Shrink-wrap over a material: a near-mirror skin whose surface is crinkled (`crinkles`).
    static func wrap(_ m: SCNMaterial) {
        m.clearCoat.contents = 1.0
        m.clearCoatRoughness.contents = 0.03
        m.clearCoatNormal.contents = crinkles
        m.clearCoatNormal.wrapS = .repeat
        m.clearCoatNormal.wrapT = .repeat
        // Large and gentle: crinkles finer than the screen's pixels glitter instead of shining.
        m.clearCoatNormal.contentsTransform = SCNMatrix4MakeScale(0.4, 1, 1)
        m.clearCoatNormal.intensity = 0.45
    }

    /// The wrap's creases as a normal map: folded ridges at random angles, sharp at their crests, tiling without a seam
    /// (each is a whole number of waves across the tile). Made once.
    static let crinkles: CGImage = {
        let n = 128
        var s: UInt32 = 0x5eed
        func next() -> Double { s = s &* 1_664_525 &+ 1_013_904_223; return Double(s >> 8 & 0xffff) / 65535 }
        let waves = (0..<14).map { _ -> (fx: Double, fy: Double, phase: Double, height: Double) in
            (Double(Int(next() * 5) - 2), Double(Int(next() * 5) - 2), next() * 2 * .pi, 0.3 + next() * 0.7)
        }.filter { $0.fx != 0 || $0.fy != 0 }
        var height = [Double](repeating: 0, count: n * n)
        for y in 0..<n {
            for x in 0..<n {
                var h = 0.0
                for w in waves {
                    let v = 1 - abs(sin(2 * .pi * (w.fx * Double(x) + w.fy * Double(y)) / Double(n) + w.phase))
                    h += w.height * pow(v, 6)
                }
                height[y * n + x] = h
            }
        }
        var rgba = [UInt8](repeating: 255, count: n * n * 4)
        for y in 0..<n {
            for x in 0..<n {
                let dx = height[y * n + (x + 1) % n] - height[y * n + (x + n - 1) % n]
                let dy = height[((y + 1) % n) * n + x] - height[((y + n - 1) % n) * n + x]
                var nx = -dx * 1.6, ny = -dy * 1.6, nz = 1.0
                let len = (nx * nx + ny * ny + nz * nz).squareRoot()
                nx /= len; ny /= len; nz /= len
                let i = (y * n + x) * 4
                rgba[i] = UInt8((nx * 0.5 + 0.5) * 255); rgba[i + 1] = UInt8((ny * 0.5 + 0.5) * 255); rgba[i + 2] = UInt8((nz * 0.5 + 0.5) * 255)
            }
        }
        let ctx = CGContext(data: &rgba, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        return ctx.makeImage()!
    }()
}
