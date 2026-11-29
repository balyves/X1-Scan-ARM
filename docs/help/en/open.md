# Open an image

File › Open… (⌘O) shows an image saved earlier, without the scanner: the X1 can stay off.

## What can be opened {#types}

- A master DNG written by X1 Scan. Its recipe (orientation, angle, crop), saved next to it, is taken up. Without a recipe, the image opens as scanned. If the recipe cannot be read (written by a newer version, or damaged), the status bar says so and the image opens as scanned.
- An old FlexColor 3F file (.fff, .3f): only its pixels are read. Its FlexColor settings are not read; a later version will read them.
- The Open panel offers .dng, .fff and .3f files only. A DNG X1 Scan does not read (from a camera, for example) or a compressed 3F is refused with a message.

## Read only {#read-only}

- The file opened is never written, nor the recipe next to it. Turns, angle and crop made on it are kept in the recipe of the export only.
- The status bar shows the file’s name, followed by “read only”.
- Export writes a new file. For a master DNG, it writes a version of it next to the master. For a 3F, it writes a file named by the name template, in the export folder; {holder} stays empty, and {ppi} too when the 3F states no resolution.
- The export of an opened file does not carry a holder or an owner: X1 Scan does not read them from the file.
- Export as DNG needs a master: it is not available for a 3F.
- A preview or a scan replaces the file shown. The preview’s turns, angle and frame come back as they were before the file was opened.
