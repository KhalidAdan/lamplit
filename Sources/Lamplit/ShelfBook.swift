import Foundation

/// What stands on the shelf.
public enum ShelfForm: Hashable, Sendable {
    /// A book: a hardback, or for about a third of them a paperback (`ShelfBook.paperback`).
    case book
    /// A video cassette in its box: a printed cardboard slipcase, or a fatter plastic clamshell.
    case tape(clamshell: Bool)
}

/// A book as the bookcase knows it: what its spine says, how thick it is, when it came, and how far you are in it.
/// The app makes one from its own record of the book and carries that record along as `source`, for its own pages;
/// the shelves never look inside it.
public struct ShelfBook: Hashable {
    public let id: String
    public let title: String
    public let author: String
    /// How long the book is in words, which is how thick it stands (`thickness`).
    public let words: Double
    /// The cover's hash, as the server lists it: the one picture the bookcase fetches, for the book in your hand.
    public let coverHash: String?
    /// When it came to the library.
    public let added: Date?
    public let fraction: Double
    public let finished: Bool
    /// The app's own record of the book.
    public let source: AnyHashable
    /// A book or a tape. For a tape, `author` is what its spine's foot says (a year, a rating) and is printed as given.
    public let form: ShelfForm

    public init(
        id: String, title: String, author: String, words: Double, coverHash: String?, added: Date?,
        fraction: Double, finished: Bool, source: AnyHashable, form: ShelfForm = .book
    ) {
        self.id = id; self.title = title; self.author = author; self.words = words; self.coverHash = coverHash
        self.added = added; self.fraction = fraction; self.finished = finished; self.source = source; self.form = form
    }

    public var isTape: Bool { if case .tape = form { return true } else { return false } }

    /// Whole days since it came, counted from now.
    public var days: Int { added.map { max(0, Int(Date().timeIntervalSince($0) / 86_400)) } ?? .max }

    /// About a third of the books are paperbacks, the same ones on every device. A tape is neither.
    public var paperback: Bool { !isTape && stableHash(id + "paperback") % 10 < 3 }
}

/// FNV-1a over UTF-16, as the desktop's bookcase hashes (`hashOf` in Ribbon's packages/core/src/bookcase/cloth.ts), so
/// a book's height and binding are the same on every device.
public func stableHash(_ s: String) -> UInt32 {
    var h: UInt32 = 2_166_136_261
    for c in s.utf16 { h = (h ^ UInt32(c)) &* 16_777_619 }
    return h
}
