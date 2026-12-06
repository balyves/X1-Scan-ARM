# Open an image

File › Open… (⌘O) shows an image saved earlier, without the scanner: the X1 can stay off.

## What can be opened {#types}

- A master DNG written by X1 Scan. Its recipe (orientation, angle, crop), saved next to it, is taken up. Without a recipe, the image opens as scanned. If the recipe cannot be read (written by a newer version, or damaged), the status bar says so and the image opens as scanned.
- An old FlexColor 3F file (.fff, .3f): its pixels and its settings. FlexColor stores a 3F’s pixels with a gamma (usually 2); X1 Scan undoes it when opening the file, so that the conversion works on linear values, as on a master. Without that setting, the file is taken as it is (linear). The gamma undone is shown in Information › [Scan exposure](information.md#exposure) and goes into the export’s recipe. FlexColor’s settings (film type, crop, levels…) can be taken: see [Re-opening a FlexColor archive](flexcolor.md).
- The Open panel offers .dng, .fff and .3f files only. A DNG X1 Scan does not read (from a camera, for example) or a compressed 3F is refused with a message.

## Read only {#read-only}

- The file opened is never written, nor the recipe next to it. Turns, angle and crop made on it are kept in the recipe of the export only.
- While a large 3F is read, a reduced copy is shown first, with a progress indicator in the status bar.
- The status bar shows the file’s name, followed by “read only”.
- Export writes a new file in the export folder, named by the name template, never next to the file opened. {holder} stays empty, and {ppi} too when the file states no resolution.
- The export of an opened master keeps what the master says about its scan: holder (Lens field) and owner; make X1 Scan, model Flextight X1. The export of a 3F names what is known: make X1 Scan, model Flextight X1, without holder or owner; a DNG made from a 3F also carries X1 Scan’s provisional colour matrix.
- Export as DNG works for both: a positive when the conversion is active, unless Output › Content is “As scanned” ([Develop](develop.md#export)).
- A preview or a scan replaces the file shown. The preview’s turns, angle and frame come back as they were before the file was opened.
