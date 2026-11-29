import UIKit

// The bookcase's rules, as the desktop's bookcase has them (packages/core/src/bookcase/case.ts): every book
// spine-out, newest first under a label on the shelf's edge where each month begins, spines as thick as the books
// are long, titles fitted and never cut.
// Sizes are in points at k = 1, the desktop's size; k scales them for each screen.

/// A shelf's height, from the board to the shelf above.
public let shelfHeight: CGFloat = 190

/// A book on a shelf, where the layout puts it: its spine laid out, its cloth, and its place.
public struct ShelfItem: Identifiable {
    public let book: ShelfBook
    public let spine: SpineLayout
    /// The label on the shelf's edge under it, where a month (or the last two weeks) begins.
    public let label: String?
    public var cloth: Cloth
    public var x: CGFloat = 0
    /// Leaning on the book before it, at the end of a shelf with room to spare.
    public var lean = false
    /// A face-out book's cover, which the app fetched for it (`layoutCase(covers:)`).
    public var cover: CGImage?
    public var id: String { book.id }
    /// How much of the shelf it takes: its spine's width, or face-out, its cover's.
    public var w: CGFloat { book.faceOut ? coverWidth(book, height: spine.height) : spine.width }
    public var h: CGFloat { spine.height }
}

/// How wide a cover is, for a height: a tape's box (`TapeModel.depthRatio`), a book's two thirds.
public func coverWidth(_ b: ShelfBook, height h: CGFloat) -> CGFloat {
    if case .tape(let clamshell) = b.form { return (h * TapeModel.depthRatio(clamshell: clamshell)).rounded() }
    return (h * 0.68).rounded()
}

/// The order books stand in.
public enum ShelfArrangement: Sendable {
    /// Newest first, under a label where each month begins: the bookcase's own order.
    case newestFirst
    /// The app's order, under its sections' names (`ShelfBook.section`), each section starting a shelf.
    case asGiven
}

/// A tape's box as the shops shelved them: every slipcase 188 mm tall and 25 mm thick, a clamshell 205 by 33. Drawn
/// nearly the shelf's height, and a third again as thick as life, as a book's spine is drawn bolder, so a spine can be
/// read from across a room.
func tapeSize(clamshell: Bool, _ k: CGFloat) -> (CGFloat, CGFloat) {
    let h = shelfHeight * k * (clamshell ? 0.9 : 0.84)
    let t = h * (clamshell ? 33.0 / 205 : 25.0 / 188) * LamplitStyle.current.tapeThickness
    return (t.rounded(), h.rounded())
}

/// A book's thickness, made the way a binder makes one, then drawn a little bolder than life. Pages hold 500 words
/// (the owner's choice: a denser page, a slimmer book). A hardback's paper is 0.065 mm a page and its two boards
/// 2.75 mm each; a paperback's paper is thinner, 0.055 mm, under a card cover. A shelf is a 234 mm hardback's height,
/// nine tenths full. Drawn true to life a novel's spine looks impossibly thin on a screen, so hardbacks are drawn
/// 2.4 times as thick and paperbacks 1.8, and hardbacks read as solid objects, with paperbacks standing apart.
public func thickness(_ b: ShelfBook, _ k: CGFloat) -> CGFloat {
    let pages = b.words / 500
    let mm = b.paperback ? pages * 0.055 + 0.6 : pages * 0.065 + 5.5
    let pointsPerMm = shelfHeight * 0.88 / 234
    return min(84, max(16, CGFloat(mm) * pointsPerMm * (b.paperback ? 1.8 : 2.4))) * k
}

/// A spine's starting width and its height: books stand between three quarters of the shelf's height and nearly all of it.
public func spineSize(_ b: ShelfBook, _ k: CGFloat) -> (CGFloat, CGFloat) {
    if case .tape(let clamshell) = b.form { return tapeSize(clamshell: clamshell, k) }
    let height = 0.76 + CGFloat(stableHash(b.id + "h") % 22) / 100
    return (thickness(b, k).rounded(), (shelfHeight * k * height).rounded())
}

/// Newest first; books that came together by their authors' surnames. Each book's day and surname found once.
public func shelfOrder(_ books: [ShelfBook]) -> [ShelfBook] {
    books.map { (book: $0, days: $0.days, surname: surnameOf($0.author)) }
        .sorted { a, b in a.days != b.days ? a.days < b.days : a.surname < b.surname }
        .map(\.book)
}

private let month: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_GB")
    f.dateFormat = "MMM yyyy"
    return f
}()

/// The label on the shelf's edge for when a book came: the last two weeks, then its month.
private func shelfLabel(_ b: ShelfBook) -> String? {
    guard let added = b.added else { return nil }
    return b.days < 14 ? "Last two weeks" : month.string(from: added)
}

