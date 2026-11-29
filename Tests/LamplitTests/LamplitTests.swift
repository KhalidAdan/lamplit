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

/// The faces the studios printed spines in, as an app would give them.
let studioFaces: [TapeFace] = [
    TapeFace(tracking: 0.01, lineHeight: 0.95) { UIFont(name: "Futura-CondensedExtraBold", size: $0) ?? .boldSystemFont(ofSize: $0) },
    TapeFace(tracking: 0.03) { UIFont(name: "DINCondensed-Bold", size: $0) ?? .boldSystemFont(ofSize: $0) },
    TapeFace(tracking: 0.02) { UIFont(name: "Impact", size: $0) ?? .boldSystemFont(ofSize: $0) },
    TapeFace(upper: false, tracking: 0) { UIFont(name: "Rockwell-Bold", size: $0) ?? .boldSystemFont(ofSize: $0) },
    TapeFace(tracking: 0.14) { UIFont(name: "Futura-Medium", size: $0) ?? .systemFont(ofSize: $0) },
    TapeFace(upper: false, tracking: 0) { UIFont(name: "Georgia-Bold", size: $0) ?? .boldSystemFont(ofSize: $0) },
]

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

    func testEveryTapeKeepsItsLookAndTheShelfVaries() {
        let saved = LamplitStyle.current
        defer { LamplitStyle.current = saved }
        LamplitStyle.current.tapeFaces = studioFaces
        let tapes = (0..<60).map { tape($0, "Tape \($0)") }
        let layouts = tapes.map { SpineLayout($0, k: 1) }
        XCTAssertEqual(SpineLayout(tapes[7], k: 1).titleFace.custom, layouts[7].titleFace.custom, "the same tape, the same face")
        XCTAssertGreaterThan(Set(layouts.compactMap(\.titleFace.custom)).count, 3, "a shelf has many faces")
        let black = layouts.filter { $0.scheme == .black }.count
        XCTAssertTrue((15...45).contains(black), "about half are black spines: \(black) of 60")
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
                      "Turbo Cop II", "Laser Lagoon", "Ghosts of Grover Street", "Detention Club", "Rad Racers", "Jaws",
                      "Moonlight Rollerdrome", "Iron Mustang", "Satellite Summer", "Volcano High", "Code Name: Cassette"]
        let colours: [UInt32] = [0xe8366e, 0x0f6e8c, 0xc2410c, 0x5b21b6, 0x7f1d1d, 0x15803d, 0xdb2777, 0x1d4ed8, 0xf5d327, 0x111111,
                                 0xffffff, 0x2a9d8f, 0xe76f51, 0x264653, 0xf4a261, 0x8338ec]
        let books = titles.enumerated().map { tape($0.offset, $0.element, clamshell: $0.offset % 4 == 3) }
        var cloths: [String: Cloth] = [:]
        for (i, b) in books.enumerated() { cloths[b.coverHash!] = .printed(RGB(colours[i])) }
        let saved = LamplitStyle.current
        defer { LamplitStyle.current = saved }
        LamplitStyle.current.caseBack = RGB(0x3a2414)
        LamplitStyle.current.caseBoard = RGB(0xa8733f)
        LamplitStyle.current.grain = true
        LamplitStyle.current.mood = .archive
        LamplitStyle.current.labelInk = UIColor(red: 1, green: 0.93, blue: 0.8, alpha: 0.6)
        LamplitStyle.current.tapeFaces = studioFaces
        let width: CGFloat = 1100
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

/// The home's case: covers face-out on top, sections in the app's order, stickers.
final class HomeCaseTests: XCTestCase {
    private func tape(_ id: String, _ title: String, section: String, faceOut: Bool = false, sticker: TapeSticker? = nil) -> ShelfBook {
        ShelfBook(id: id, title: title, author: "1987 · PG", words: 0, coverHash: "c-\(id)", added: nil, fraction: 0.3,
                  finished: false, source: id, form: .tape(clamshell: false), faceOut: faceOut, section: section, sticker: sticker)
    }

    func testAFaceOutTapeTakesItsCoversWidth() {
        let shelves = layoutCase([tape("a", "Neon Dragnet", section: "Keep watching", faceOut: true)], width: 900, k: 1,
                                 cloths: [:], arrangement: .asGiven)
        let item = shelves[0][0]
        XCTAssertEqual(item.w, (item.h * TapeModel.depthRatio(clamshell: false)).rounded())
        XCTAssertGreaterThan(item.w, item.spine.width * 2)
    }

    func testTheAppsOrderStandsAndEachSectionStartsAShelf() {
        let books = [tape("a", "Zed", section: "Keep watching", faceOut: true), tape("b", "Alpha", section: "Keep watching", faceOut: true),
                     tape("c", "Mid", section: "Up next"), tape("d", "Beta", section: "Up next")]
        let shelves = layoutCase(books, width: 1400, k: 1, cloths: [:], arrangement: .asGiven)
        XCTAssertEqual(shelves.map { $0.map(\.id) }, [["a", "b"], ["c", "d"]])
        XCTAssertEqual(shelves[0][0].label, "Keep watching")
        XCTAssertNil(shelves[0][1].label)
        XCTAssertEqual(shelves[1][0].label, "Up next")
    }

