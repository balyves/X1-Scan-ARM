# Export

File › Export… (⇧⌘E) writes a version of the image shown. The type (TIFF or DNG) is chosen in the [Output](output.md#type) tab.

## Exporting a version {#export}

- Click “Export” at the bottom of the panel, next to “Scan”, or choose File › Export… (⇧⌘E): the image shown is written, turned, straightened and cropped, then converted if Develop › Conversion applies ([Develop](develop.md#export)).
- While the file is written, the status bar shows its name and a progress bar; then “Export done” for a few seconds, with “Show in Finder”, which selects the file in a Finder window.
- An export that lasted more than 5 seconds also ends with a macOS notification (“Export done” and the file’s name); a click on it shows the file in the Finder. macOS asks for permission the first time (System Settings › Notifications).
- “Export” is grey while there is nothing to export: no image, an incomplete preview, no export folder, or DNG chosen on a preview.
- The file has square pixels.
- A preview’s pixels are taller than wide: they are resampled.
- The frame keeps its proportions: a 6×6 frame gives a square file.
- On a scan, the frame is not applied for now: Export turns and straightens the whole scan. See [Framing](prepare.md#framing).
- Export is disabled after a preview that was stopped or failed, even if all its rows had arrived. Make a new preview.
- A recipe (`.x1recipe.json`) is written next to it.
- Every export, TIFF or DNG, carries the scan’s information: make “X1 Scan”, model “Flextight X1”, the holder as the lens and, when it is filled in (Settings › Export), the scanner owner. The fields of the default [metadata template](metadata.md#default) are added. For a preview, the holder and the owner are those set when the preview ended.
- A saved scan is never replaced: its versions are named _v1, _v2…, as TIFF or DNG, never sharing a number.
- Settings › Export › “Open with”: None, Photoshop, Lightroom or Other Application… (then “Choose Application…”). The choice is remembered.
- Settings › Export › “Also export after each scan”: after the master, writes the export as File › Export… would. Off by default.
- An existing file is never overwritten.
