import UIKit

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
