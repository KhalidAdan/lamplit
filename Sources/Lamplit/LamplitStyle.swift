import UIKit

/// How the shelves are lit and how the picture is developed, as a cinematographer would choose.
public enum LightingMood: Sendable {
    /// Ribbon's: a lamp-lit study after Néstor Almendros, a little under-exposed, colour kept muted, dark walnut.
    case study
    /// A collection at night under warm lamps, shot like a film: soft lamps aimed down the spines with the case's back left
    /// to fall into shadow, a faint warm fill from the room, deep contact shadows, satin oak, and a picture developed with
    /// a glow on its highlights, a little grain, and a vignette.
    case archive
}

/// A typeface a tape's spine may be printed in.
public struct TapeFace: Sendable {
    /// The font at a size. Called from the threads that make shelves.
    public var font: @Sendable (_ size: CGFloat) -> UIFont
    /// Set in capitals, as most spines were, or as the title is written.
    public var upper: Bool
    /// Letter spacing, as a part of the size.
    public var tracking: CGFloat
    public var lineHeight: CGFloat

    public init(upper: Bool = true, tracking: CGFloat = 0.01, lineHeight: CGFloat = 0.98, font: @escaping @Sendable (_ size: CGFloat) -> UIFont) {
        self.font = font; self.upper = upper; self.tracking = tracking; self.lineHeight = lineHeight
    }
}

/// What the shelves borrow from the app that shows them: the colour behind the scene, the colour of your place in a
/// book, the two typefaces the spines are set in, and the case itself. An app sets it once, at launch, before any shelf
/// is made.
public struct LamplitStyle {
    /// Behind the case, the app's own background, so nothing shows where the scene ends.
    public var canvas: UIColor
    /// The ribbon that marks your place.
    public var place: UIColor
    /// The serif the titles are set in, at a size and a variable-font weight (400 is regular).
    public var text: (_ size: CGFloat, _ weight: CGFloat) -> UIFont
    /// The sans the surnames and small type are set in.
    public var ui: (_ size: CGFloat, _ weight: CGFloat) -> UIFont
    /// The case: its back and its boards.
    public var caseBack: RGB
    public var caseBoard: RGB
    /// Bare wood shows its grain; a painted case doesn't.
    public var grain: Bool
    /// The lettering of the labels on the shelves' edges.
    public var labelInk: UIColor
    /// The faces tapes' titles are printed in, as each studio set its own: every tape takes one of them, the same one
    /// on every device. None, and every tape is set in the `ui` face, heavy.
    public var tapeFaces: [TapeFace] = []
    /// How the shelves are lit and the picture developed.
    public var mood: LightingMood = .study
    /// How much thicker than life a tape's spine is drawn: a third again by default, to read across a room; 1 for a
    /// shelf as it really stands.
    public var tapeThickness: CGFloat = 1.35
    /// One bare bulb lighting the whole case, instead of a lamp under each shelf: where it hangs, and how warm. Each
    /// shelf takes its light from the same bulb, so the lower ones, further from it, are a little darker.
    public var bulb: Bulb?
    /// Develop the picture as a print (FilmGrade): whites rolling off warm rather than clipping.
    public var filmGrade = false
    /// How far each shelf's camera looks down on it, in degrees: Ribbon's 6 shows the books' tops; 0 looks square at
    /// each shelf, so stacked shelves don't all show their tops, as no one pair of eyes could see them.
    public var tilt: CGFloat = 6
    /// The colour of the shelves' lamps, in kelvin.
    public var lampTemperature: CGFloat = 3000
    /// In the archive, the tape you're on tips into a light of its own (the catch light) rather than glowing at its
    /// edges. Always so under a `bulb`.
    public var catchLight = false
    /// How much light the room gives back, as a part of the mood's own: the environment's neutral fill and the warm
    /// bounce. Less is darker and keeps the lamps' warmth.
    public var roomLight: CGFloat = 1
    /// When a tape is taken down (`ShelfRow.present`), the lens finds it: the tape in your hand sharp, the shelf it came
    /// from softening behind it, at `handAperture` (an f-stop; smaller is softer).
    public var focusInHand = false
    public var handAperture: CGFloat = 1.2

    /// Dark walnut, as Ribbon's study has it.
    public static let walnut = (back: RGB(0x1f1610), board: RGB(0x3b2a1c))

    public init(
        canvas: UIColor,
        place: UIColor,
        text: @escaping (_ size: CGFloat, _ weight: CGFloat) -> UIFont,
        ui: @escaping (_ size: CGFloat, _ weight: CGFloat) -> UIFont,
        caseBack: RGB = LamplitStyle.walnut.back,
        caseBoard: RGB = LamplitStyle.walnut.board,
        grain: Bool = true,
        labelInk: UIColor = UIColor(white: 1, alpha: 0.5)
    ) {
        self.canvas = canvas
        self.place = place
        self.text = text
        self.ui = ui
        self.caseBack = caseBack
        self.caseBoard = caseBoard
        self.grain = grain
        self.labelInk = labelInk
    }

    /// The system's faces on near-black, in walnut, until an app says otherwise. Set once, on the main thread, before
    /// any shelf is made; after that only read, from whichever thread is making a shelf.
    nonisolated(unsafe) public static var current = LamplitStyle(
        canvas: UIColor(white: 0.04, alpha: 1),
        place: UIColor(red: 0.96, green: 0.65, blue: 0.14, alpha: 1),
        text: { size, weight in .systemFont(ofSize: size, weight: UIFont.Weight((weight - 400) / 500)) },
        ui: { size, weight in .systemFont(ofSize: size, weight: UIFont.Weight((weight - 400) / 500)) }
    )
}

/// A bare bulb hanging in front of the case: `above` the case's top and `out` from the spines, in points at k = 1,
/// across the case at `across` (0 its left, 1 its right). Small, so its shadows are hard; warm, as a household bulb is.
public struct Bulb: Sendable {
    public var above: CGFloat
    public var out: CGFloat
    public var across: CGFloat
    public var temperature: CGFloat
    /// The cool light of a TV behind you, on low: a faint blue from in front and below. 0 for none.
    public var tvGlow: CGFloat

    public init(above: CGFloat = 260, out: CGFloat = 650, across: CGFloat = 0.5, temperature: CGFloat = 2300, tvGlow: CGFloat = 1) {
        self.above = above; self.out = out; self.across = across; self.temperature = temperature; self.tvGlow = tvGlow
    }
}
