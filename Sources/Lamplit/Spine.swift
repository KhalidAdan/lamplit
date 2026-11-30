import CoreText
import UIKit

// A spine set the way a publisher sets a series: one cloth, a foil for the rules and the volume number, the title at
// one size across the shelf, the author's surname at the foot. Drawn with Core Graphics into the pictures the 3D book wears.

/// A typeface as the spines use it: Newsreader or Inter at a weight, in capitals or not, tracked, and its leading.
public struct SpineFace {
    let serif: Bool
    let weight: CGFloat
    let upper: Bool
    let tracking: CGFloat
    let lineHeight: CGFloat
    /// One of the app's tape faces (`LamplitStyle.tapeFaces`), by its place in the list.
    var custom: Int? = nil

    public func font(_ size: CGFloat) -> UIFont {
        if let custom, LamplitStyle.current.tapeFaces.indices.contains(custom) { return LamplitStyle.current.tapeFaces[custom].font(size) }
        return serif ? LamplitStyle.current.text(size, weight) : LamplitStyle.current.ui(size, weight)
    }

    /// A tape's title face: the app's own, chosen for the tape, or the bookcase's heavy sans when the app gives none.
    static func tapeTitle(for id: String) -> SpineFace {
        let faces = LamplitStyle.current.tapeFaces
        guard !faces.isEmpty else { return .tapeTitle }
        let i = Int(stableHash(id + "face") % UInt32(faces.count)), f = faces[i]
        return SpineFace(serif: false, weight: 0, upper: f.upper, tracking: f.tracking, lineHeight: f.lineHeight, custom: i)
    }

    /// The spines' type: the title in Newsreader capitals, the surname in small Inter capitals, the number in Newsreader.
    public static let title = SpineFace(serif: true, weight: 500, upper: true, tracking: 0.09, lineHeight: 1.12)
    public static let author = SpineFace(serif: false, weight: 600, upper: true, tracking: 0.18, lineHeight: 1)
    public static let number = SpineFace(serif: true, weight: 500, upper: false, tracking: 0, lineHeight: 1)
    public static let label = SpineFace(serif: false, weight: 600, upper: true, tracking: 0.1, lineHeight: 1)
    /// A tape's: the title in the app's sans at its heaviest, condensed and tight as box art sets it; its foot small.
    public static let tapeTitle = SpineFace(serif: false, weight: 850, upper: true, tracking: 0.01, lineHeight: 0.98)
    public static let tapeFoot = SpineFace(serif: false, weight: 700, upper: true, tracking: 0.12, lineHeight: 1)
}

/// The title's size on every spine with room for it, and the smallest it may go; the author's size. At k = 1.
private let titleSize: CGFloat = 12, smallestTitle: CGFloat = 7.5, authorTarget: CGFloat = 6.4

private var widths: [String: CGFloat] = [:]
/// Each face at 100 points, to measure with, made once: a font with its weight and its fallback is slow to make, and
/// laying out a case measures thousands of runs of text (2.3 s on the Apple TV, each making its own).
private var measuring: [String: UIFont] = [:]
private let widthsLock = NSLock()

/// How long a run of text is per point of type, tracking included. Safe from any thread.
public func measure(_ text: String, _ face: SpineFace) -> CGFloat {
    let named = face.custom.map { "tape\($0)" } ?? "\(face.serif)\(face.weight)", key = "\(named)|\(text)"
    widthsLock.lock(); let cached = widths[key]; widthsLock.unlock()
    let w: CGFloat
    if let cached { w = cached } else {
        widthsLock.lock()
        let font = measuring[named] ?? face.font(100)
        measuring[named] = font
        widthsLock.unlock()
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        w = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)) / 100
        widthsLock.lock(); widths[key] = w; widthsLock.unlock()
    }
    return w + face.tracking * CGFloat(max(0, text.utf16.count - 1))
}

/// A picture drawn with Core Graphics, in plain 8-bit colour: Metal refuses an extended-range picture in some of a material's slots.
/// `clear` draws over nothing, for lettering laid on something else.
public func picture(_ w: CGFloat, _ h: CGFloat, scale: CGFloat, clear: Bool = false, _ draw: (CGContext) -> Void) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = scale
    format.opaque = !clear
    format.preferredRange = .standard
    return UIGraphicsImageRenderer(size: CGSize(width: max(1, w), height: max(1, h)), format: format).image { draw($0.cgContext) }
}

/// A run of text centred on x, its baseline at y.
public func drawRun(_ text: String, _ face: SpineFace, _ size: CGFloat, x: CGFloat, baseline: CGFloat, colour: UIColor) {
    let font = face.font(size)
    let attr = NSAttributedString(string: text, attributes: [.font: font, .kern: face.tracking * size, .foregroundColor: colour])
    attr.draw(at: CGPoint(x: x - measure(text, face) * size / 2, y: baseline - font.ascender))
}

/// Sideways, as a printed spine turns its words: top to bottom, the first line on the right.
private func drawSideways(_ ctx: CGContext, _ lines: [String], _ face: SpineFace, _ size: CGFloat, cx: CGFloat, cy: CGFloat, colour: UIColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    ctx.rotate(by: .pi / 2)
    let capMid = face.font(size).capHeight / 2, pitch = size * face.lineHeight
    for (i, line) in lines.enumerated() {
        drawRun(line, face, size, x: 0, baseline: (CGFloat(i) - CGFloat(lines.count - 1) / 2) * pitch + capMid, colour: colour)
    }
    ctx.restoreGState()
}

