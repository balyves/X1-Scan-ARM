# Output

The Output tab (⌥⌘3) sets the exported file.

## Type {#type}

- TIFF: the image shown, turned, straightened and cropped.
- DNG: the master’s pixels, not turned, with its metadata. The orientation, angle and crop are written as instructions for Lightroom and Camera Raw, which keep them editable.
- DNG is exported from a saved scan only. On a preview, Export is disabled.
- Format and Compression concern TIFF only: with DNG, these rows go away.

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
- The master’s Lens field holds the holder, in English, e.g. “Film holder 6×7 (50200401)” (“6x7” in EXIF).
- Settings › Export › “Scanner owner”: written in each master (Owner field in Lightroom). Empty by default: nothing is written.
- It is never written again. Its recipe notes its SHA-256 fingerprint.
- It is locked in the Finder if the disk allows it. Otherwise the status bar says “not locked”.
- Its colours are provisional, until a profile of the X1 exists: a colour negative should keep its orange mask.
- Settings › Export › “Also save a raw TIFF” adds a 16-bit TIFF of the same pixels, next to the master. If it cannot be written, the status bar says so.

## Scan journal {#journal}

- Each folder where X1 Scan writes holds a file X1Scan-journal.csv. It opens in Numbers or Excel.
- One line per scan or export: date, files, holder, resolution, duration and result.
- The result is “completed”, “stopped” or “error”. The Message column then gives the message’s identifier, e.g. disk-full or stopped-by-user (see [Troubleshooting](troubleshooting.md)).
- “error” with a master: the master is written, but not the raw TIFF asked for.
- If Excel puts everything in one column: Data › Text to Columns, semicolon separator.
- A scan that stopped or failed has its line too.
- The journal is never rewritten: lines are added at the end.
- If it could not be written, the status bar shows “Journal not written”. Its tooltip gives the reason. The warning stays until the next line written or the next scan.

## Before a scan {#before-scan}

- X1 Scan checks that the export folder exists and can be written to.
- Otherwise the scan does not start and a message says why.
- If the master cannot be written after the scan, “Choose Another Folder…” saves it in the folder you choose, without scanning again. That folder becomes the export folder.

## Export {#export}

- File › Export… (⇧⌘E) writes the image shown, turned, straightened and cropped.
- The file has square pixels.
- A preview’s pixels are taller than wide: they are resampled.
- The frame keeps its proportions: a 6×6 frame gives a square file.
- On a scan, the frame is not applied for now: Export turns and straightens the whole scan. See [Framing](prepare.md#framing).
- Export is disabled after a preview that was stopped or failed, even if all its rows had arrived. Make a new preview.
- A recipe (`.x1recipe.json`) is written next to it.
- A saved scan is never replaced: its versions are named _v1, _v2…, as TIFF or DNG, never sharing a number.
- Settings › Export › “Open with”: no application, Photoshop, Lightroom or another application chosen. The choice is remembered.
- Settings › Export › “Also export after each scan”: after the master, writes the export as File › Export… would. Off by default.
- An existing file is never overwritten.
