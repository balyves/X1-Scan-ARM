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

- File › Import FlexColor Presets… copies FlexColor’s film presets (.xml files, or whole folders) into X1 Scan (in your Library, Application Support › X1 Scan › Presets). The files chosen are not changed. Presets of a single tool (sharpness, curves…) are left out, and so are FlexColor’s FlexFrame presets (made for the FlexFrame camera back); a FlexFrame copy left by an earlier import is removed from X1 Scan’s presets. No preset comes with X1 Scan; Help › Check Installation… also offers this import, as an optional step (Import from FlexColor when its folder is found on this Mac, or Choose Presets…). At the very first launch, while no preset is imported, that window opens once by itself, with Later.
- Each preset is sorted by the film type it sets: Positive, Colour negative, B&W negative. Two kinds are set aside and not copied: a copy of a preset already there (the same name and the same content, from another folder), and the CMYK version of an RGB preset with the same tones (X1 Scan writes RGB). The report gives the presets copied by film type, and those set aside and why.
- Presets imported before are sorted again at every launch; their repeats and CMYK versions no longer show (their files stay where they are).
- Develop › Conversion › Preset offers the presets of the image’s film type (Develop › Conversion › Film): first FlexColor’s standard settings of that type (the presets of a “Standard…” folder), then a menu by brand, then film. The brand comes from the film’s name when X1 Scan knows it (Portra, Ektar, Gold, HP5, Delta, Tri-X…: a collection of Ektar presets goes under KODAK), otherwise from the folder the presets came from. Show All Film Types, at the end of the menu, offers every type, each in its own submenu (Other Type: presets whose film type is unknown); the option is remembered. The [favourites](#library) of the image’s type (of every type with Show All Film Types) come first in the menu, before the standard settings; a favourite is also under its brand; hidden films and brands no longer show in it. Manage Presets…, at the end of the menu, opens Settings › Presets.
- Choosing a preset sets the film type, the [FlexColor levels](#levels), Midtones and Saturation from it; its crop and rotation are ignored. Edit › Undo (⌘Z) takes it back.
- None gives back the settings from before the first preset; changes made since to other settings stay.
- A film with several presets that differ only by their black and white points (a name ending in “06-231”, the black then the white point): the Points row (black, then white) offers the pairs imported, and ‹ › go through them in order.
- The film’s name is written in the exported files’ XMP, in X1 Scan’s own field (x1scan:FilmStock), waiting for complete film fields. Lightroom does not show this field; ExifTool does.
- What a preset holds and X1 Scan does not reproduce (a CC correction, a curve) is listed under the levels, as for a 3F.

## Preset library {#library}

Settings › Presets shows every preset imported, to keep Develop’s Preset menu short.

- At the top, the film type: Colour negative, B&W negative, Positive (and Other Type when some presets have an unknown type). The type of the image shown is chosen when the pane opens, if it has films.
- A type’s films: first its standard settings (Standard), then one section per brand, with its number of films.
- For each film: its name; for a film in a grid of black and white points, the number of variants and the grid of black points × white points (“9 variants (3 × 3)”); on the right, the folder it was imported from when it is not its brand’s (a collection). The tooltip of its name always gives that folder.
- The star makes the film a favourite: it comes first in Develop › Conversion › Preset, with a star before its name.
- A film’s eye hides it: it stays in the library but leaves the menu. A brand’s eye hides the whole brand; its favourite films stay at the top of the menu. Hiding a favourite takes its star away; starring a hidden film shows it again.
- Show Hidden also lists the hidden films and brands (marked “Not in the menu”): their eye puts them back in the menu.
- Search by name finds a film by its name or brand, in every film type at once; each film’s type is then shown and the type chosen is set aside.
- Import… does the same import as File › Import FlexColor Presets….
- Show in Finder shows the files of the film selected (or the presets folder when no film is selected).
- Delete… moves every file of the film selected (all its variants, and its repeats or CMYK versions set aside) to the Trash, after a confirmation: nothing is erased for good. An image developed with that preset keeps its settings; its menu says “(not imported)”. Right-click a film: Show in Finder, Delete….
- Favourites and hidden films are kept in X1 Scan’s preferences, never in the imported files: a film imported again keeps its star.

## Exporting a whole archive {#batch}

- File › Export FlexColor Files…: choose 3F files, or folders (searched with their subfolders). Each file is read, given its FlexColor settings, and exported as [Output](output.md) says (TIFF or DNG, folder), without being shown. The image on screen does not change.
- Each export is named after its 3F (“old 001.tif”); a name already taken gets “-2”.
- A 3F with an X1 Scan recipe next to it is exported with that recipe; Settings › Develop › FlexColor Files does not apply here: the settings are always taken.
- The status bar shows the file being written and where the batch is (“2/12”). The same menu item becomes Stop Exporting FlexColor Files: the file being written ends, the others are left. Quitting X1 Scan also waits for the file being written.
- Output’s settings are those of the start: changing them during the batch is for later exports.
- At the end, a report: how many were exported, the files that could not be read or written, and for each file the settings not applied. A long batch also ends with a notification.

## Differences with FlexColor {#differences}

- FlexColor also applied an input profile and, for colour negatives, a film curve. X1 Scan does not reproduce them: a colour negative may differ more than a positive or a black and white one.
- See [Troubleshooting](troubleshooting.md#flexcolor).
