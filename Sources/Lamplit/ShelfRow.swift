import SceneKit
import SwiftUI
import UIKit

/// One shelf of the bookcase on the TV and the iPad, as its own small SceneKit scene, seen through a long lens that only
/// tilts down a little, so every spine is where the layout puts it. It draws only when something on it moves; a shelf
/// not in use shows a still picture of itself and lets its 3D view go.
public final class ShelfRow: ObservableObject, Identifiable {
    public let id: Int
    public let items: [ShelfItem]
    public let width: CGFloat
    public let k: CGFloat
    /// The screen's pixels to a point.
    private let scale: CGFloat
    public let scene = SCNScene()
    public let camera = SCNNode()
    /// Where the books' bottom edge sits, from the row's top, and the row's height, in points.
    public let top: CGFloat
    public let height: CGFloat
    private let tilt: CGFloat
    private var pivots: [String: (node: SCNNode, base: SCNVector3, depth: CGFloat)] = [:]
    /// The book drawn out of this shelf, if any.
    private var lifted: String?
    /// The tape taken down and turned to face you (`present`).
    private var presented: String?
    /// Tapes away from their places (`setAway`): the places stand empty.
    private var away: Set<String> = []
    public weak var view: SCNView?
    /// Each book's spine drawn flat, for the shelf before its 3D picture is ready, and let go once it is.
    public private(set) var flat: [String: UIImage] = [:]
    /// The shelf drawn in 3D at rest, as a still picture: what shows whenever it isn't the shelf in use.
    @Published public var still: UIImage?
    /// Drawn live: the shelf holding the selected book, or one not yet pictured. Only these keep a 3D view and its memory.
    @Published public var live = true
    /// Holds the selected book.
    public private(set) var active = false
    /// How many times the shelf has come into use, so a still picture begun before it last did is known to be spoiled.
    private var uses = 0
    private var picturing = false

    /// `sheets`, if given, holds the spines' art: those of every shelf in the case, planned together.
    public init(id: Int, items: [ShelfItem], width W: CGFloat, k: CGFloat, scale: CGFloat, sheets: SpineSheets? = nil) {
        self.id = id; self.items = items; self.width = W; self.k = k; self.scale = scale
        let a = shelfTilt * .pi / 180, ca = cos(a), sa = sin(a)
        tilt = a
        let pad = (16 * k).rounded(), shelfH = (shelfHeight * k).rounded(), boardH = (12 * k).rounded()
        let front = (8 * k).rounded(), depth = (150 * k).rounded()
        // The row runs from the front edge of the shelf above to the front edge of its own board, as the camera sees them.
        top = (pad + shelfH) * ca - front * sa
        let bottom = -boardH * ca - front * sa
        height = top - bottom

        let cam = SCNCamera()
        cam.fieldOfView = 14
        let distance = (height / 2) / tan(7 * .pi / 180)
        cam.zNear = Double(distance * 0.5); cam.zFar = Double(distance * 2)
        grade(cam)
        occlude(cam, k: k)
        camera.camera = cam
        camera.eulerAngles = SCNVector3(Float(-a), 0, 0)
        let c = (top + bottom) / 2
        camera.position = SCNVector3(Float(W / 2), Float(c * ca + distance * sa), Float(-c * sa + distance * ca))
        scene.rootNode.addChildNode(camera)
        // Behind the case, the app's own background, so nothing shows where the scene ends.
        scene.background.contents = LamplitStyle.current.canvas
        let root = scene.rootNode

        let back = SCNNode(geometry: SCNPlane(width: W, height: pad + shelfH + 2 * boardH + 400))
        back.geometry?.materials = [Self.wood(Lamplight.caseBack, rough: 0.9, along: W)]
        back.position = SCNVector3(Float(W / 2), Float((pad + shelfH) / 2), Float(-depth))
        root.addChildNode(back)

        // Its board, labelled on its front edge where each month begins.
        let labels = picture(W, boardH, scale: scale) { ctx in
            ctx.setFillColor(Lamplight.caseBoard.cg); ctx.fill(CGRect(x: 0, y: 0, width: W, height: boardH))
            drawLabels(items, k: k, boardH: boardH) { label, x, w in
                drawRun(label, SpineFace.label, 8 * k, x: x + w / 2, baseline: boardH / 2 + SpineFace.label.font(8 * k).capHeight / 2, colour: labelInk)
            }
        }
        let boardMat = Self.wood(Lamplight.caseBoard, rough: 0.75, along: W)
        let board = SCNNode(geometry: SCNBox(width: W, height: boardH, length: depth + front, chamferRadius: 1.2 * k))
        board.geometry?.materials = [BookModel.material(labels, rough: 0.9 as NSNumber), boardMat, boardMat, boardMat, boardMat, boardMat]
        board.position = SCNVector3(Float(W / 2), Float(-boardH / 2), Float((front - depth) / 2))
        root.addChildNode(board)
        // The shelf above: out of sight, but it casts its shadow on these books.
        let above = SCNNode(geometry: SCNBox(width: W, height: boardH, length: depth + front, chamferRadius: 0))
        above.geometry?.materials = [boardMat]
        above.position = SCNVector3(Float(W / 2), Float(pad + shelfH + boardH / 2), Float((front - depth) / 2))
        root.addChildNode(above)
        // The case's sides, just out of sight, so the light falls into a case and not across an open shelf.
        for x in [-6 * k, W + 6 * k] {
            let wall = SCNNode(geometry: SCNBox(width: 12 * k, height: pad + shelfH + 2 * boardH, length: depth + front, chamferRadius: 0))
            wall.geometry?.materials = [Self.wood(Lamplight.caseBack, rough: 0.9, along: W)]
            wall.position = SCNVector3(Float(x), Float((pad + shelfH) / 2), Float((front - depth) / 2))
            root.addChildNode(wall)
        }

        for (it, book) in zip(items, measured("making a shelf's books") { standingBooks(items, k: k, scale: scale, front: front, sheets: sheets) }) {
            flat[it.id] = book.spine
            root.addChildNode(book.node)
            pivots[it.id] = (book.pivot, book.pivot.position, book.depth)
        }

        light(scene, shelf: ShelfRig(width: W, shelfH: shelfH, pad: pad, depth: depth, front: front, k: k, level: id, pitch: Self.height(k: k)),
              centre: SCNVector3(Float(W / 2), Float(shelfH / 2), Float(-depth / 2)), reach: W * 0.58)
    }

