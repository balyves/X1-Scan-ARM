# Output

The Output tab (⌥⌘3) sets the exported file.

## Format {#format}

- RGB 16-bit linear, RGB 8-bit sRGB, Grey 16-bit linear or Grey 8-bit sRGB.
- 8-bit uses a provisional sRGB curve and profile. It has fewer levels than 16-bit linear.

## Compression {#compression}

- None, LZW or ZIP. All of them are lossless.

## File name {#name}

- A name template, with parts such as {roll}, {frame}, the date or a number.
- The name of the next file is shown below it.
- The {icon:more} button on the right opens Settings › Export to edit the templates.

## Folder {#folder}

- “Choose…” chooses the folder where Export and the scan save the files.
- Also in File › Choose Export Folder…
- “Show in Finder” shows the last exported file.

## Master DNG {#master}

- Each scan is saved once as a master: a linear DNG, still a negative, neither turned nor cropped.
- It is compressed losslessly and holds the scan’s details: holder, resolution, frame sent, date, app version.
- The master’s Lens field holds the holder, e.g. “Holder 6×7 (50200401)”.
- It is never written again. Its recipe notes its SHA-256 fingerprint.
- It is locked in the Finder if the disk allows it. Otherwise the status bar says “not locked”.
- Its colours are provisional, until a profile of the X1 exists: a colour negative should keep its orange mask.
- Settings › Export › “Also save a raw TIFF” adds a 16-bit TIFF of the same pixels, next to the master. If it cannot be written, the status bar says so.

## Export {#export}

- File › Export… (⇧⌘E) writes the image shown, turned, straightened and cropped.
- The file has square pixels.
- A preview’s pixels are taller than wide: they are resampled.
- The frame keeps its proportions: a 6×6 frame gives a square file.
- On a scan, the frame is not applied for now: Export turns and straightens the whole scan. See [Framing](prepare.md#framing).
- Export is disabled after a preview that was stopped or failed, even if all its rows had arrived. Make a new preview.
- A recipe (`.x1recipe.json`) is written next to it.
- A saved scan is never replaced: its versions are named _v1, _v2…
- An existing file is never overwritten.
