# Output

The Output tab (⌥⌘3) sets the exported file.

## Format {#format}

- RGB 16-bit linear, RGB 8-bit sRGB, Grey 16-bit linear or Grey 8-bit sRGB.
- 8-bit uses a provisional sRGB curve and profile. It has fewer levels than 16-bit linear.

## Compression {#compression}

- None, LZW or ZIP. All of them are lossless.

## File name {#name}

- A name template, with parts such as {roll}, {frame}, the date or a number.
- Other parts: {holder} (the holder’s format), {ppi} (a scan’s resolution) and {batch} (the batch sub-folder’s name).
- An empty part goes away with its separator.
- The number {n} is never used twice in a folder, even after its file was deleted. All templates share it in that folder.
- From does not bring the number below the last one used in that folder.
- The name of the next file is shown below it. Settings › Export also shows the next scan’s.
- The {icon:more} button on the right opens Settings › Export to edit the templates.

## Folder {#folder}

- “Choose…” chooses the folder where Export and the scan save the files.
- Also in File › Choose Export Folder…
- “Show in Finder” shows the last exported file.

## Batch sub-folder {#batch}

- Settings › Export › “One sub-folder per batch” puts the files in a sub-folder of the export folder.
- Its name is a free name, or the day’s date. An empty free name takes the date.
- It is created with the first file. The export folder itself is never recreated.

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