    /// The case's wood: its colour with the grain running along the shelf. Matte, as old wood is. A painted case
    /// (`LamplitStyle.grain` off) is the colour alone, and a little smoother.
    public static func wood(_ colour: RGB, rough: CGFloat, along W: CGFloat) -> SCNMaterial {
        guard LamplitStyle.current.grain else { return BookModel.material(colour.ui, rough: rough * 0.8 as NSNumber) }
        // The archive's oak is finished satin, so its edges take a soft line of the lamps.
        let m = BookModel.material(colour.ui, rough: (LamplitStyle.current.mood == .archive ? rough * 0.7 : rough) as NSNumber)
        m.multiply.contents = BookTextures.woodGrain
        m.multiply.intensity = 0.5
        m.multiply.wrapS = .repeat
        m.multiply.wrapT = .repeat
        m.multiply.contentsTransform = SCNMatrix4MakeScale(Float(W / 420), 1, 1)
        return m
    }

    /// The 3D view has drawn its first frame: unless the shelf is in use, picture it at rest and let the view go.
    /// On the Apple TV, picture it now even in use, as each still costs it the most later (pictureAtRest).
    public func drawn(_ v: SCNView) {
        measured("first shelf in 3D")
        #if os(tvOS)
        if still == nil {
            // A book taken down before the shelf first drew would stay off it, and glowing, in the picture for good:
            // put it back for the moment the picture's taken, then take it down again.
            let held = lifted
            setDown()
            still = v.snapshot()
            if let held { lift(held) }
        }
        if !active { live = false }
        #else
        if !active { pictureAtRest(from: v) }
        #endif
        // Once the flat shelf has faded out under the 3D one.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.flat = [:] }
    }

    /// The lens finding the tape in your hand, or letting it go (`LamplitStyle.focusInHand`): focus pulled to it over
    /// a moment, the shelf behind softening, then back to sharp all through when it's put back.
    private func focus(on point: SCNVector3?) {
        guard LamplitStyle.current.focusInHand, let cam = camera.camera else { return }
        if point != nil, !cam.wantsDepthOfField {
            // The scene is in points, far larger than a real room: so is the lens, or nothing would soften.
            cam.sensorHeight = 2_400
            cam.fieldOfView = 14
            cam.focalBlurSampleCount = 25
            cam.fStop = 64
            cam.wantsDepthOfField = true
        }
        SCNTransaction.begin()
        SCNTransaction.animationDuration = point == nil ? 0.35 : 0.6
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(controlPoints: 0.3, 0, 0.2, 1)
        if let point {
            let c = camera.position
            cam.focusDistance = CGFloat(sqrt(pow(point.x - c.x, 2) + pow(point.y - c.y, 2) + pow(point.z - c.z, 2)))
            cam.fStop = LamplitStyle.current.handAperture
        } else {
            cam.fStop = 64
            SCNTransaction.completionBlock = { [weak self] in
                DispatchQueue.main.async { if self?.presented == nil { self?.camera.camera?.wantsDepthOfField = false } }
            }
        }
        SCNTransaction.commit()
    }