/// Every book spine-out, in the shelf's order, packed into shelves of a width. Made on any thread; in a task that's been
/// cancelled, for a size the page has left, it stops early, as what it has will be thrown away.
public func layoutCase(
    _ books: [ShelfBook], width caseWidth: CGFloat, k: CGFloat, cloths: [String: Cloth],
    arrangement: ShelfArrangement = .newestFirst, covers: [String: CGImage] = [:]
) -> [[ShelfItem]] {
    let gap = max(1, (1.5 * k).rounded()), side = (12 * k).rounded(), room = caseWidth - 2 * side
    // Covers stand a hand's width apart, as they're set out to be seen.
    let faceGap = (14 * k).rounded()
    let ordered = arrangement == .newestFirst ? shelfOrder(books) : books
    let labelOf = { (b: ShelfBook) in arrangement == .newestFirst ? shelfLabel(b) : b.section }
    var shelves: [[ShelfItem]] = [[]]
    var x: CGFloat = 0
    // A section's covers are set out on its first shelf only; those that don't fit there stand spine-out after them.
    var sectionShelf = 0
    for (i, given) in ordered.enumerated() {
        if Task.isCancelled { break }
        let label = labelOf(given)
        let begins = i == 0 || label != labelOf(ordered[i - 1])
        if begins { sectionShelf = shelves[shelves.count - 1].isEmpty ? shelves.count - 1 : shelves.count }
        let b = given.faceOut && shelves.count - 1 > sectionShelf ? given.spineOut : given
        var item = ShelfItem(book: b, spine: SpineLayout(b, k: k), label: begins ? label : nil,
                             cloth: (b.coverHash.flatMap { cloths[$0] }) ?? Cloth.forBook(b.id))
        if b.faceOut { item.cover = b.coverHash.flatMap { covers[$0] } }
        let newSection = arrangement == .asGiven && begins && i > 0
        if (x + item.w > room || newSection), !shelves[shelves.count - 1].isEmpty { shelves.append([]); x = 0 }
        if b.faceOut, shelves.count - 1 > sectionShelf {
            // The first shelf is full of covers: this one stands spine-out, at the start of the next.
            item = ShelfItem(book: b.spineOut, spine: SpineLayout(b.spineOut, k: k), label: item.label, cloth: item.cloth)
        }
        item.x = side + x + (item.book.faceOut && x == 0 ? faceGap : 0)
        shelves[shelves.count - 1].append(item)
        x = item.x - side + item.w + (item.book.faceOut ? faceGap : gap)
    }
    // A shelf with room at its end lets its last book lean on the one before. A cover set out face-out stands up.
    for i in shelves.indices {
        guard var last = shelves[i].last, shelves[i].count > 1, !last.book.faceOut else { continue }
        if side + room - (last.x + last.w) > last.h * 0.16 + 4 {
            last.lean = true
            last.x += (last.h * 0.139).rounded()
            shelves[i][shelves[i].count - 1] = last
        }
    }
    spreadCloths(&shelves)
    return shelves
}

/// The phone's bookcase: every book on one long shelf, and how long the shelf is from the case's left side to its right.
public func layoutLine(_ books: [ShelfBook], k: CGFloat, cloths: [String: Cloth]) -> (items: [ShelfItem], width: CGFloat) {
    let line = layoutCase(books, width: .greatestFiniteMagnitude, k: k, cloths: cloths).first ?? []
    return (line, (line.last.map { $0.x + $0.w } ?? 0) + (12 * k).rounded())
}

/// Books of one series often have covers in one colour, and side by side their spines would run together:
/// a spine never wears the same cloth as either of the two before it, but its next-nearest instead.
private func spreadCloths(_ shelves: inout [[ShelfItem]]) {
    var recent: [RGB] = []
    for s in shelves.indices {
        for i in shelves[s].indices {
            let nearest = shelves[s][i].cloth
            let cloth = ([nearest] + nearest.alternatives).first { !recent.contains($0.ground) } ?? nearest
            shelves[s][i].cloth = cloth
            recent = Array((recent + [cloth.ground]).suffix(2))
        }
    }
}

/// The book the remote's left or right leads to from the end of a shelf, where the shelf itself has no more books that
/// way: right from a shelf's last book is the first book of the shelf below, and left from its first is the last book of
/// the shelf above, as reading a page goes. Nil anywhere else, and at the case's two ends. The desktop's arrow keys step
/// the same way (packages/core/src/bookcase/case.ts, `stepOnCase`).
public func acrossShelves(_ shelves: [[ShelfItem]], from id: String, right: Bool) -> ShelfItem? {
    guard let row = shelves.firstIndex(where: { $0.contains { $0.id == id } }) else { return nil }
    if right { return shelves[row].last?.id == id && row + 1 < shelves.count ? shelves[row + 1].first : nil }
    return shelves[row].first?.id == id && row > 0 ? shelves[row - 1].last : nil
}