private let noise: CGImage = {
    let n = 64
    var bytes = [UInt8](repeating: 255, count: n * n * 4)
    for i in stride(from: 0, to: bytes.count, by: 4) { let v = UInt8.random(in: 0 ... 255); bytes[i] = v; bytes[i + 1] = v; bytes[i + 2] = v }
    let ctx = CGContext(data: &bytes, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    return ctx.makeImage()!
}()

/// A faint grain, so cloth reads as matte stuff rather than flat colour.
private func grain(_ ctx: CGContext, _ rect: CGRect, alpha: CGFloat) {
    ctx.saveGState()
    ctx.clip(to: rect)
    ctx.setAlpha(alpha)
    ctx.setBlendMode(.overlay)
    ctx.draw(noise, in: CGRect(x: 0, y: 0, width: 32, height: 32), byTiling: true)
    ctx.restoreGState()
}

/// The surname, as a spine carries it: the last word of the first author.
public func surnameOf(_ author: String) -> String {
    let first = author.components(separatedBy: CharacterSet(charactersIn: ",&")).first ?? author
    return first.trimmingCharacters(in: .whitespaces).split(separator: " ").last.map(String.init) ?? ""
}

/// What a spine says: the volume number, if the title carries one ("29. Vengeful Spirit", "…, Book 7"), and the title
/// before its subtitle. The lectern shows the whole title; a spine, like a printed one, carries the short form.
public func spineTitle(_ title: String) -> (number: String?, main: String) {
    var rest = title, number: String?
    if let m = try? NSRegularExpression(pattern: "^(\\d+)\\.\\s+").firstMatch(in: rest, range: NSRange(rest.startIndex..., in: rest)),
       let digits = Range(m.range(at: 1), in: rest), let whole = Range(m.range, in: rest) {
        number = String(Int(rest[digits]) ?? 0)
        rest = String(rest[whole.upperBound...])
    }
    let parts = rest.components(separatedBy: ": ")
    if number == nil, let volume = try? NSRegularExpression(pattern: "\\b(?:Book|Volume|Part)\\s+([0-9IVX]+)") {
        for part in parts.dropFirst() {
            if let m = volume.firstMatch(in: part, range: NSRange(part.startIndex..., in: part)), let r = Range(m.range(at: 1), in: part) { number = String(part[r]); break }
        }
    }
    return (number, parts[0])
}

/// A title on one line, the best break into two, and the best into three: the ones whose longest line is shortest.
private func titleLines(_ title: String, _ face: SpineFace) -> [[String]] {
    let words = title.split(whereSeparator: \.isWhitespace).map(String.init)
    let longest = { (parts: [String]) in parts.map { measure($0, face) }.max() ?? 0 }
    var options = [[words.joined(separator: " ")]]
    if words.count > 1 {
        options.append((1 ..< words.count).map { [words[..<$0].joined(separator: " "), words[$0...].joined(separator: " ")] }.min { longest($0) < longest($1) }!)
    }
    if words.count > 2 {
        var three: [[String]] = []
        for i in 1 ..< words.count - 1 {
            for j in i + 1 ..< words.count { three.append([words[..<i], words[i ..< j], words[j...]].map { $0.joined(separator: " ") }) }
        }
        options.append(three.min { longest($0) < longest($1) }!)
    }
    return options
}

/// A spine laid out: its size and where everything on it goes, from the top, in points.
public struct SpineLayout {
    public let width: CGFloat
    public let height: CGFloat
    public let number: String?
    public let numberSize: CGFloat
    public let numberMid: CGFloat
    /// The finished tick's diameter, or 0.
    public let tick: CGFloat
    public let tickMid: CGFloat
    public let lines: [String]
    public let size: CGFloat
    public let titleTop: CGFloat
    public let titleBottom: CGFloat
    public let author: String?
    public let authorSize: CGFloat
    public let authorMid: CGFloat
    /// From the head (and the foot) to the first rule.
    public let edge: CGFloat
    /// A tape's spine, printed rather than stamped (`init(tape:k:)`).
    public let tape: Bool
    /// How a tape's spine is printed, and the face its title is set in.
    public let scheme: TapeScheme
    public let titleFace: SpineFace
    /// A tape's sticker, and the room left for it on the spine, from the top.
    public let sticker: TapeSticker?
    public let stickerTop: CGFloat
    public let stickerHeight: CGFloat
    /// A tape's history: how handled it is (`ShelfBook.wear`), whether a child has drawn on it, and the number its marks
    /// are scattered by, the same on every device.
    public var wear: Double = 0
    public var drawnOn = false
    public var wrapped = false
    public var seed: UInt32 = 0

    /// Fit a spine: the title at the shelf's one size if it fits on one line, then two, then three; smaller only when it
    /// must, and wider before it gets too small. Never cut.
    init(_ b: ShelfBook, k: CGFloat) {
        if b.isTape { self = SpineLayout(tape: b, k: k); return }
        let (number, main) = spineTitle(b.title)
        let options = titleLines(main.uppercased(), SpineFace.title)
        let (startWidth, H) = spineSize(b, k)
        let surname = surnameOf(b.author).uppercased()
        let step = max(1, (2 * k).rounded())
        var W = startWidth
        var withAuthor = !surname.isEmpty
        while true {
            let pad = max(3 * k, W * 0.17), across = W - 2 * pad
            let edge = 7 * k, rules = 6 * k
            var y = edge + rules
            let numberSize = number.map { min(9 * k, across / max(0.5, measure($0, SpineFace.number))) } ?? 0
            let numberMid = y + numberSize * 0.5 + 3 * k
            if number != nil { y += numberSize + 7 * k }
            let tick = b.finished ? min(across + 2, 10 * k) : 0
            let tickMid = y + tick / 2 + 1 * k
            if tick > 0 { y += tick + 5 * k }
            let titleTop = y + 3 * k
            let authorSize = min(authorTarget * k, across * 0.9)
            let authorLength = withAuthor ? measure(surname, SpineFace.author) * authorSize : 0
            let footStart = H - edge - rules
            let authorMid = footStart - 5 * k - authorLength / 2
            let titleBottom = withAuthor ? authorMid - authorLength / 2 - 9 * k : footStart - 4 * k
            let along = titleBottom - titleTop
            var chosen: ([String], CGFloat)?
            var best: ([String], CGFloat) = (options[0], 0)
            for lines in options {
                let longest = lines.map { measure($0, SpineFace.title) }.max() ?? 1
                let fit = min(across / (CGFloat(lines.count) * SpineFace.title.lineHeight), along / longest)
                if fit >= titleSize * k { chosen = (lines, titleSize * k); break }
                if fit > best.1 { best = (lines, fit) }
            }
            let pick = chosen ?? best
            // Wide enough, or as wide as a spine goes with the author already given up.
            if pick.1 >= smallestTitle * k || (W >= 64 * k && !withAuthor) {
                self.width = W; self.height = H; self.number = number; self.numberSize = numberSize; self.numberMid = numberMid
                self.tick = tick; self.tickMid = tickMid; self.lines = pick.0; self.size = max(pick.1, smallestTitle * k * 0.9)
                self.titleTop = titleTop; self.titleBottom = titleBottom; self.author = withAuthor ? surname : nil
                self.authorSize = authorSize; self.authorMid = authorMid; self.edge = edge; self.tape = false
                self.sticker = nil; self.stickerTop = 0; self.stickerHeight = 0
                self.scheme = .printed; self.titleFace = .title
                return
            }
            if W < 64 * k { W += step } else { withAuthor = false }
        }
    }

    /// A tape's spine, as the studios printed them: a band at the head, the title as large as the spine allows along its
    /// length, on one line or two, and at the foot what the app gives as the author (a year, a rating). Every tape of a
    /// kind is the same width, so the title fits the spine rather than the spine the title. Never cut.
    init(tape b: ShelfBook, k: CGFloat) {
        let (W, H) = spineSize(b, k)
        let pad = (W * 0.14).rounded(), across = W - 2 * pad
        let band = (H * 0.1).rounded(), edge = band
        let foot = b.author.trimmingCharacters(in: .whitespaces).uppercased()
        let footSize = min(6.5 * k, across * 0.55)
        let footLength = foot.isEmpty ? 0 : measure(foot, SpineFace.tapeFoot) * footSize
        let footMid = H - 7 * k - footLength / 2
        // An ex-rental's store label sits across the spine under the band; a new release's sticker low, above the foot.
        var stickerTop: CGFloat = 0, stickerHeight: CGFloat = 0
        let labelRoom: CGFloat
        switch b.sticker {
        case .exRental:
            stickerHeight = (W * 1.5).rounded(); stickerTop = band + 3 * k; labelRoom = stickerHeight + 6 * k
        case .newRelease:
            stickerHeight = (W * 1.1).rounded(); labelRoom = 0
        case nil:
            labelRoom = 0
        }
        // A tape carries no tick: one that's been watched shows it in its wear.
        let tick: CGFloat = 0
        let tickMid = band + labelRoom + 4 * k
        let titleTop = band + labelRoom + 6 * k + (tick > 0 ? tick + 4 * k : 0)
        var titleBottom = foot.isEmpty ? H - 8 * k : footMid - footLength / 2 - 14 * k
        if case .newRelease = b.sticker {
            stickerTop = titleBottom - stickerHeight + 4 * k
            titleBottom = stickerTop - 8 * k
        }
        // A little short of the room, as a printer leaves it: type set to the very edge reads as touching what follows.
        let along = (titleBottom - titleTop) * 0.94
        let face = SpineFace.tapeTitle(for: b.id)
        let title = face.upper ? b.title.uppercased() : b.title
        var best: ([String], CGFloat) = ([title], 0)
        for lines in titleLines(title, face).prefix(2) {
            let longest = lines.map { measure($0, face) }.max() ?? 1
            let fit = min(across / (CGFloat(lines.count) * face.lineHeight), along / longest)
            // One line wins unless two are clearly larger: a title read across a room reads best in one line.
            if fit > best.1 * (lines.count > 1 ? 1.25 : 1) { best = (lines, fit) }
        }
        width = W; height = H; number = nil; numberSize = 0; numberMid = 0
        self.tick = tick; self.tickMid = tickMid; lines = best.0; size = min(best.1, 22 * k)
        self.titleTop = titleTop; self.titleBottom = titleBottom
        author = foot.isEmpty ? nil : foot; authorSize = footSize; authorMid = footMid
        self.edge = edge; tape = true
        sticker = b.sticker; self.stickerTop = stickerTop; self.stickerHeight = stickerHeight
        titleFace = face
        scheme = TapeScheme.of(b)
        wear = b.wear; drawnOn = b.drawnOn && !b.wrapped; wrapped = b.wrapped; seed = stableHash(b.id)
    }

    /// A tape's spine, printed in its colour: a darker band at the head with a thin light rule under it, the title, and
    /// the foot. No foil and no grain: it's ink on card.
    private func drawTape(_ ctx: CGContext, cloth p: Cloth, k: CGFloat) {
        let W = width, H = height
        let ink = scheme.colours(p)
        ctx.setFillColor(ink.ground.cg); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        ctx.setFillColor(ink.band.cg); ctx.fill(CGRect(x: 0, y: 0, width: W, height: edge))
        ctx.setFillColor(ink.title.ui.withAlphaComponent(0.5).cgColor); ctx.fill(CGRect(x: 0, y: edge, width: W, height: max(0.75, 0.8 * k)))
        if tick > 0 { drawTick(ctx, cx: W / 2, cy: tickMid, d: tick, under: ink.ground) }
        drawSideways(ctx, lines, titleFace, size, cx: W / 2, cy: (titleTop + titleBottom) / 2, colour: ink.title.ui)
        if let author {
            drawSideways(ctx, [author], SpineFace.tapeFoot, authorSize, cx: W / 2, cy: authorMid, colour: ink.foot.ui.withAlphaComponent(0.85))
        }
        wearEdges(ctx, CGRect(x: 0, y: 0, width: W, height: H), seed: stableHash(lines.joined()), k: k, amount: wear)
        if wrapped { drawWrap(ctx, CGRect(x: 0, y: 0, width: W, height: H), seed: seed, k: k) }
        if drawnOn {
            // A child draws where there's room first: above the title, or between it and the foot.
            drawMarks(ctx, CGRect(x: 0, y: 0, width: W, height: H), seed: seed, k: k, spine: true,
                      clear: [2 * k ... max(2 * k, edge - 2 * k), titleBottom + k ... max(titleBottom + k, H - 3 * k)])
        }
        switch sticker {
        case .exRental(let number): drawStoreLabel(ctx, number: number, W: W, top: stickerTop, height: stickerHeight, k: k)
        case .newRelease: drawNewRelease(ctx, W: W, top: stickerTop, height: stickerHeight, k: k)
        case nil: break
        }
    }

    /// The rental store's label, as it was stuck across the spine: white paper, a barcode, the stock number under it.
    private func drawStoreLabel(_ ctx: CGContext, number: String, W: CGFloat, top: CGFloat, height: CGFloat, k: CGFloat) {
        let inset = max(1.5, W * 0.08)
        let rect = CGRect(x: inset, y: top, width: W - 2 * inset, height: height)
        ctx.setShadow(offset: CGSize(width: 0, height: 0.5), blur: 1, color: UIColor(white: 0, alpha: 0.35).cgColor)
        ctx.setFillColor(RGB(0xf6f3ea).cg)
        ctx.fill(rect)
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        // Bars across the spine, of a width the number decides, so each tape's barcode is its own.
        let bars = CGRect(x: rect.minX + rect.width * 0.14, y: rect.minY + rect.height * 0.08, width: rect.width * 0.72, height: rect.height * 0.58)
        var y = bars.minY, seed = stableHash(number)
        ctx.setFillColor(RGB(0x1a1a1a).cg)
        while y < bars.maxY {
            seed = seed &* 1_103_515_245 &+ 12345
            let thick = CGFloat(1 + seed % 3) * max(0.5, 0.45 * k)
            ctx.fill(CGRect(x: bars.minX, y: y, width: bars.width, height: min(thick, bars.maxY - y)))
            y += thick + CGFloat(1 + (seed >> 8) % 2) * max(0.5, 0.45 * k)
        }
        drawSideways(ctx, [number], SpineFace.tapeFoot, min(rect.width * 0.55, 6 * k), cx: rect.midX,
                     cy: rect.minY + rect.height * 0.82, colour: RGB(0x1a1a1a).ui)
    }

    /// The video store's fluorescent sticker, slapped on a little crooked.
    private func drawNewRelease(_ ctx: CGContext, W: CGFloat, top: CGFloat, height: CGFloat, k: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: W / 2, y: top + height / 2)
        ctx.rotate(by: -0.06)
        let rect = CGRect(x: -W * 0.46, y: -height / 2, width: W * 0.92, height: height)
        ctx.setShadow(offset: CGSize(width: 0, height: 0.5), blur: 1, color: UIColor(white: 0, alpha: 0.35).cgColor)
        ctx.setFillColor(RGB(0xff6a13).cg)
        ctx.addPath(UIBezierPath(roundedRect: rect, cornerRadius: W * 0.12).cgPath)
        ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        drawSideways(ctx, ["NEW"], SpineFace.tapeTitle, min(W * 0.5, height / max(1, measure("NEW", SpineFace.tapeTitle)) * 0.8),
                     cx: 0, cy: 0, colour: RGB(0x1d1206).ui)
        ctx.restoreGState()
    }

    /// Draw the spine in its cloth. `mask` draws the same spine as a map for the 3D book's foil, in the cloth given
    /// (black and grey for what's metal, light and dark for what's smooth): no grain, no tick.
    func draw(_ ctx: CGContext, cloth p: Cloth, k: CGFloat, mask: Bool = false) {
        if tape { drawTape(ctx, cloth: p, k: k); return }
        let W = width, H = height
        ctx.setFillColor(p.ground.cg); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        if !mask { grain(ctx, CGRect(x: 0, y: 0, width: W, height: H), alpha: 0.05) }
        // Hairline pairs at the head and the foot, in the foil.
        let hair = max(0.75, 0.7 * k)
        ctx.setFillColor(p.foil.cg)
        for y in [edge, edge + 3 * k, H - edge - hair, H - edge - 3 * k - hair] { ctx.fill(CGRect(x: 0, y: y, width: W, height: hair)) }
        // The volume number, upright, as a series' spines carry it.
        if let n = number {
            drawRun(n, SpineFace.number, numberSize, x: W / 2, baseline: numberMid + SpineFace.number.font(numberSize).capHeight / 2, colour: p.foil.ui)
        }
        if tick > 0, !mask { drawTick(ctx, cx: W / 2, cy: tickMid, d: tick, under: p.ground) }
        drawSideways(ctx, lines, SpineFace.title, size, cx: W / 2, cy: (titleTop + titleBottom) / 2, colour: p.ink.ui)
        if let author {
            // A short rule just before the author.
            ctx.setFillColor(p.foil.cg)
            ctx.fill(CGRect(x: W * 0.36, y: titleBottom + 4 * k, width: W * 0.28, height: hair))
            drawSideways(ctx, [author], SpineFace.author, authorSize, cx: W / 2, cy: authorMid, colour: p.ink.ui.withAlphaComponent(0.78))
        }
    }
}