    /// Whether a tape takes the bulb's catch light (`catchCategory`): it does while it's in your hand.
    private func caught(_ id: String?, _ on: Bool) {
        guard let id, let p = pivots[id] else { return }
        p.node.enumerateHierarchy { n, _ in n.categoryBitMask = on ? n.categoryBitMask | catchCategory : n.categoryBitMask & ~catchCategory }
    }

    /// The book in hand back in its place at once, without a movement, and its glow out.
    private func setDown() {
        guard let id = lifted, let p = pivots[id] else { return }
        lifted = nil
        caught(id, false)
        p.node.childNode(withName: "glow", recursively: false)?.removeFromParentNode()
        p.node.removeAllAnimations()
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        p.node.position = p.base
        p.node.eulerAngles = SCNVector3(0, p.node.eulerAngles.y, p.node.eulerAngles.z)
        SCNTransaction.commit()
        SCNTransaction.flush()
    }

    /// The selected book has come to this shelf, or left it.
    public func use(_ on: Bool) {
        active = on
        if on { uses += 1; live = true; return }
        // Let the book settle back before the view goes; the still picture is of the shelf at rest.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, !self.active else { return }
            if self.still == nil { self.pictureAtRest(from: self.view) } else { self.live = false }
        }
    }

    /// The shelf at rest as a still picture, drawn off screen and away from the main thread, and then its 3D view let go.
    /// Taken from the view itself, on the main thread, it held up the screen for a twelfth of a second each time a shelf
    /// came into use. A book taken down from the shelf meanwhile would spoil it: then it's thrown away, and the shelf is
    /// pictured again when the book goes back.
    ///
    /// Not on the Apple TV, whose graphics chip is busy drawing a 4K screen: there a still drawn beside the view took up
    /// to 0.7 s and made the book coming off the shelf stutter, and one taken from the view held the screen 0.3 s. So the
    /// TV pictures each shelf as soon as it's first drawn (drawn), while the page is still coming in, as it always has.
    private func pictureAtRest(from view: SCNView?) {
        guard still == nil, !picturing else { return }
        #if os(tvOS)
        if let view { still = view.snapshot(); live = false; return }
        #endif
        picturing = true
        let begun = uses
        ShelfStills.draw(scene, camera: camera, size: CGSize(width: width, height: height), scale: scale) { [weak self] image in
            guard let self else { return }
            self.picturing = false
            guard let image, !self.active, self.uses == begun else { return }
            self.still = image
            self.live = false
        }
    }

    /// A row's height at a size: from the front edge of the shelf above to the front edge of its own board.
    /// In the archive, the tape you're on glows: a warm light just behind it, feathered at its edge, so a rim of amber
    /// shows round the box and the camera's bloom spreads it, as if the lamp had found it.
    static func glow(width w: CGFloat, height h: CGFloat, k: CGFloat) -> SCNNode {
        let margin = 9 * k
        let plane = SCNPlane(width: w + 2 * margin, height: h + 2 * margin)
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = UIColor.black
        m.emission.contents = glowRim
        m.emission.intensity = 2.8
        m.transparent.contents = glowRim
        m.transparencyMode = .aOne
        m.writesToDepthBuffer = false
        m.isDoubleSided = true
        plane.materials = [m]
        let node = SCNNode(geometry: plane)
        node.name = "glow"
        node.position = SCNVector3(Float(w / 2), Float(h / 2), Float(-1.5 * k))
        // Drawn after everything solid, so the case's back can't paint over it; the tape before it still hides its middle.
        node.renderingOrder = 10
        return node
    }

    /// Take a tape down where it stands and turn it to face you: it slides forward off the shelf and turns a quarter,
    /// its cover (the app's picture, `cover`) on its front, centred on its place and standing before its neighbours,
    /// glowing in the archive. A face-out tape only comes forward (`cover` is already on it). Nil puts it back, tipped
    /// out again if it's still the one you're on.
    public func present(_ id: String?, cover: CGImage?) {
        guard id != presented else { return }
        if let was = presented, let p = pivots[was] {
            scene.rootNode.childNode(withName: "presented glow", recursively: false)?.removeFromParentNode()
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.28
            SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            p.node.position = p.base
            p.node.eulerAngles = SCNVector3Zero
            p.node.scale = SCNVector3(1, 1, 1)
            SCNTransaction.commit()
            p.node.isHidden = away.contains(was)
            if lifted == was { lifted = nil; lift(was) }
        }
        presented = id
        guard let id, let p = pivots[id], let it = items.first(where: { $0.id == id }) else {
            focus(on: nil)
            playBriefly(view, 0.5)
            return
        }
        if it.book.faceOut {
            takeDownFacing(it, p.node, base: p.base)
            return
        }
        let T = it.spine.width, H = it.h, D = p.depth
        if let cover {
            let art = picture(D, H, scale: scale) { drawFront($0, D, H, it.book, cover: cover, cloth: it.cloth) }
            p.node.enumerateHierarchy { child, _ in
                for m in child.geometry?.materials ?? [] where m.name == BookModel.frontBoard { m.diffuse.contents = art }
            }
        }
        p.node.childNode(withName: "glow", recursively: false)?.removeFromParentNode()
        // Turned a quarter, the box runs from its pivot across its cover's width and forward by its thickness: set so its
        // cover is centred on the slot it came from, a hand's breadth in front of the shelf.
        // Brought toward you, and a touch larger, as a tape held up reads against the ones still on the shelf.
        let lift: CGFloat = 1.1
        let target = SCNVector3(Float(it.x + T / 2 - D * lift / 2), p.base.y + Float(4 * k), Float(26 * k))
        focus(on: SCNVector3(target.x + Float(D * lift / 2), target.y + Float(H * lift / 2), target.z))
        // The glow waits where the tape is going and comes up as it arrives.
        var halo: SCNNode?
        caught(id, true)
        if LamplitStyle.current.mood == .archive, LamplitStyle.current.bulb == nil, !LamplitStyle.current.catchLight {
            let h = Self.glow(width: D * lift, height: H * lift, k: k)
            h.name = "presented glow"
            h.position = SCNVector3(target.x + Float(D * lift / 2), target.y + Float(H * lift / 2), target.z - Float(1.5 * k))
            h.opacity = 0
            scene.rootNode.addChildNode(h)
            halo = h
        }
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.42
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.8, 0.2, 1)
        p.node.position = target
        p.node.eulerAngles = SCNVector3(0, -Float.pi / 2, 0)
        p.node.scale = SCNVector3(Float(lift), Float(lift), Float(lift))
        halo?.opacity = 1
        SCNTransaction.commit()
        playBriefly(view, 0.8)
    }

    /// Where the tape in your hand shows its cover, in another view's points: for the hand to take it from the shelf's
    /// picture when it's turned over (`TurnedOver`). Nil with none in hand, or the shelf not drawn live.
    public func coverInHand(in other: UIView) -> CGRect? {
        guard let id = presented, let p = pivots[id], let view, let it = items.first(where: { $0.id == id }) else { return nil }
        let T = it.spine.width, H = it.h, D = p.depth, node = p.node.presentation
        // Spine-out, its cover runs back from the spine at x = T; face-out, it's across the shelf's front, at z = 0.
        let face: [(CGFloat, CGFloat, CGFloat)] = it.book.faceOut ? [(0, 0, 0), (it.w, 0, 0), (0, H, 0), (it.w, H, 0)]
            : [(T, 0, 0), (T, H, 0), (T, 0, -D), (T, H, -D)]
        let corners = face.map { c in
            view.projectPoint(node.convertPosition(SCNVector3(Float(c.0), Float(c.1), Float(c.2)), to: nil))
        }
        let xs = corners.map { CGFloat($0.x) }, ys = corners.map { CGFloat($0.y) }
        guard let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max() else { return nil }
        return view.convert(CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0), to: other)
    }

    /// The tape in your hand off the shelf's picture while it's held up close (`TurnedOver`), and back in it.
    public func handOver(_ held: Bool) {
        guard let id = presented, let p = pivots[id] else { return }
        p.node.isHidden = held || away.contains(id)
        playBriefly(view, 0.1)
    }

    /// A tape away from its place (in the VCR, say), or back in it: while it's away its place on the shelf stands
    /// empty, the gap the width of its spine. The shelf's still picture is taken again to show it.
    public func setAway(_ id: String, _ isAway: Bool) {
        guard let p = pivots[id], away.contains(id) != isAway else { return }
        if isAway { away.insert(id) } else { away.remove(id) }
        if presented != id { p.node.isHidden = isAway }
        still = nil
        if active { playBriefly(view, 0.1) } else { live = true }
    }

    /// Whether a tape's away from its place.
    public func isAway(_ id: String) -> Bool { away.contains(id) }

    /// A face-out tape taken down: it already faces you, so it only comes off its place toward you, a touch larger, its
    /// cover already on it.
    private func takeDownFacing(_ it: ShelfItem, _ node: SCNNode, base: SCNVector3) {
        let lift: CGFloat = 1.1
        let target = SCNVector3(Float(it.x - it.w * (lift - 1) / 2), base.y + Float(4 * k), Float(26 * k))
        node.childNode(withName: "glow", recursively: false)?.removeFromParentNode()
        focus(on: SCNVector3(target.x + Float(it.w * lift / 2), target.y + Float(it.h * lift / 2), target.z))
        caught(it.id, true)
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.42
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.8, 0.2, 1)
        node.position = target
        node.eulerAngles = SCNVector3Zero
        node.scale = SCNVector3(Float(lift), Float(lift), Float(lift))
        SCNTransaction.commit()
        playBriefly(view, 0.8)
    }

    /// A rounded frame of warm light that fades softly both ways from its middle.
    private static let glowRim: UIImage = picture(120, 220, scale: 1, clear: true) { ctx in
        let amber = UIColor(red: 1, green: 0.72, blue: 0.32, alpha: 1)
        for i in 0 ..< 14 {
            let inset = CGFloat(i) * 1.2
            let a = 0.6 * (1 - abs(CGFloat(i) - 5) / 9)
            ctx.setStrokeColor(amber.withAlphaComponent(max(0, a)).cgColor)
            ctx.setLineWidth(2.4)
            ctx.addPath(UIBezierPath(roundedRect: CGRect(x: inset, y: inset, width: 120 - 2 * inset, height: 220 - 2 * inset), cornerRadius: 10).cgPath)
            ctx.strokePath()
        }
    }

    public static func height(k: CGFloat) -> CGFloat {
        ((16 * k).rounded() + (shelfHeight * k).rounded() + (12 * k).rounded()) * cos(shelfTilt * .pi / 180)
    }

    /// Where a book's button goes over the picture: its front face and the top that shows above it.
    public func frame(of it: ShelfItem) -> CGRect {
        let d = pivots[it.id]?.depth ?? 0
        let y = max(0, top - it.h * cos(tilt) - d * sin(tilt))
        return CGRect(x: it.x, y: y, width: it.w, height: top - y)
    }

    public func item(at x: CGFloat) -> ShelfItem? { items.first { x >= $0.x && x < $0.x + $0.w } }

    /// Take one book down and put the last one back. By hand it tips towards you, then comes out (takeOut); seen from
    /// a sofa, the TV tips it and draws it out in one movement, which reads across a room.
    public func lift(_ id: String?) {
        guard id != lifted else { return }
        let was = lifted
        lifted = id
        if LamplitStyle.current.bulb != nil || LamplitStyle.current.catchLight {
            // Tipped out of the shelf's shadow, it's in the light (rule 1: no light without a source).
            caught(was, false); caught(id, true)
        } else if LamplitStyle.current.mood == .archive {
            if let was { pivots[was]?.node.childNode(withName: "glow", recursively: false)?.removeFromParentNode() }
            if let id, let p = pivots[id], let it = items.first(where: { $0.id == id }) { p.node.addChildNode(Self.glow(width: it.w, height: it.h, k: k)) }
        }
        #if os(tvOS)
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.18
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeOut)
        for key in [was, id].compactMap({ $0 }) {
            guard let p = pivots[key] else { continue }
            let on = key == id
            p.node.position = on ? SCNVector3(p.base.x, p.base.y + Float(4 * k), p.base.z + Float(22 * k)) : p.base
            p.node.eulerAngles = SCNVector3(on ? Float(11 * CGFloat.pi / 180) : 0, p.node.eulerAngles.y, p.node.eulerAngles.z)
        }
        SCNTransaction.commit()
        playBriefly(view, 0.3)
        #else
        if let was, let p = pivots[was] { putBack(p.node, base: p.base) }
        // Not once it's being turned to face you (present), or the pull would drag it back to its slot.
        if let id, let p = pivots[id] { takeOut(p.node, base: p.base, k: k) { [weak self] in self?.lifted == id && self?.presented != id } }
        playBriefly(view, 0.5)
        #endif
    }
}

