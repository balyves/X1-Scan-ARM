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

## Film presets {#presets}

- File › Import FlexColor Presets… copies FlexColor’s film presets (.xml files, or whole folders) into X1 Scan (in your Library, Application Support › X1 Scan › Presets). The files chosen are not changed. Presets of a single tool (sharpness, curves…) are left out; the report says how many were copied.
- Develop › Conversion › Preset: a menu by brand (the folder the presets came from), then film. Choosing one sets the film type, the [FlexColor levels](#levels), Midtones and Saturation from it; its crop and rotation are ignored. Edit › Undo (⌘Z) takes it back.
- None gives back the settings from before the first preset; changes made since to other settings stay.
- A film with several presets that differ only by their black and white points (a name ending in “06-231”, the black then the white point): the Points row (black, then white) offers the pairs imported, and ‹ › go through them in order.
- The film’s name is written in the exported files’ XMP, in X1 Scan’s own field (x1scan:FilmStock), waiting for complete film fields. Lightroom does not show this field; ExifTool does.
- What a preset holds and X1 Scan does not reproduce (a CC correction, a curve) is listed under the levels, as for a 3F.

## Differences with FlexColor {#differences}

- FlexColor also applied an input profile and, for colour negatives, a film curve. X1 Scan does not reproduce them: a colour negative may differ more than a positive or a black and white one.
- See [Troubleshooting](troubleshooting.md#flexcolor).