/// How a tape's spine was printed. The studios' habits, roughly as a shelf of them shows: about half black with the
/// title in the film's colour, most of the rest printed in it, and the family films' clamshells white.
public enum TapeScheme: Sendable {
    case black
    case printed
    case white

    static func of(_ b: ShelfBook) -> TapeScheme {
        let h = stableHash(b.id + "scheme") % 10
        if case .tape(let clamshell) = b.form, clamshell { return h < 7 ? .white : .printed }
        return h < 5 ? .black : .printed
    }

    /// The spine's ground, its head band, its title, and its foot, from the tape's colour.
    func colours(_ p: Cloth) -> (ground: RGB, band: RGB, title: RGB, foot: RGB) {
        let (h, s, l) = p.ground.hsl
        switch self {
        case .printed:
            return (p.ground, p.foil, p.ink, p.ink)
        case .black:
            // The film's colour, lifted until it reads on black.
            let title = RGB(h: h, s: min(1, s * 1.05), l: max(l, 0.55))
            return (RGB(0x121212), p.ground, s < 0.15 ? RGB(0xe9e4d8) : title, RGB(0xb8b4ab))
        case .white:
            // The film's colour, deepened until it reads on white.
            let title = RGB(h: h, s: min(1, s * 1.1), l: min(l, 0.42))
            return (RGB(0xf1eee6), p.ground, s < 0.15 ? RGB(0x1d1b18) : title, RGB(0x55524c))
        }
    }
}