/// How far the camera looks down on a shelf, in degrees (`LamplitStyle.tilt`).
public var shelfTilt: CGFloat { LamplitStyle.current.tilt }

/// The labels' lettering on the dark wood.
public var labelInk: UIColor { LamplitStyle.current.labelInk }

/// Each label on a shelf's edge where it begins, unless it would run into the one before.
public func drawLabels(_ items: [ShelfItem], k: CGFloat, boardH: CGFloat, _ draw: (_ label: String, _ x: CGFloat, _ width: CGFloat) -> Void) {
    var lastEnd = -CGFloat.infinity
    for it in items {
        guard let label = it.label?.uppercased(), it.x >= lastEnd + 8 * k else { continue }
        let w = (measure(label, SpineFace.label) * 8 * k).rounded(.up) + 2
        lastEnd = it.x + w
        draw(label, it.x, w)
    }
}

/// A book standing spine-out where the layout puts it, with the ribbon of your place hanging over the shelf's edge.
/// `node` holds both, ready to add to a scene; `pivot` is the book itself, for taking it down.
public struct StandingBook {
    public let node: SCNNode
    public let pivot: SCNNode
    let depth: CGFloat
    public let spine: UIImage
}

/// Books made side by side, one to each of the device's cores, in their order. Made on any thread.
public func standingBooks(_ items: [ShelfItem], k: CGFloat, scale: CGFloat, front: CGFloat, sheets: SpineSheets? = nil) -> [StandingBook] {
    var made = [StandingBook?](repeating: nil, count: items.count)
    let lock = NSLock(), copies = GraphicsCard.Copies()
    DispatchQueue.concurrentPerform(iterations: items.count) { i in
        let book = standingBook(items[i], k: k, scale: scale, front: front, sheets: sheets, copies: copies)
        lock.lock(); made[i] = book; lock.unlock()
    }
    copies.make()
    return made.map { $0! }
}

