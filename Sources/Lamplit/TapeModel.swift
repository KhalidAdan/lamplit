import SceneKit
import UIKit

/// A video cassette in its box, as it stands on a shelf: a printed cardboard slipcase, its corners crisp and its ink a
/// little glossy; or a plastic clamshell, rounder at the edges and shiny all over. Laid out as `BookModel` lays out a
/// book, so the shelf, the hand and the cover treat it alike: T thick (the spine's width), H tall, D deep (a cover's
/// width); the spine faces +z, the back cover's outer face is x = 0, the front cover's x = T, and it stands on y = 0.
public enum TapeModel {
    /// How deep a tape's box is, as a part of its height: a slipcase is 104 by 188 mm, a clamshell 128 by 205.
    public static func depthRatio(clamshell: Bool) -> CGFloat { clamshell ? 128.0 / 205 : 104.0 / 188 }

    public static func make(T: CGFloat, H: CGFloat, D: CGFloat, look: BookLook, clamshell: Bool) -> SCNNode {
        // Edges rounded just enough to catch a line of the lamp: a card sleeve's softened by handling, a clamshell's moulded.
        let box = SCNBox(width: T, height: H, length: D, chamferRadius: clamshell ? min(3, T * 0.09) : min(1.2, T * 0.04))
        let rough: CGFloat = clamshell ? 0.14 : 0.4
        // Printed card is semi-gloss, a thin sheen over the ink; a clamshell is clear plastic over its paper, glossy all over.
        let print = { (contents: Any) -> SCNMaterial in
            let m = BookModel.material(contents, rough: rough as NSNumber)
            m.clearCoat.contents = clamshell ? 1.0 : 0.35
            m.clearCoatRoughness.contents = clamshell ? 0.04 : 0.28
            return m
        }

        let spine = print(look.spine)
        if let place = look.spinePlace { spine.diffuse.contentsTransform = place }
        let front = print(look.front)
        front.name = BookModel.frontBoard
        let side = print(look.cloth)
        let back = print(look.cloth.darker(0.82))
        // A slipcase is open at its foot, where the cassette's black plastic shows.
        let foot = clamshell ? side : BookModel.material(UIColor(white: 0.06, alpha: 1), rough: 0.35 as NSNumber)
        // SCNBox's faces, in its order: +z, +x, -z, -x, +y, -y.
        box.materials = [spine, front, side, back, side, foot]

        let shape = SCNNode(geometry: box)
        shape.position = SCNVector3(Float(T / 2), Float(H / 2), Float(-D / 2))
        shape.castsShadow = true
        let node = SCNNode()
        node.addChildNode(shape)
        return node
    }
}
