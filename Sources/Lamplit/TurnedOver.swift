import SceneKit
import UIKit

/// A tape turned over in your hands to read the back of its box. Taken from where it stands in front of the shelf with
/// its cover to you (`ShelfRow.present`), it's brought up close enough to read across a room and turned past its spine
/// until its back is square-on; then turned back to its cover and handed back to the shelf, or lowered, on its way to
/// the VCR. Its own scene, drawn over the room in a clear view: a shelf's view is only a shelf high, and the back has
/// to be held up larger than that to be read from a sofa.
public final class TurnedOver {
    public let scene = SCNScene()
    public let camera = SCNNode()
    public weak var view: SCNView?
    /// The tape in your hands, if it's up.
    private var tape: SCNNode?
    private weak var row: ShelfRow?
    /// Where it came from, on the screen: its cover's place in front of the shelf.
    private var from: CGRect = .zero
    private var thickness: CGFloat = 0
    private var height: CGFloat = 0
    /// Each movement's number, so one that's been overtaken doesn't finish what the next began.
    private var movement = 0
    /// The lens: a little longer than the eye's, as the shelf's is, so the box isn't drawn out of shape so close.
    private static let fov: CGFloat = 22
    /// Held a little short of square-on, as no one holds a box quite flat to their eyes: its edge shows, and it's a box.
    private static let turn = CGFloat.pi - 0.11

    public init() {
        let cam = SCNCamera()
        cam.fieldOfView = Self.fov
        cam.zNear = 5
        cam.zFar = 50_000
        grade(cam)
        // Drawn over the room, the print's bloom, grain and darkened corners would spill past the tape onto it.
        cam.bloomIntensity = 0
        cam.vignettingIntensity = 0
        cam.grainIntensity = 0
        camera.camera = cam
        scene.rootNode.addChildNode(camera)
    }

    /// Up in your hands, or turning.
    public var isUp: Bool { tape != nil }

    /// The tape in your hand made ready ahead of the press, away from the main thread: its box built and dressed, its
    /// back on it, and its textures and shaders readied for drawing, so turning it over starts the moment it's asked.
    private var prepared: (id: String, node: SCNNode, back: Bool)?
    private var preparing = 0
    private let queue = DispatchQueue(label: "lamplit.turned-over", qos: .userInitiated)

    /// Make the tape in your hand ready to turn over: `cover` on its front, and `back` (as `turnOver` takes it) once
    /// it's drawn; call again when it is. `to` is where it'll be held up, in this view's points.
    public func ready(_ it: ShelfItem, cover: CGImage?, back: UIImage?, to: CGRect, k: CGFloat, scale: CGFloat) {
        guard case .tape = it.book.form else { return }
        preparing += 1
        let mine = preparing, s = Self.fineness(it, to, scale)
        measure(it)
        // The light it'll be read by, hung now, so it's drawn under it from the first frame.
        if tape == nil { hangLight(at: place(to), height: it.h) }
        queue.async { [weak self] in
            let node = Self.build(it, cover: cover, back: back, k: k, scale: s)
            DispatchQueue.main.async {
                guard let self, self.preparing == mine else { return }
                self.prepared = (it.id, node, back != nil)
                self.view?.prepare([node], completionHandler: nil)
            }
        }
    }

