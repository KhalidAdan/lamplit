# Lamplit

A collection standing spine-out on shelves, in 3D, under lamplight: for apps on the Apple TV, the iPad, the iPhone and
the Mac (through Mac Catalyst). Made for [Ribbon](https://github.com/KhalidAdan/ribbon)'s bookcase, and shared with
the apps that want the same room.

It draws, and nothing else: an app hands it books, and keeps for itself where they came from and what choosing one
does.

## What's in it

| | |
| --- | --- |
| `ShelfBook` | A book as the shelves know it: title, author, length, cover hash, when it came, how far you are. The app's own record rides along as `source`. Its `form` is a book, or a tape. |
| `ShelfLayout.swift` | The rules: every book spine-out, newest first, a label on the shelf's edge where each month begins, spines as thick as the books are long. `layoutCase` fills a case; `layoutLine` makes one long shelf. |
| `ShelfRow` | One shelf as its own SceneKit scene, for the TV and the iPad. It draws only when something on it moves; a shelf not in use shows a still picture of itself. |
| `LongShelf` | The phone's: every book on one long shelf, seen by one camera that walks along it. |
| `BookInHand` | The book you're on, off the shelf: it turns from its spine to its front, and its cover is the one picture the shelves ever fetch. |
| `TurnedOver` | A tape taken down and turned over in your hands to read the back of its box: brought up close, past its spine, from where it stood in front of the shelf, and given back to the shelf after. |
| `BookModel`, `Spine.swift`, `Cloth` | A hardback as a binder makes one, its spine's lettering, and a cloth matched to its cover. |
| `TapeModel` | A video cassette's box: a printed cardboard slipcase, or a fatter plastic clamshell. Its spine is printed, not stamped; `Cloth.printed` is its exact colour. |
| `Lamplight` | The light: overhead lamps at 3000 K, little fill, after Néstor Almendros. |
| `SpineSheets`, `GraphicsCard` | Where the memory goes: spines packed onto shared textures, pictures kept on the graphics card alone. |
| `LamplitStyle` | What the shelves borrow from the app: the colour behind the scene, the colour of your place, the two typefaces, and the case: its colours, and wood grain or paint. |
| `Measuring` | Where the shelves report their speed, for an app that measures it. |

## Using it

```swift
// Package.swift
.package(url: "https://github.com/KhalidAdan/lamplit", from: "0.1.0")
```

Set the style once, at launch, before any shelf is drawn:

```swift
LamplitStyle.current = LamplitStyle(
    canvas: .black,
    place: .systemOrange,
    text: { size, weight in myTitleFont(size, weight) },
    ui: { size, weight in myLabelFont(size, weight) }
)
```

Then lay books out and put a shelf on screen:

```swift
let books = myBooks.map { ShelfBook(id: $0.id, title: $0.title, author: $0.author, words: $0.words,
                                   coverHash: $0.coverHash, added: $0.added, fraction: 0, finished: false, source: $0) }
let shelves = layoutCase(books, width: 1180, k: 1, cloths: [:])
let row = ShelfRow(id: 0, items: shelves[0], width: 1180, k: 1, scale: 2)
```

A tape stands the same way, with `form: .tape(clamshell:)`; its `author` is what its spine's foot says, printed as given:

```swift
ShelfBook(id: film.id, title: film.title, author: "1986 · PG", words: 0, coverHash: film.posterKey, added: film.added,
          fraction: 0, finished: false, source: film, form: .tape(clamshell: false))
```

Give each a `Cloth.printed(colour)` under its cover hash in `cloths`, and paint the case if you like:

```swift
LamplitStyle(canvas: .black, place: .orange, text: serif, ui: sans,
             caseBack: RGB(0xe2d9c9), caseBoard: RGB(0xeee7da), grain: false, labelInk: UIColor(white: 0.12, alpha: 0.6))
```

A shelf of your own order and sections, covers set out face-out on the top shelf, and the stickers of a second-hand
collection:

```swift
ShelfBook(..., form: .tape(clamshell: false), faceOut: true, section: "Keep watching", sticker: .exRental(number: "0427"))
let shelves = layoutCase(books, width: 1180, k: 1, cloths: cloths, arrangement: .asGiven, covers: fetchedCovers)
```

Each section starts a shelf under its name. Its face-out covers fill its first shelf; any that don't fit stand
spine-out after them. `.newRelease` puts the shop's fluorescent sticker across a spine.

Spines vary as a real shelf's do. Give `tapeFaces` the typefaces the studios used and each tape takes one, the same on
every device; about half are printed black with the title in the film's colour, most of the rest in it, and the
family films' clamshells white (`TapeScheme`).

`LamplitStyle.mood` chooses how the shelves are lit and the picture developed. `.study` is Ribbon's. `.archive` is a
collection at night shot like a film: soft lamps aimed at the spines with the case's back left in shadow, a warm fill,
deep contact shadows, satin wood, and a picture with a glow on its highlights, fine grain and a vignette. Tapes are
semi-gloss card or glossy clamshells, their edges worn to the card.

Set `LamplitStyle.bulb` and one bare bulb lights the whole case instead of a lamp under each shelf: hung in front of
it and above, warm and small, so its shadows are hard and the lower shelves, further from it, a little darker. Each
`ShelfRow` places it by its own row number. The tape in your hand takes the same bulb's catch light, as if tipped out
of the shelf's shadow, in place of the archive's glow; a TV's faint blue (`Bulb.tvGlow`) comes from in front.

With `filmGrade` the picture is developed as a print (`FilmGrade`): a white point above the brightest the scene throws,
so whites roll off and keep the bulb's warmth rather than clipping, and the white balance leaned warm. 

`LamplitStyle.tilt` is how far each shelf's camera looks down on it: Ribbon's 6 degrees shows the books' tops; 0
looks square at each shelf, so a stack of shelves doesn't show the top of every board, as no one pair of eyes could.
`lampTemperature` sets the lamps' colour, `roomLight` how much the room gives back, `catchLight` has the tape in your
hand tip into a light of its own instead of glowing, and `filmGrade` develops the picture as a print.

With `focusInHand`, a tape taken down (`present`) is what the lens finds: focus pulled to it over a moment, the shelf
it came from softening behind it at `handAperture`, then sharp again when it's put back. The blur is drawn only while
the tape is in hand, and only as the view redraws.

A tape carries its history, each mark with a cause the app gives it on `ShelfBook`: `wear` (0 to 1) rubs its edges
through to the card, whitest where a finger hooks it off the shelf, and well-worn adds scuffs, a crease and rounder
corners; `wrapped` keeps it in the shop's plastic, a milky sheen with creases and a glossy skin; `drawnOn` leaves a
child's marker hearts and bows on its spine and cover. A tape has no ribbon and no tick: what's been watched shows in
its wear.

In `.archive` the tape in hand glows amber at its edges. `ShelfRow.present(id, cover:)` takes it off the shelf where it
stands, turned to show its front (the cover you pass), a little larger and over its neighbours; a face-out tape, already
facing you, only comes forward. `present(nil, cover: nil)` puts it back. `setAway(id, true)` takes a tape out of its place
altogether (into a VCR, say), leaving its gap, until `setAway(id, false)` brings it back.

`TurnedOver` holds a tape up to be read. Give it a clear `SceneHost` over the whole screen; `ready(it, cover:, back:, to:,
k:, scale:)` builds the tape away from the main thread while it's in hand, and `turnOver(it, from: row, ...)` takes it
from the shelf's picture where it stands (`ShelfRow.coverInHand`) and turns it until its back, the picture you pass,
drawn as wide as the box is deep, fills `to`. It's worn as the front is. `turnBack()` gives it back to the shelf,
`lower()` takes it away (to the VCR, say), and `drop()` lets it go at once. `TapeModel.backBoard` names the box's back.

`tapeThickness` draws spines a third again thicker than life by default, to read across a room; 1 stands
them as they really are.

The faces are called from the threads that make shelves: in Swift 6, make them `nonisolated` functions, not closures written
inside a main-actor method.

Ribbon's `packages/apple/Ribbon/Bookcase/` is the whole of an app built on it.

## Checks

```bash
xcodebuild test -scheme Lamplit -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation) (at 1080p)'
```

## Licence

MIT. The textures in `Sources/Lamplit/Textures` are not ours and are CC0: the cloth is ambientCG's Fabric082A and the
light Poly Haven's Studio Small 09.