/// Made on any thread: it touches no scene. `front` is how far the shelf's board stands in front of the spines;
/// `sheets`, if given, is where the shelf's spines are drawn, and `copies`, if given, makes its textures' smaller copies
/// with the rest of the shelf's, and it isn't ready to draw until they're made.
public func standingBook(_ it: ShelfItem, k: CGFloat, scale: CGFloat, front: CGFloat, sheets: SpineSheets? = nil, copies: GraphicsCard.Copies? = nil) -> StandingBook {
    let b = it.book
    // Face-out, the box is the same box turned a quarter to the left: its cover across the shelf, its spine running
    // back into it. Spine-out, its spine across, its cover running back.
    let T = it.spine.width
    let d = b.faceOut ? it.w : depthOnShelf(it, k: k)
    var face: UIImage?
    if b.faceOut {
        face = picture(d, it.h, scale: scale) { drawFront($0, d, it.h, b, cover: it.cover, cloth: it.cloth) }
    }
    let frontArt: Any = face.map { GraphicsCard.colour($0) ?? $0 } ?? it.cloth.ground.ui
    let dress = spineDress(it, front: frontArt, k: k, scale: scale, sheets: sheets, copies: copies)
    var box: SCNNode
    if case .tape(let clamshell) = b.form {
        box = TapeModel.make(T: T, H: it.h, D: d, look: dress.look, clamshell: clamshell, wear: CGFloat(b.wear), wrapped: b.wrapped)
    } else {
        box = BookModel.make(T: T, H: it.h, D: d, look: dress.look, paperback: b.paperback)
        // The spine's crown at the shelf's front line, where the flat spine stood.
        box.position = SCNVector3(0, 0, Float(-BookModel.roundness(T, paperback: b.paperback)))
    }
    if b.faceOut {
        let turned = SCNNode()
        turned.eulerAngles = SCNVector3(0, -Float.pi / 2, 0)
        // Turned, it runs from x = 0 to its cover's width, and from its cover at z = T back to its back cover at z = 0;
        // set back by its thickness, so its cover stands where a spine would.
        turned.position = SCNVector3(0, 0, Float(-T))
        turned.addChildNode(box)
        box = turned
    }
    let pivot = SCNNode()
    pivot.name = b.id
    pivot.position = SCNVector3(Float(it.x), 0, 0)
    if it.lean { pivot.eulerAngles = SCNVector3(0, 0, Float(8 * CGFloat.pi / 180)) }
    pivot.addChildNode(box)
    let node = SCNNode()
    node.addChildNode(pivot)
    // Your place: the ribbon hangs over the shelf's edge. A tape has no ribbon: one you're partway through isn't rewound.
    if b.fraction > 0, !b.finished, !b.isTape {
        let cx = Float(it.x + it.w / 2)
        let hang = SCNNode(geometry: swallowtail(width: 5 * k, length: 22 * k))
        hang.position = SCNVector3(cx, 0, Float(front + 0.4))
        let flat = SCNNode(geometry: SCNPlane(width: 5 * k, height: front + 2))
        flat.geometry?.materials = hang.geometry!.materials
        flat.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
        flat.position = SCNVector3(cx, 0.3, Float(front / 2 - 1))
        node.addChildNode(hang); node.addChildNode(flat)
    }
    return StandingBook(node: node, pivot: pivot, depth: b.faceOut ? T : d, spine: face ?? dress.flat)
}