    func testCoversThatDontFitTheFirstShelfStandSpineOut() {
        let books = (0..<20).map { tape("w\($0)", "Tape \($0)", section: "Keep watching", faceOut: true) }
            + [tape("n", "Next", section: "Up next")]
        let shelves = layoutCase(books, width: 900, k: 1, cloths: [:], arrangement: .asGiven)
        XCTAssertTrue(shelves[0].allSatisfy(\.book.faceOut), "the first shelf is all covers")
        XCTAssertTrue(shelves[1].allSatisfy { !$0.book.faceOut }, "the rest of the section stands spine-out")
        XCTAssertEqual(shelves[1].first?.label, nil, "still the same section: no new label")
        XCTAssertEqual(shelves.last?.first?.id, "n", "the next section starts a shelf of its own")
        XCTAssertEqual(shelves.flatMap { $0 }.count, 21)
    }

    func testTitlesStillFitAroundStickers() {
        for sticker: TapeSticker? in [.exRental(number: "0427"), .newRelease, nil] {
            let s = SpineLayout(tape("x", "The Babysitter's Secret: Part Two", section: "s", sticker: sticker), k: 1)
            let longest = s.lines.map { Lamplit.measure($0, SpineFace.tapeTitle) }.max()! * s.size
            XCTAssertLessThanOrEqual(longest, s.titleBottom - s.titleTop + 0.5)
            if sticker != nil {
                let clear = s.stickerTop + s.stickerHeight <= s.titleTop || s.stickerTop >= s.titleBottom
                XCTAssertTrue(clear, "the sticker doesn't cover the title")
            }
        }
    }

    /// Draws the home's top two shelves to pictures: LAMPLIT_SNAPSHOT keeps them, as for the tape shelf.
    func testAHomeCaseDraws() throws {
        let colours: [UInt32] = [0xe8366e, 0x0f6e8c, 0xc2410c, 0x5b21b6, 0x7f1d1d, 0x15803d, 0xdb2777, 0x1d4ed8, 0xf5d327, 0x111111]
        func cover(_ title: String, _ c: UInt32) -> CGImage {
            UIGraphicsImageRenderer(size: CGSize(width: 200, height: 300)).image { ctx in
                UIColor(cgColor: RGB(c).cg).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 200, height: 300))
                UIColor.black.withAlphaComponent(0.35).setFill(); ctx.fill(CGRect(x: 0, y: 190, width: 200, height: 110))
                (title.uppercased() as NSString).draw(in: CGRect(x: 12, y: 20, width: 176, height: 160),
                    withAttributes: [.font: UIFont.systemFont(ofSize: 34, weight: .black, width: .condensed), .foregroundColor: UIColor.white])
            }.cgImage!
        }
        let top = ["Neon Dragnet", "The Last Arcade", "Laser Lagoon", "Rad Racers", "Volcano High", "Turbo Cop II"]
        let below = ["Mall Rats From Mars", "Summer at Camp Kickback", "Midnight Paper Route", "Ghosts of Grover Street",
                     "Detention Club", "Cyber Ninja Academy", "Iron Mustang", "Prom Night Robots", "Satellite Summer",
                     "Skate or Die Trying", "Zombie Pizza Party", "Code Name: Cassette", "Fast Lane Freddy", "Jaws"]
        var books: [ShelfBook] = [], cloths: [String: Cloth] = [:], covers: [String: CGImage] = [:]
        for (i, t) in top.enumerated() {
            let b = tape("t\(i)", t, section: "Keep watching", faceOut: true, sticker: i % 2 == 0 ? .exRental(number: "04\(10 + i)") : nil)
            books.append(b); covers[b.coverHash!] = cover(t, colours[i % colours.count]); cloths[b.coverHash!] = .printed(RGB(colours[i % colours.count]))
        }
        for (i, t) in below.enumerated() {
            let sticker: TapeSticker? = i % 5 == 1 ? .newRelease : i % 3 == 0 ? .exRental(number: "0\(300 + i * 7)") : nil
            let b = tape("b\(i)", t, section: "Up next", sticker: sticker)
            books.append(b); cloths[b.coverHash!] = .printed(RGB(colours[(i + 3) % colours.count]))
        }
        let saved = LamplitStyle.current
        defer { LamplitStyle.current = saved }
        LamplitStyle.current.caseBack = RGB(0x3a2414)
        LamplitStyle.current.caseBoard = RGB(0xa8733f)
        LamplitStyle.current.grain = true
        LamplitStyle.current.mood = .archive
        LamplitStyle.current.labelInk = UIColor(red: 1, green: 0.93, blue: 0.8, alpha: 0.6)
        LamplitStyle.current.tapeFaces = studioFaces
        let width: CGFloat = 1100
        let shelves = layoutCase(books, width: width, k: 1, cloths: cloths, arrangement: .asGiven, covers: covers)
        let folder = ProcessInfo.processInfo.environment["LAMPLIT_SNAPSHOT"] ?? NSTemporaryDirectory()
        for (i, items) in shelves.prefix(2).enumerated() {
            let row = ShelfRow(id: i, items: items, width: width, k: 1, scale: 2)
            let renderer = SCNRenderer(device: GraphicsCard.device, options: nil)
            renderer.scene = row.scene
            renderer.pointOfView = row.camera
            let image = renderer.snapshot(atTime: 0, with: CGSize(width: width * 2, height: (row.height * 2).rounded()), antialiasingMode: .multisampling4X)
            let url = URL(fileURLWithPath: folder).appendingPathComponent("home-shelf-\(i).png")
            try image.pngData()?.write(to: url)
            print("SNAPSHOT \(url.path)")
        }
    }
}
