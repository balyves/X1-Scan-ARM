# Develop: Colour

The Colour section of the Develop tab (⌥⌘2) sets the colour balance and the saturation of the converted image, after the [tones](tones.md). Nothing is sent to the scanner and the master is never changed: the settings go into the recipe, then into an export. A converted image is needed: first choose a film in [Conversion](develop.md#conversion).

## C/M/Y balance {#balance}

- Cyan, Magenta, Yellow: printer points, from −20 to +20. One point is 0.025 D (about 1/12 of a stop). More cyan takes red away, more magenta takes green away, more yellow takes blue away; a negative value does the opposite.
- The Balance menu chooses the tones the three sliders act on: Global (every tone), Highlights, Midtones or Shadows. Each range keeps its own points; they add to Global's.
- The three ranges overlap smoothly: their weight follows the pixel's luminance, and they always add up to 1 (no step between two ranges).
- The sliders go by whole points; the [grey pipette](tool-grey-pipette.md) (key N) sets the Global points to the tenth, which the field shows.

## Saturation {#saturation}

- From −100 to +100: stronger or weaker colours around the grey of the same luminance. At −100 the image is black and white. Greys never move.

## Undo and reset {#undo}

- A double-click on a slider's name puts it back to 0.
- The Reset button, in the section's title row, puts all the colour back to neutral, in every range.
- Edit › Undo (⌘Z) undoes each setting, a slider drag in one step; ⇧⌘Z redoes it. A change of framing, film or image empties the history.
- Folded, the section shows Global's points, “ranges” when a range has points of its own, and the saturation; or “Neutral”.

## Order and file {#export}

- The colour applies after the tones, on light, then the saturation: see the [order of operations](tones.md#order).
- The TIFF and the positive DNG hold the same values as the screen.