/// How deep a book stands on the shelf, from its spine back: a book two thirds of its height, held to the shelf's
/// depth; a tape as deep as its box.
func depthOnShelf(_ it: ShelfItem, k: CGFloat) -> CGFloat {
    if case .tape(let clamshell) = it.book.form { return (it.h * TapeModel.depthRatio(clamshell: clamshell)).rounded() }
    return min((it.h * 0.66).rounded(), (144 * k).rounded())
}

/// A spine's art and its foil: the lettering and rules stamped in metal and smoother than the cloth around them.
/// A paperback's spine is printed, so it has no foil; a hardback's headband is in its foil's colour and cream.
/// The art goes to the graphics card, onto the shelf's sheets if it has them, and `flat`, if wanted, is the same art as
/// an image, for drawing the shelf flat.
public func spineDress(_ it: ShelfItem, front: Any, k: CGFloat, scale: CGFloat, sheets: SpineSheets? = nil, copies: GraphicsCard.Copies? = nil) -> (look: BookLook, flat: UIImage) {
    let s = it.spine, p = it.cloth
    let art = picture(s.width, s.height, scale: scale) { s.draw($0, cloth: p, k: k) }
    let shared = sheets?.put(art, for: it.id)
    var dress = BookLook(spine: shared?.sheet ?? GraphicsCard.colour(art) ?? art, front: front, cloth: p.ground.ui)
    dress.spinePlace = shared?.place
    // A tape's spine is printed: no foil.
    if !it.book.paperback, !it.book.isTape {
        let white = RGB(0xffffff)
        dress.spineFoil = GraphicsCard.foil(s.width, s.height, scale: max(1, scale / 2), copies: copies) {
            s.draw($0, cloth: Cloth(ground: RGB(0x000000), ink: white, foil: white), k: k, mask: true)
        }
    }
    dress.headband = (p.foil.ui, Cloth.cream.ui)
    return (dress, art)
}

