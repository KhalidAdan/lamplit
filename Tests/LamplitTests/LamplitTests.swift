import SceneKit
import UIKit
import XCTest
@testable import Lamplit

/// What moving the shelves out of the app could break without a crash: the textures came from the app's bundle and now
/// come from the package's, and the spines' faces now come from the app through `LamplitStyle`.
final class LamplitTests: XCTestCase {
    func testTheClothAndTheStudioAreInThePackage() {
        XCTAssertNotNil(BookTextures.studio, "the studio's light")
        XCTAssertNotNil(BookTextures.clothColour, "the cloth's colour")
        XCTAssertNotNil(BookTextures.clothNormal, "the cloth's weave")
        XCTAssertNotNil(BookTextures.clothRough, "the cloth's roughness")
    }

    func testSpinesAreSetInTheFacesTheAppGives() {
        let saved = LamplitStyle.current
        defer { LamplitStyle.current = saved }
        LamplitStyle.current.text = { size, _ in UIFont(name: "Courier", size: size)! }
        let face = SpineFace(serif: true, weight: 400, upper: true, tracking: 0, lineHeight: 1)
        XCTAssertEqual(face.font(20).familyName, "Courier")
    }

    func testBooksStandOnShelvesNewestFirst() {
        let now = Date()
        let books = (0..<40).map { i in
            ShelfBook(
                id: "book-\(i)", title: "Book \(i)", author: "A. Writer", words: 90_000, coverHash: nil,
                added: now.addingTimeInterval(Double(-i) * 86_400), fraction: 0, finished: false, source: i
            )
        }
        let shelves = layoutCase(books, width: 900, k: 1, cloths: [:])
        XCTAssertGreaterThan(shelves.count, 1, "forty novels fill more than one shelf 900 points wide")
        XCTAssertEqual(shelves.flatMap { $0 }.count, 40)
        XCTAssertEqual(shelves.first?.first?.id, "book-0")
    }
}

/// Tapes: the same machinery, a different object.
final class TapeTests: XCTestCase {
    private func tape(_ i: Int, _ title: String, clamshell: Bool = false, foot: String = "1986 · PG") -> ShelfBook {
        ShelfBook(id: "tape-\(i)", title: title, author: foot, words: 0, coverHash: "cover-\(i)",
                  added: Date().addingTimeInterval(Double(-i) * 86_400), fraction: i == 2 ? 0.4 : 0, finished: i == 5,
                  source: i, form: .tape(clamshell: clamshell))
    }

    func testEveryTapeOfAKindIsTheSameSize() {
        let a = SpineLayout(tape(0, "Neon Dragnet"), k: 1), b = SpineLayout(tape(1, "The Babysitter's Secret: Part Two"), k: 1)
        XCTAssertEqual(a.width, b.width)
        XCTAssertEqual(a.height, b.height)
        let clam = SpineLayout(tape(2, "Laser Lagoon", clamshell: true), k: 1)
        XCTAssertGreaterThan(clam.width, a.width, "a clamshell is fatter")
        XCTAssertGreaterThan(clam.height, a.height, "and taller")
    }

    func testATapesTitleFitsItsSpineAndNeverCuts() {
        for title in ["Jaws", "Neon Dragnet", "Summer at Camp Kickback", "The Babysitter's Secret: Part Two"] {
            let s = SpineLayout(tape(0, title), k: 1)
            XCTAssertTrue(s.tape)
            XCTAssertEqual(s.lines.joined(separator: " "), title.uppercased(), "nothing cut from \(title)")
            let longest = s.lines.map { Lamplit.measure($0, SpineFace.tapeTitle) }.max()! * s.size
            XCTAssertLessThanOrEqual(longest, s.titleBottom - s.titleTop + 0.5, "\(title) fits along its spine")
            XCTAssertGreaterThan(s.size, 7, "\(title) is still readable")
        }
    }

    func testAPrintedColourIsTheColourItselfWithInkThatReads() {
        let red = Cloth.printed(RGB(0xd8262e)), yellow = Cloth.printed(RGB(0xf5d327))
        XCTAssertEqual(red.ground, RGB(0xd8262e))
        XCTAssertEqual(red.ink, RGB(0xfbf7ee), "light ink on a strong red")
        XCTAssertEqual(yellow.ink, Cloth.darkInk, "dark ink on yellow")
    }

    func testBooksAreUnchangedByTapes() {
        let book = ShelfBook(id: "b", title: "A Book", author: "A. Writer", words: 90_000, coverHash: nil, added: nil,
                             fraction: 0, finished: false, source: 0)
        XCTAssertEqual(book.form, .book)
        XCTAssertFalse(SpineLayout(book, k: 1).tape)
    }

    /// Draws a shelf of tapes to a picture, for looking at: set LAMPLIT_SNAPSHOT to a folder to keep it.
    func testAShelfOfTapesDraws() throws {
        let titles = ["Neon Dragnet", "Mall Rats From Mars", "Summer at Camp Kickback", "The Last Arcade", "Midnight Paper Route",
                      "Turbo Cop II", "Laser Lagoon", "Ghosts of Grover Street", "Detention Club", "Rad Racers", "Jaws"]
        let colours: [UInt32] = [0xe8366e, 0x0f6e8c, 0xc2410c, 0x5b21b6, 0x7f1d1d, 0x15803d, 0xdb2777, 0x1d4ed8, 0xf5d327, 0x111111, 0xffffff]
        let books = titles.enumerated().map { tape($0.offset, $0.element, clamshell: $0.offset % 4 == 3) }
        var cloths: [String: Cloth] = [:]
        for (i, b) in books.enumerated() { cloths[b.coverHash!] = .printed(RGB(colours[i])) }
        let saved = LamplitStyle.current
        defer { LamplitStyle.current = saved }
        LamplitStyle.current.caseBack = RGB(0xe9e4da)
        LamplitStyle.current.caseBoard = RGB(0xf1ede5)
        LamplitStyle.current.grain = false
        LamplitStyle.current.labelInk = UIColor(white: 0.1, alpha: 0.55)
        let width: CGFloat = 900
        let shelves = layoutCase(books, width: width, k: 1, cloths: cloths)
        let row = ShelfRow(id: 0, items: shelves[0], width: width, k: 1, scale: 2)
        let renderer = SCNRenderer(device: GraphicsCard.device, options: nil)
        renderer.scene = row.scene
        renderer.pointOfView = row.camera
        let image = renderer.snapshot(atTime: 0, with: CGSize(width: width * 2, height: (row.height * 2).rounded()), antialiasingMode: .multisampling4X)
        XCTAssertGreaterThan(image.size.width, 0)
        if let folder = ProcessInfo.processInfo.environment["LAMPLIT_SNAPSHOT"] ?? Optional(NSTemporaryDirectory()) {
            let url = URL(fileURLWithPath: folder).appendingPathComponent("tape-shelf.png")
            try image.pngData()?.write(to: url)
            print("SNAPSHOT \(url.path)")
        }
    }
}
