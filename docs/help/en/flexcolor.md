# Re-opening a FlexColor archive

An old 3F file (.fff, .3f) keeps the settings FlexColor saved in it. X1 Scan can take them when opening the file, to find the image again as it was set in FlexColor. The file is never changed; the X1 can stay off.

## When opening {#ask}

- File › [Open…](open.md) (⌘O) a 3F without an X1 Scan recipe next to it: X1 Scan asks “Take FlexColor’s settings?” and says what will be taken and what will not.
- Take Settings: the settings taken fill the recipe; everything stays editable. Edit › Undo (⌘Z) gives the image without them back.
- Don’t Take: the image opens as scanned, as before.
- Settings › Develop › FlexColor Files decides once and for all: Always, Ask (the default) or Never.
- A 3F sometimes keeps several versions of its settings: X1 Scan takes the one the file marks as current (in practice the last one saved).

## What is taken {#taken}

- Film type: positive, colour negative, black and white negative ([Develop › Conversion](develop.md)).
- The 3F’s rotation and crop ([Prepare › Framing](prepare.md#framing)).
- Levels: black, white and grey of each channel, applied as closely to FlexColor as X1 Scan can (see [FlexColor levels](#levels)).
- Gamma: the part above 2 becomes Midtones ([Tones](tones.md#settings)); for example, a gamma of 2.27 gives Midtones +18.
- Saturation, as it is ([Colour](color.md#saturation)).
- Signature, copyright and caption, written at export (Author, Copyright, Caption), over the default metadata template. A .xmp file of the same name next to the 3F comes first.

## What is not taken {#not-taken}

These settings have no equivalent in X1 Scan. They are listed under the levels, in Develop › Conversion (“Not applied: …”), and kept in the recipe:

- CC correction, curves, sharpening, FlexTouch, colour noise filter, enhanced shadow detail;
- contrast, brightness and lightness: their scale in FlexColor is not measured yet;
- Auto % and neutralisation: the levels taken are already their result;
- film curve, EV, temperature and tint, grey or CMYK output mode;
- the levels when FlexColor’s histogram was off.

## FlexColor levels {#levels}

- In Develop › Conversion: the FlexColor row, with the Levels checkbox, then the Black/White and Grey points of each channel (red·green·blue, on FlexColor’s scale of 0 to 255).
- On, they replace Auto’s black and white points and the [Density range](density-range.md): Tones › Range says “FlexColor levels” and Density and Auto are inactive. The other tones and the colour apply on top.
- Off, Auto comes back; the values stay in the recipe.
- The row’s Reset button removes the levels (⌘Z puts them back).
- To go back to the image without any setting: Reset in Framing, Tones and Colour, and in the FlexColor row; or undo the reprise right after opening.
- The levels cannot be edited one by one yet: an editor will come later.

## Differences with FlexColor {#differences}

- FlexColor also applied an input profile and, for colour negatives, a film curve. X1 Scan does not reproduce them: a colour negative may differ more than a positive or a black and white one.
- See [Troubleshooting](troubleshooting.md#flexcolor).