/// The ribbon marking your place: silk, lit like everything else, so it glows amber under a lamp rather than burning out.
public func swallowtail(width w: CGFloat, length l: CGFloat) -> SCNShape {
    let p = UIBezierPath()
    p.move(to: CGPoint(x: -w / 2, y: 0)); p.addLine(to: CGPoint(x: w / 2, y: 0)); p.addLine(to: CGPoint(x: w / 2, y: -l))
    p.addLine(to: CGPoint(x: 0, y: -0.8 * l)); p.addLine(to: CGPoint(x: -w / 2, y: -l)); p.close()
    let s = SCNShape(path: p, extrusionDepth: 0.2)
    s.materials = [BookModel.material(LamplitStyle.current.place.darker(0.8), rough: 0.45 as NSNumber)]
    return s
}

/// Taking a book down by hand, as from a real shelf: a finger hooked over its head tips it towards you on its front
/// foot, then draws it out. `stillWanted` stops the pull when another book was chosen while this one tipped.
public func takeOut(_ node: SCNNode, base: SCNVector3, k: CGFloat, stillWanted: @escaping () -> Bool) {
    SCNTransaction.begin()
    SCNTransaction.animationDuration = 0.14
    SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeOut)
    SCNTransaction.completionBlock = {
        DispatchQueue.main.async {
            guard stillWanted() else { return }
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.22
            SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            node.position = SCNVector3(base.x, base.y + Float(3 * k), base.z + Float(28 * k))
            SCNTransaction.commit()
        }
    }
    node.eulerAngles = SCNVector3(Float(11 * CGFloat.pi / 180), node.eulerAngles.y, node.eulerAngles.z)
    SCNTransaction.commit()
}

/// Put back: pushed home and stood upright in one movement.
public func putBack(_ node: SCNNode, base: SCNVector3) {
    SCNTransaction.begin()
    SCNTransaction.animationDuration = 0.18
    SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeOut)
    node.position = base
    node.eulerAngles = SCNVector3(0, node.eulerAngles.y, node.eulerAngles.z)
    SCNTransaction.commit()
}

/// SceneKit draws only while playing: play just long enough for an animation, then stop, so a still shelf costs nothing.
private var playingUntil: [ObjectIdentifier: CFTimeInterval] = [:]