/// A finished book's tick, in a small disc.
private func drawTick(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, d: CGFloat, under: RGB) {
    let dark = (0.299 * Double(under.r) + 0.587 * Double(under.g) + 0.114 * Double(under.b)) / 255 > 0.6
    ctx.setFillColor(RGB(dark ? 0x1d1b18 : 0xfbfaf7).cg)
    ctx.fillEllipse(in: CGRect(x: cx - d / 2, y: cy - d / 2, width: d, height: d))
    ctx.setStrokeColor(RGB(dark ? 0xfbfaf7 : 0x1a1a1a).cg)
    ctx.setLineWidth(d * 0.11)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: cx - d * 0.2, y: cy + d * 0.02))
    ctx.addLine(to: CGPoint(x: cx - d * 0.06, y: cy + d * 0.16))
    ctx.addLine(to: CGPoint(x: cx + d * 0.21, y: cy - d * 0.16))
    ctx.strokePath()
}

/// A book's front board, for the book in your hand: its own cover. Square audiobook art sits at the top of a
/// book-shaped cover with the title on a band below, as a jacket would set it; with no cover, the title on its cloth.
public func drawFront(_ ctx: CGContext, _ w: CGFloat, _ h: CGFloat, _ b: ShelfBook, cover: CGImage?, cloth p: Cloth) {
    ctx.setFillColor(p.ground.cg); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    let art = cover.map { (image: $0, w: CGFloat($0.width), h: CGFloat($0.height)) }
    let square = art.map { abs($0.w / $0.h - 1) < 0.15 } ?? false
    if let art, !square || h <= w * 1.1 {
        fill(art.image, CGRect(x: 0, y: 0, width: w, height: h))
        if b.isTape {
            wearEdges(ctx, CGRect(x: 0, y: 0, width: w, height: h), seed: stableHash(b.id), k: max(1, w / 110), amount: b.wear)
            if b.drawnOn, !b.wrapped { drawMarks(ctx, CGRect(x: 0, y: 0, width: w, height: h), seed: stableHash(b.id + "front"), k: max(1, w / 110), spine: false) }
            if b.wrapped { drawWrap(ctx, CGRect(x: 0, y: 0, width: w, height: h), seed: stableHash(b.id + "front"), k: max(1, w / 110)) }
        }
        if b.isTape, case .exRental = b.sticker { drawRewindSticker(ctx, w, h) }
        return
    }
    if let art { fill(art.image, CGRect(x: 0, y: 0, width: w, height: w)) }
    let band = art == nil ? h : h - w, top = art == nil ? 0 : w
    let face = SpineFace(serif: true, weight: 500, upper: false, tracking: 0, lineHeight: 1.1)
    var size = band * (art == nil ? 0.1 : 0.26), lines = [b.title]
    while size > band * 0.04 {
        lines = wrapWords(b.title, face, size, w * 0.84)
        if lines.count <= (art == nil ? 4 : 2), lines.allSatisfy({ measure($0, face) * size <= w * 0.86 }) { break }
        size *= 0.93
    }
    let shown = Array(lines.prefix(art == nil ? 4 : 2))
    let capMid = face.font(size).capHeight / 2, cy = top + band * 0.42
    for (i, l) in shown.enumerated() {
        drawRun(l, face, size, x: w / 2, baseline: cy + (CGFloat(i) - CGFloat(shown.count - 1) / 2) * size * 1.1 + capMid, colour: p.ink.ui)
    }
    let author = b.author.uppercased()
    let authorSize = min(band * (art == nil ? 0.035 : 0.11), w * 0.8 / max(1, measure(author, SpineFace.label)))
    drawRun(author, SpineFace.label, authorSize, x: w / 2, baseline: h - band * 0.14, colour: p.ink.ui.withAlphaComponent(0.8))
}

