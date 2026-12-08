# Painted skins as data: format 1

The file an app writes from its own `SkinCatalog` (`SkinCatalog.encodedData()`, R5a.25), for a platform that can't read the Swift tables: Field Guide for Android (tabletop-kit#163). It holds what the app draws: the kit's tables, the groups the app asked for, and its own slots and faces.

## Rules

- **Format 1.** The number goes up when a reader of the old format would draw something wrong with the new file: a field whose meaning changes, a default that moves into a reader's hands. An addition alone (a field, a `kind`, a slot) doesn't raise it.
- **Strict.** A reader fails on a format it doesn't know, on a key it doesn't know and on a `kind` it doesn't know. The kit's own decoder does. A new field or kind is therefore a change every reader ports before it takes a file that has it.
- **Every field is written**, defaults included, so a reader knows nothing of Swift's defaults and a changed default shows in the file. "None" is `null` where the field is optional (`frame`, `wordsArea`) or unlimited (`tallest`).
- **Stable bytes.** Keys are sorted, two-space pretty-printed, slashes unescaped. The same catalog gives the same file.
- Colors are strings `"#RRGGBB"`, upper case. Lengths are points, fractions are of a piece's short side, as in Swift.

## Shape

```json
{
  "extraPieces" : ["outcome-success"],
  "extraPiecesBySkin" : { "starship" : ["starship-icon"] },
  "format" : 1,
  "skins" : {
    "parchment" : { "faces" : { "<slot raw value>" : FACE } }
  }
}
```

- `skins` is keyed by `SkinID` (`parchment`, `starship`; never `flat`). `extraPieces` and each list in `extraPiecesBySkin` are sorted. A skin is whole only when every piece its faces and the extras name is in the art (R5a.4).

FACE: `contentOffset` (number), `frame` (FRAME or null), `front` ([LAYER], drawn over the content), `ground` (color), `ink` (INK), `isTextShadowed` (bool), `layers` ([LAYER], first at the back), `otherInks` ([INK]), `runsUnderSafeArea` (bool), `shape` (SHAPE), `wordsArea` ({`height`, `width`, `x`, `y`} or null).

INK: `accent`, `primary`, `secondary` (colors).

LAYER: `caps` ({`horizontal`, `vertical`}), `cut` (SHAPE), `middle` (`stretched`, `tiled` or `covering`), `paint` (PAINT), `reach` ({`bottom`, `sides`, `top`}), `shade` (number), `tallest` (number, or null for no limit).

PAINT, by `kind`:

| kind | other keys |
|---|---|
| `piece` | `piece` |
| `shaded` | `piece`, `color` |
| `tinted` | `piece`, `standard` |
| `color` | `color`, `opacity` |
| `line` | `color`, `thickness` |
| `tintedOutline` | `standard`, `thickness` |
| `outline` | `color`, `thickness` |

SHAPE: `rectangle`, `circle`, `hexagon`, `plate`, `banner`.

FRAME: `corners` (CORNERS), `cornerSize` ({`height`, `width`}), `edge` (EDGE), `inset`, `narrowEdge` (EDGE), `narrowInset`, `reach` (numbers). A view narrower than **480 points** (`SkinFrame.narrowWidth`) shows the frame as its `narrowEdge` all around, with `narrowInset`, no corners and no reach.

A tint's ink: the first of `ink`, then `otherInks` in order, whose least contrast on the tinted ground reaches **4.5** (`Contrast.readable`); if none does, the one with the most.

EDGE, by `kind`: `none`; `ring` with `layer` (LAYER); `rails` with `piece`, `isUpright`, `thickness`; `outline` with `color`, `thickness`.

CORNERS, by `kind`: `none`; `studs`, `studsInside` and `mirrored` with `piece`; `each` with `pieces` (top left, top right, bottom left, bottom right).

## Fixtures for other readers

In `Tests/PaintedSkinsTests/Fixtures`, written by the kit's tests and compared byte for byte (`UPDATE_SKIN_FIXTURES=1 swift test --filter "SkinData|SkinVector"` rewrites them):

- `skin-format.json`: a test-only catalog that uses every kind, middle and shape with values other than the defaults. A test fails until a new case is in it.
- `skin-vectors.json`: the arithmetic a reader ports by hand, worked by the kit: the two constants above (`constants`), contrast ratios, `HexColor.scaled`, the ink and ground a face gives a tint, and how a piece is sliced to a view. Contrast values are rounded to six decimals, since no math library promises `pow`'s last digit: compare them within 1e-6. The rest is exact.

A reader copies both, with the kit version they came from, and checks every value.
