import UIKit

/// What the shelves borrow from the app that shows them: the colour behind the scene, the colour of your place in a
/// book, and the two typefaces the spines are set in. An app sets it once, at launch, before any shelf is made.
public struct LamplitStyle {
    /// Behind the case, the app's own background, so nothing shows where the scene ends.
    public var canvas: UIColor
    /// The ribbon that marks your place.
    public var place: UIColor
    /// The serif the titles are set in, at a size and a variable-font weight (400 is regular).
    public var text: (_ size: CGFloat, _ weight: CGFloat) -> UIFont
    /// The sans the surnames and small type are set in.
    public var ui: (_ size: CGFloat, _ weight: CGFloat) -> UIFont

    public init(
        canvas: UIColor,
        place: UIColor,
        text: @escaping (_ size: CGFloat, _ weight: CGFloat) -> UIFont,
        ui: @escaping (_ size: CGFloat, _ weight: CGFloat) -> UIFont
    ) {
        self.canvas = canvas
        self.place = place
        self.text = text
        self.ui = ui
    }

    /// The system's faces on near-black, until an app says otherwise.
    public static var current = LamplitStyle(
        canvas: UIColor(white: 0.04, alpha: 1),
        place: UIColor(red: 0.96, green: 0.65, blue: 0.14, alpha: 1),
        text: { size, weight in .systemFont(ofSize: size, weight: UIFont.Weight((weight - 400) / 500)) },
        ui: { size, weight in .systemFont(ofSize: size, weight: UIFont.Weight((weight - 400) / 500)) }
    )
}