/// A sleeve as handled as `amount` says, from 0, crisp, to 1, watched until it's soft: the ink rubbed off along its edges
/// to the card's white beneath, in short broken runs, heaviest at the corners and at the middle of its head, where a
/// finger hooks it off the shelf; the very edge a shade darker where it's turned. Well-worn, scuffs across its face and
/// a crease near its head.
func wearEdges(_ ctx: CGContext, _ r: CGRect, seed: UInt32, k: CGFloat, amount: Double = 0.5) {
    let a = CGFloat(min(max(amount, 0), 1))
    var s = seed | 1
    func next() -> CGFloat { s = s &* 1_664_525 &+ 1_013_904_223; return CGFloat(s >> 8 & 0xffff) / 65535 }
    ctx.saveGState()
    ctx.setFillColor(UIColor(white: 0, alpha: 0.22 * min(1, 0.3 + a * 1.4)).cgColor)
    let line = max(0.6, 0.5 * k)
    ctx.fill([CGRect(x: r.minX, y: r.minY, width: line, height: r.height), CGRect(x: r.maxX - line, y: r.minY, width: line, height: r.height),
              CGRect(x: r.minX, y: r.minY, width: r.width, height: line), CGRect(x: r.minX, y: r.maxY - line, width: r.width, height: line)])
    guard a > 0.03 else { ctx.restoreGState(); return }
    // The long edges, rubbed in runs.
    let edges: [(CGPoint, CGPoint)] = [(CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.minX, y: r.maxY)),
                                       (CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY))]
    for (p0, p1) in edges {
        var t: CGFloat = 0
        while t < 1 {
            // Rubbed in short runs at first; worn through, the runs grow long and close up into a frayed white edge.
            let run = (0.01 + next() * 0.05) * (1 + a * 3), gap = (0.02 + next() * 0.09) * (1.6 - a * 1.3)
            // Corners wear most.
            let corner = 1 - min(t, 1 - t) * 2
            let alpha = min(0.8, (0.10 + 0.32 * next() * (0.4 + corner)) * a * 2.4)
            let y0 = p0.y + (p1.y - p0.y) * t, y1 = p0.y + (p1.y - p0.y) * min(1, t + run)
            let w = max(0.6, (0.5 + next() * 0.9) * k * (0.5 + a * 1.4))
            // A soft fringe, then the bare card at the very edge.
            for (width, strength) in [(w * 2.4, 0.3), (w, 1.0)] {
                ctx.setFillColor(UIColor(white: 1, alpha: alpha * strength).cgColor)
                ctx.fill(CGRect(x: p0.x == r.minX ? p0.x : p0.x - width, y: y0, width: width, height: y1 - y0))
            }
            t += run + gap
        }
    }
    // The head, where a finger hooks it off the shelf: whitest in its middle.
    let hook = a * a
    if hook > 0.05 {
        var t: CGFloat = 0
        while t < 1 {
            let run = 0.03 + next() * 0.08, gap = 0.02 + next() * 0.06
            let middle = 1 - abs(t - 0.5) * 2
            ctx.setFillColor(UIColor(white: 1, alpha: 0.75 * hook * (0.3 + 0.7 * middle) * (0.5 + next() * 0.5)).cgColor)
            let h = max(0.6, (0.8 + next() * 2.2) * k * (0.5 + a))
            ctx.fill(CGRect(x: r.minX + r.width * t, y: r.minY, width: r.width * min(run, 1 - t), height: h))
            t += run + gap
        }
    }
    // Scuffs across the face, from sliding past its neighbours.
    if a > 0.5 {
        ctx.setLineCap(.round)
        for _ in 0..<Int((a - 0.5) * 2 * (8 + r.height / max(1, r.width) * 6)) {
            let x = r.minX + r.width * next(), y = r.minY + r.height * next()
            let len = (0.15 + next() * 0.5) * min(r.width, r.height) * 0.5
            ctx.setStrokeColor(UIColor(white: 1, alpha: 0.05 + 0.1 * next()).cgColor)
            ctx.setLineWidth(max(0.4, 0.35 * k))
            ctx.move(to: CGPoint(x: x, y: y)); ctx.addLine(to: CGPoint(x: x + len * (next() - 0.5) * 0.6, y: y + len))
            ctx.strokePath()
        }
    }
    // A crease across it near the head, light where it folds and dark beneath.
    if a > 0.7 {
        let y = r.minY + r.height * (0.08 + next() * 0.1), tilt = (next() - 0.5) * r.width * 0.25
        for (dy, white, alpha) in [(0.0, 1.0, 0.22), (max(0.8, 0.7 * k), 0.0, 0.2)] {
            ctx.setStrokeColor(UIColor(white: white, alpha: alpha * (a - 0.6) * 2.5).cgColor)
            ctx.setLineWidth(max(0.5, 0.5 * k))
            ctx.move(to: CGPoint(x: r.minX, y: y + dy)); ctx.addLine(to: CGPoint(x: r.maxX, y: y + dy + tilt))
            ctx.strokePath()
        }
    }
    ctx.restoreGState()
}