public func playBriefly(_ view: SCNView?, _ seconds: Double) {
    guard let view else { return }
    let until = CACurrentMediaTime() + seconds
    playingUntil[ObjectIdentifier(view)] = max(until, playingUntil[ObjectIdentifier(view)] ?? 0)
    view.isPlaying = true
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak view] in
        guard let view, CACurrentMediaTime() >= (playingUntil[ObjectIdentifier(view)] ?? 0) - 0.001 else { return }
        view.isPlaying = false
    }
}

/// How much the shelves are smoothed. On a 4K screen seen from a sofa, lighter smoothing is invisible there and halves a
/// view's memory.
#if os(tvOS)
public let shelfSmoothing = SCNAntialiasingMode.multisampling2X
#else
public let shelfSmoothing = SCNAntialiasingMode.multisampling4X
#endif

/// The shelves' still pictures, drawn off screen as their views would draw them, one at a time, by one renderer while
/// there are pictures to draw: a renderer of its own for each spent most of its time readying the lamplight and every
/// texture again, and on the Apple TV took 0.7 s a picture. It goes once the last is drawn, and its memory with it.
public enum ShelfStills {
    private static let queue = DispatchQueue(label: "app.ribbon.shelf-stills", qos: .userInitiated)
    /// Touched only on the queue.
    private static var renderer: SCNRenderer?
    private static var waiting = 0
    private static let counting = NSLock()

    /// A shelf's scene through its camera at a size in points, then `done` on the main thread with the picture.
    static func draw(_ scene: SCNScene, camera: SCNNode, size: CGSize, scale: CGFloat, done: @escaping (UIImage?) -> Void) {
        counting.lock(); waiting += 1; counting.unlock()
        queue.async {
            let drawing = renderer ?? SCNRenderer(device: GraphicsCard.device, options: nil)
            renderer = drawing
            drawing.scene = scene
            drawing.pointOfView = camera
            let pixels = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
            let image = measured("a shelf's still picture, off the main thread") {
                drawing.snapshot(atTime: 0, with: pixels, antialiasingMode: shelfSmoothing).cgImage
            }
            drawing.scene = nil
            counting.lock(); waiting -= 1; let last = waiting == 0; counting.unlock()
            if last { renderer = nil }
            DispatchQueue.main.async { done(image.map { UIImage(cgImage: $0, scale: scale, orientation: .up) }) }
        }
    }
}

/// A SceneKit view in SwiftUI that draws only when asked, smoothed, hidden until its first frame.
public struct SceneHost: UIViewRepresentable {
    public let scene: SCNScene
    public let camera: SCNNode
    var clear = false
    /// Called once, on the main thread, when the view has drawn its first frame.
    var onDrawn: ((SCNView) -> Void)? = nil
    var onView: (SCNView) -> Void

    public init(scene: SCNScene, camera: SCNNode, clear: Bool = false, onDrawn: ((SCNView) -> Void)? = nil, onView: @escaping (SCNView) -> Void) {
        self.scene = scene; self.camera = camera; self.clear = clear; self.onDrawn = onDrawn; self.onView = onView
    }

    public final class Coordinator: NSObject, SCNSceneRendererDelegate {
        var onDrawn: ((SCNView) -> Void)?
        private var fired = false
        public func renderer(_ renderer: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
            // A shelf's frames, not the book in hand's.
            if onDrawn != nil { measuredFrame() }
            guard !fired, let v = renderer as? SCNView else { return }
            fired = true
            DispatchQueue.main.async {
                v.alpha = 1
                self.onDrawn?(v)
            }
        }
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }

    public func makeUIView(context: Context) -> SCNView {
        let v = measured("making a 3D view") { SCNView(frame: .zero, options: nil) }
        v.scene = scene
        v.pointOfView = camera
        v.backgroundColor = clear ? .clear : LamplitStyle.current.canvas
        // Hidden until it has drawn, so the still picture or flat shelf beneath never flashes.
        if onDrawn != nil { v.alpha = 0 }
        context.coordinator.onDrawn = onDrawn
        v.delegate = context.coordinator
        v.antialiasingMode = shelfSmoothing
        v.rendersContinuously = false
        v.isPlaying = false
        v.isUserInteractionEnabled = false
        onView(v)
        return v
    }

    /// SwiftUI keeps the view when a shelf is built again in its place: show the new shelf's scene.
    public func updateUIView(_ v: SCNView, context: Context) {
        guard v.scene !== scene else { return }
        v.scene = scene
        v.pointOfView = camera
        onView(v)
    }
}
