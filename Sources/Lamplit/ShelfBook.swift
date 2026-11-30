import Foundation

/// What stands on the shelf.
public enum ShelfForm: Hashable, Sendable {
    /// A book: a hardback, or for about a third of them a paperback (`ShelfBook.paperback`).
    case book
    /// A video cassette in its box: a printed cardboard slipcase, or a fatter plastic clamshell.
    case tape(clamshell: Bool)
}

/// What a second-hand tape still carries from the shop it came from: the collections in every basement were half
/// ex-rental, bought out of the bin when the store cleared its shelves.
public enum TapeSticker: Hashable, Sendable {
    /// The store's white label on the spine, its barcode and stock number; face-out, a round "Be kind, rewind" sticker.
    case exRental(number: String)
    /// Fluorescent, across the spine: it came in the last few weeks.
    case newRelease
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
    /// Standing cover-forward, as the ones in rotation stand on top of the TV, rather than spine-out.
    public let faceOut: Bool
    /// The section it's shelved under, when the app keeps its own order (`ShelfArrangement.asGiven`): its name goes on the
    /// shelf's edge, and each section starts a shelf of its own.
    public let section: String?
    /// A tape's sticker, if it has one.
    public let sticker: TapeSticker?
    /// How handled a tape is, from 0, crisp as it came out of its wrap, to 1, watched until it's soft: its edges rubbed
    /// through to the card, its corners rounded, scuffs across its face and a crease where it's been pulled from the shelf.
    public let wear: Double
    /// Still in the shop's plastic wrap: new, and not yet played.
    public let wrapped: Bool
    /// Drawn on by a child in school markers: hearts and bows across its spine and cover.
    public let drawnOn: Bool

    public init(
        id: String, title: String, author: String, words: Double, coverHash: String?, added: Date?,
        fraction: Double, finished: Bool, source: AnyHashable, form: ShelfForm = .book,
        faceOut: Bool = false, section: String? = nil, sticker: TapeSticker? = nil,
        wear: Double = 0.5, wrapped: Bool = false, drawnOn: Bool = false
    ) {
        self.id = id; self.title = title; self.author = author; self.words = words; self.coverHash = coverHash
        self.added = added; self.fraction = fraction; self.finished = finished; self.source = source; self.form = form
        self.faceOut = faceOut; self.section = section; self.sticker = sticker
        self.wear = min(max(wear, 0), 1); self.wrapped = wrapped; self.drawnOn = drawnOn
    }

    public var isTape: Bool { if case .tape = form { return true } else { return false } }

    /// The same book, spine-out.
    var spineOut: ShelfBook {
        ShelfBook(id: id, title: title, author: author, words: words, coverHash: coverHash, added: added, fraction: fraction,
                  finished: finished, source: source, form: form, faceOut: false, section: section, sticker: sticker,
                  wear: wear, wrapped: wrapped, drawnOn: drawnOn)
    }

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