/// The shop's shrink-wrap, as it reads from across a room: a faint milky veil over the print, a soft band or two where
/// the plastic catches the lamp, and a few sharp creases, most where it was folded over the ends.
func drawWrap(_ ctx: CGContext, _ r: CGRect, seed: UInt32, k: CGFloat) {
    var s = seed | 1
    func next() -> CGFloat { s = s &* 1_664_525 &+ 1_013_904_223; return CGFloat(s >> 8 & 0xffff) / 65535 }
    ctx.saveGState()
    ctx.setFillColor(UIColor(white: 1, alpha: 0.06).cgColor)
    ctx.fill(r)
    let space = CGColorSpaceCreateDeviceRGB()
    for _ in 0..<(1 + Int(next() * 1.99)) {
        let y = r.minY + r.height * (0.15 + next() * 0.7), reach = r.height * (0.05 + next() * 0.07)
        let tilt = r.width * (0.4 + next() * 0.6)
        let colours = [UIColor(white: 1, alpha: 0).cgColor, UIColor(white: 1, alpha: 0.16 + next() * 0.1).cgColor, UIColor(white: 1, alpha: 0).cgColor]
        let g = CGGradient(colorsSpace: space, colors: colours as CFArray, locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: r.minX, y: y - reach), end: CGPoint(x: r.minX + tilt * 0.3, y: y + reach),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    ctx.setLineCap(.round); ctx.setLineJoin(.round)
    for i in 0..<(4 + Int(next() * 4)) {
        // Folds gather at the head and the foot.
        let end = i % 3 == 2 ? next() : (i % 2 == 0 ? next() * 0.12 : 1 - next() * 0.12)
        var p = CGPoint(x: r.minX + r.width * next(), y: r.minY + r.height * end)
        ctx.setStrokeColor(UIColor(white: 1, alpha: 0.28 + next() * 0.22).cgColor)
        ctx.setLineWidth(max(0.5, 0.45 * k))
        ctx.move(to: p)
        for _ in 0..<2 {
            p = CGPoint(x: p.x + (next() - 0.5) * r.width * 0.5, y: p.y + (next() - 0.5) * min(r.height * 0.08, r.width * 0.8))
            ctx.addLine(to: p)
        }
        ctx.strokePath()
    }
    ctx.restoreGState()
}

/// What a child leaves on the family's tapes with school markers: hearts, some coloured in with the streaks a felt
/// tip leaves, and bows, in one or two bright inks, a little wobbly. On a spine they keep to its width and go first where
/// there's room (`clear`, ranges from the top); on a cover they're scattered across it.
func drawMarks(_ ctx: CGContext, _ r: CGRect, seed: UInt32, k: CGFloat, spine: Bool, clear: [ClosedRange<CGFloat>] = []) {
    var s = seed | 1
    func next() -> CGFloat { s = s &* 1_664_525 &+ 1_013_904_223; return CGFloat(s >> 8 & 0xffff) / 65535 }
    let inks = [RGB(0xff4fa3), RGB(0xa64dff), RGB(0xff2e4d), RGB(0x16b9b1), RGB(0xffa81a)]
    let first = inks[Int(next() * 4.99)], second = inks[Int(next() * 4.99)]
    let count = spine ? 2 + Int(next() * 1.99) : 4 + Int(next() * 3.99)
    for i in 0..<count {
        var size: CGFloat, cx: CGFloat, cy: CGFloat
        if spine {
            size = r.width * (0.78 + next() * 0.2)
            cx = r.midX + (next() - 0.5) * r.width * 0.12
            let room = clear.filter { $0.upperBound - $0.lowerBound >= size * 0.8 }
            if i == 0, let place = room.isEmpty ? nil : room[Int(next() * CGFloat(room.count) * 0.999)] {
                size = min(size, place.upperBound - place.lowerBound)
                cy = place.lowerBound + (place.upperBound - place.lowerBound) * (0.3 + next() * 0.4)
            } else {
                cy = r.minY + r.height * (0.15 + next() * 0.7)
            }
        } else {
            size = min(r.width, r.height) * (0.12 + next() * 0.14)
            cx = r.minX + r.width * (0.1 + next() * 0.8)
            cy = r.minY + r.height * (0.08 + next() * 0.84)
        }
        let ink = (next() < 0.65 ? first : second).ui
        let wobble = { (v: CGFloat) -> CGFloat in v + (next() - 0.5) * size * 0.06 }
        ctx.saveGState()
        ctx.translateBy(x: cx, y: cy)
        ctx.rotate(by: (next() - 0.5) * 0.7)
        let pen = max(1, size * 0.1)
        ctx.setLineCap(.round); ctx.setLineJoin(.round)
        if next() < 0.68 {
            let p = CGMutablePath(), u = size
            p.move(to: CGPoint(x: 0, y: wobble(0.42 * u)))
            p.addCurve(to: CGPoint(x: wobble(-0.5 * u), y: wobble(-0.08 * u)), control1: CGPoint(x: -0.12 * u, y: 0.28 * u), control2: CGPoint(x: -0.5 * u, y: 0.15 * u))
            p.addCurve(to: CGPoint(x: wobble(0), y: wobble(-0.2 * u)), control1: CGPoint(x: -0.5 * u, y: -0.45 * u), control2: CGPoint(x: -0.05 * u, y: -0.45 * u))
            p.addCurve(to: CGPoint(x: wobble(0.5 * u), y: wobble(-0.08 * u)), control1: CGPoint(x: 0.05 * u, y: -0.45 * u), control2: CGPoint(x: 0.5 * u, y: -0.45 * u))
            p.addCurve(to: CGPoint(x: 0, y: 0.42 * u), control1: CGPoint(x: 0.5 * u, y: 0.15 * u), control2: CGPoint(x: 0.12 * u, y: 0.28 * u))
            if next() < 0.5 {
                // Coloured in, back and forth: streaky where the strokes overlap.
                ctx.saveGState()
                ctx.addPath(p); ctx.clip()
                ctx.setStrokeColor(ink.withAlphaComponent(0.5).cgColor)
                ctx.setLineWidth(pen * 1.3)
                var x = -0.6 * u, down = true
                while x < 0.6 * u {
                    ctx.move(to: CGPoint(x: x, y: down ? -0.5 * u : 0.5 * u))
                    ctx.addLine(to: CGPoint(x: x + pen * 1.1, y: down ? 0.5 * u : -0.5 * u))
                    ctx.strokePath()
                    x += pen * 1.1; down.toggle()
                }
                ctx.restoreGState()
            }
            ctx.addPath(p)
        } else {
            let u = size
            let p = CGMutablePath()
            for side: CGFloat in [-1, 1] {
                p.move(to: .zero)
                p.addCurve(to: CGPoint(x: wobble(side * 0.5 * u), y: wobble(-0.2 * u)), control1: CGPoint(x: side * 0.15 * u, y: -0.32 * u), control2: CGPoint(x: side * 0.42 * u, y: -0.4 * u))
                p.addCurve(to: .zero, control1: CGPoint(x: side * 0.58 * u, y: 0.05 * u), control2: CGPoint(x: side * 0.22 * u, y: 0.16 * u))
                p.move(to: CGPoint(x: side * 0.04 * u, y: 0.05 * u))
                p.addLine(to: CGPoint(x: wobble(side * 0.24 * u), y: wobble(0.46 * u)))
            }
            p.addEllipse(in: CGRect(x: -0.08 * u, y: -0.08 * u, width: 0.16 * u, height: 0.16 * u))
            ctx.addPath(p)
        }
        ctx.setStrokeColor(ink.withAlphaComponent(0.9).cgColor)
        ctx.setLineWidth(pen)
        ctx.strokePath()
        ctx.restoreGState()
    }
}

/// The rental store's round sticker, on the cover's lower corner: yellow, ringed in red, asking you to be kind.
private func drawRewindSticker(_ ctx: CGContext, _ w: CGFloat, _ h: CGFloat) {
    let d = w * 0.3, cx = w * 0.78, cy = h * 0.86
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: d * 0.02), blur: d * 0.05, color: UIColor(white: 0, alpha: 0.4).cgColor)
    ctx.setFillColor(RGB(0xffd23f).cg)
    ctx.fillEllipse(in: CGRect(x: cx - d / 2, y: cy - d / 2, width: d, height: d))
    ctx.restoreGState()
    ctx.setStrokeColor(RGB(0xd7261e).cg)
    ctx.setLineWidth(d * 0.06)
    ctx.strokeEllipse(in: CGRect(x: cx - d * 0.42, y: cy - d * 0.42, width: d * 0.84, height: d * 0.84))
    let face = SpineFace.tapeTitle, ink = RGB(0xb3171a).ui
    for (i, line) in ["BE KIND", "REWIND"].enumerated() {
        let size = min(d * 0.2, d * 0.62 / max(1, measure(line, face)))
        drawRun(line, face, size, x: cx, baseline: cy + (i == 0 ? -d * 0.04 : d * 0.2), colour: ink)
    }
}

/// A picture filling a rectangle, cropped to its shape.
private func fill(_ image: CGImage, _ rect: CGRect) {
    let iw = CGFloat(image.width), ih = CGFloat(image.height)
    let scale = max(rect.width / iw, rect.height / ih)
    let w = rect.width / scale, h = rect.height / scale
    if let crop = image.cropping(to: CGRect(x: (iw - w) / 2, y: (ih - h) / 2, width: w, height: h)) { UIImage(cgImage: crop).draw(in: rect) }
}

private func wrapWords(_ text: String, _ face: SpineFace, _ size: CGFloat, _ maxWidth: CGFloat) -> [String] {
    var lines: [String] = [], line = ""
    for word in text.split(separator: " ").map(String.init) {
        let t = line.isEmpty ? word : "\(line) \(word)"
        if !line.isEmpty, measure(t, face) * size > maxWidth { lines.append(line); line = word } else { line = t }
    }
    if !line.isEmpty { lines.append(line) }
    return lines
}