    /// Take the tape in your hand from the shelf's picture (`row`) and turn it over: its back (`back`, drawn as wide as
    /// the box is deep and as tall as it is tall) comes round square-on, filling `to`, in this view's points. `cover` is
    /// on its front as it turns; `scale`, the screen's pixels to a point. Made ready ahead (`ready`), it starts at once.
    public func turnOver(_ it: ShelfItem, from row: ShelfRow, cover: CGImage?, back: UIImage, to: CGRect, k: CGFloat, scale: CGFloat) {
        guard let view, case .tape = it.book.form, let start = row.coverInHand(in: view) else { return }
        drop()
        let node = measured("turning a tape over") { () -> SCNNode in
            if let p = prepared, p.id == it.id, p.back { return p.node }
            return Self.build(it, cover: cover, back: back, k: k, scale: Self.fineness(it, to, scale))
        }
        self.row = row
        from = start
        measure(it)
        node.position = place(start)
        node.eulerAngles = SCNVector3(0, -Float.pi / 2, 0)
        scene.rootNode.addChildNode(node)
        tape = node
        hangLight(at: place(to), height: it.h)

        // The hand has it once this view has drawn it, and not before, so it's never in neither place.
        movement += 1
        let mine = movement
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self, weak row] in
            guard let self, self.movement == mine else { return }
            row?.handOver(true)
        }
        let up = SCNAction.group([.rotateBy(x: 0, y: Self.turn, z: 0, duration: 0.62), .move(to: place(to), duration: 0.62)])
        up.timingMode = .easeInEaseOut
        node.runAction(up)
        playBriefly(view, 0.75)
    }

    /// The box's measure, for placing it.
    private func measure(_ it: ShelfItem) {
        thickness = it.spine.width
        height = it.h
    }

    /// How finely its art is drawn: as fine as it will be seen, held up close, and no larger than a large texture.
    private static func fineness(_ it: ShelfItem, _ to: CGRect, _ scale: CGFloat) -> CGFloat {
        min(4096 / it.h, max(scale, to.height / it.h * scale))
    }

    /// The tape, as the shelf has it but drawn finer: its cover on its front, the back of its box worn as its front is,
    /// by the same hands, and drawn on by the same sister. Turned about its own middle. Made on any thread.
    private static func build(_ it: ShelfItem, cover: CGImage?, back: UIImage?, k: CGFloat, scale s: CGFloat) -> SCNNode {
        let b = it.book
        let clamshell: Bool
        if case .tape(let c) = b.form { clamshell = c } else { clamshell = false }
        let T = it.spine.width, H = it.h, D = (H * TapeModel.depthRatio(clamshell: clamshell)).rounded()
        let front = picture(D, H, scale: s) { drawFront($0, D, H, b, cover: cover, cloth: it.cloth) }
        let look = spineDress(it, front: GraphicsCard.colour(front) ?? front, k: k, scale: s).look
        let model = TapeModel.make(T: T, H: H, D: D, look: look, clamshell: clamshell, wear: CGFloat(b.wear), wrapped: b.wrapped)
        if let back {
            let worn = picture(D, H, scale: s) { ctx in
                back.draw(in: CGRect(x: 0, y: 0, width: D, height: H))
                let r = CGRect(x: 0, y: 0, width: D, height: H), wk = max(1, D / 110)
                wearEdges(ctx, r, seed: stableHash(b.id + "back"), k: wk, amount: b.wear)
                if b.drawnOn, !b.wrapped { drawMarks(ctx, r, seed: stableHash(b.id + "back"), k: wk, spine: false) }
                if b.wrapped { drawWrap(ctx, r, seed: stableHash(b.id + "back"), k: wk) }
            }
            model.enumerateHierarchy { n, _ in
                for m in n.geometry?.materials ?? [] where m.name == TapeModel.backBoard { m.diffuse.contents = worn }
            }
        }
        model.position = SCNVector3(Float(-T / 2), Float(-H / 2), Float(D / 2))
        let node = SCNNode()
        node.addChildNode(model)
        return node
    }

    /// Turned back to its cover and given back to the shelf where it was taken from; `done` once it's there.
    public func turnBack(done: @escaping () -> Void = {}) {
        guard let tape else { done(); return }
        movement += 1
        let mine = movement
        let down = SCNAction.group([.rotateBy(x: 0, y: -Self.turn, z: 0, duration: 0.5), .move(to: place(from), duration: 0.5)])
        down.timingMode = .easeInEaseOut
        tape.runAction(down) { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.movement == mine else { return }
                // The shelf shows it before this view lets it go, so it's never in neither place.
                self.row?.handOver(false)
                done()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { if self.movement == mine { self.drop() } }
            }
        }
        playBriefly(view, 0.6)
    }

    /// Lowered out of sight, on its way to the VCR: the shelf's place for it stays empty until it's put back.
    public func lower(done: @escaping () -> Void = {}) {
        guard let tape else { done(); return }
        movement += 1
        let mine = movement
        // Down past the foot of the screen, falling back a little as an arm drops.
        let t = Float(tan(Self.fov / 2 * .pi / 180)), depth = -tape.position.z
        var to = tape.position
        to.y = -(t * depth + Float(height))
        to.z -= Float(height) * 0.3
        let down = SCNAction.group([.move(to: to, duration: 0.45), .rotateBy(x: -0.5, y: 0, z: 0, duration: 0.45)])
        down.timingMode = .easeIn
        tape.runAction(down) { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.movement == mine else { return }
                // It's gone to the machine, not back to the shelf: the shelf's place for it stays empty.
                self.row = nil
                self.drop()
                done()
            }
        }
        playBriefly(view, 0.55)
    }

    /// Gone at once, without a movement; the shelf shows it again.
    public func drop() {
        movement += 1
        row?.handOver(false)
        row = nil
        tape?.removeAllActions()
        tape?.removeFromParentNode()
        tape = nil
        playBriefly(view, 0.05)
    }

    /// Where the box stands for its cover or back (whichever faces you; it's `thickness` from its middle) to fill a
    /// rectangle of the view: as far away as makes it that tall, and across and up to its middle.
    private func place(_ r: CGRect) -> SCNVector3 {
        guard let view, r.height > 0, view.bounds.height > 0 else { return SCNVector3Zero }
        let size = view.bounds.size, t = tan(Self.fov / 2 * .pi / 180)
        let depth = height * size.height / (2 * t * r.height)
        let x = (r.midX - size.width / 2) / (size.height / 2) * t * depth
        let y = -(r.midY - size.height / 2) / (size.height / 2) * t * depth
        return SCNVector3(Float(x), Float(y), Float(-depth - thickness / 2))
    }

    /// The light it's read by: the bulb's, from above and a little in front, as a tape's held up under it to be read,
    /// brighter at the head of the box than at its foot. The room's own faint fill and warmth under it.
    private func hangLight(at centre: SCNVector3, height H: CGFloat) {
        lightRoom(scene, centre: centre, reach: H * 2)
        let l = SCNLight()
        l.type = .spot
        l.temperature = LamplitStyle.current.lampTemperature
        l.spotInnerAngle = 12
        l.spotOuterAngle = 70
        l.castsShadow = false
        let node = SCNNode()
        node.light = l
        node.name = "light"
        let at = SCNVector3(centre.x - Float(H * 0.3), centre.y + Float(H * 1.4), centre.z + Float(H * 1.2))
        node.position = at
        node.look(at: SCNVector3(centre.x, centre.y + Float(H * 0.32), centre.z))
        let d = CGFloat(sqrt(pow(at.x - centre.x, 2) + pow(at.y - centre.y, 2) + pow(at.z - centre.z, 2)))
        // As bright on the box as the bulb's catch light is on a tape tipped out of the shelf.
        l.intensity = 9 * d * d
        scene.rootNode.addChildNode(node)
    }
}
