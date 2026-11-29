import QuartzCore

// The shelves' speed, as an app measures it on a real device: how long they take to appear, how smoothly they move.
// The shelves only report; an app that wants the numbers sets `Measuring.sink` (Ribbon's SpeedPass, in a measurement
// build). With no sink each call is one check of nil.

/// Where the shelves' measurements go.
public protocol MeasuringSink: AnyObject, Sendable {
    /// A moment in the shelves' making, the first time it happens: "laid out", "shown", "first 3D frame".
    func mark(_ moment: String)
    /// How long something on the main thread took.
    func took(_ what: String, _ seconds: CFTimeInterval)
    /// A 3D view has drawn a frame. Called on SceneKit's drawing thread.
    func frame()
}

public enum Measuring {
    /// Set once, at launch, before any shelf is made.
    nonisolated(unsafe) public static var sink: MeasuringSink?
}

/// A moment in the bookcase's making, the first time it happens.
@inline(__always) public func measured(_ moment: String) {
    Measuring.sink?.mark(moment)
}

/// How long something on the main thread took, timed around it: "making a 3D view", "a shelf's still picture".
@inline(__always) public func measured<T>(_ what: String, _ work: () -> T) -> T {
    guard let sink = Measuring.sink else { return work() }
    let start = CACurrentMediaTime()
    defer { sink.took(what, CACurrentMediaTime() - start) }
    return work()
}

/// A 3D view has drawn a frame.
@inline(__always) public func measuredFrame() {
    Measuring.sink?.frame()
}
