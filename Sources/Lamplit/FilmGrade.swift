import SceneKit

/// The picture developed as a print would hold it, under the bulb: a white point above the brightest the scene throws,
/// so whites roll off along a shoulder and keep the bulb's warmth instead of clipping to a colourless white, and the
/// white balance leaned warm, as daylight film sees a household bulb. Done in the camera's own tone mapping, so it costs
/// nothing a frame. (A lookup table was tried: SceneKit read its values in another colour space, so even one that should
/// change nothing darkened or brightened the picture.)
public enum FilmGrade {
    public static var whitePoint: CGFloat = 1.6
    public static var warmth: CGFloat = 1.0

    static func apply(_ cam: SCNCamera) {
        cam.whitePoint = whitePoint
        cam.whiteBalanceTemperature = warmth
    }
}
