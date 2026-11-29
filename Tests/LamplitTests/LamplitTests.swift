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
