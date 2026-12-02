# Output

The Output tab (⌥⌘3) sets the exported file.

## Type {#type}

- TIFF: the image shown, turned, straightened, cropped and converted.
- DNG: the pixels, not turned, with the metadata. The orientation, angle and crop are written as instructions for Lightroom and Camera Raw, which keep them editable.
- Content (DNG): with the conversion active ([Develop](develop.md)), “Positive (converted)”, by default, or “As scanned”, a negative staying a negative. Without the conversion, the pixels as scanned.
- DNG is exported from a saved scan (a version next to its master) or from an opened file (in the export folder). On a preview, Export is disabled.
- Format and Compression concern TIFF only: with DNG, these rows go away.

## Format {#format}

- RGB 16-bit linear, RGB 8-bit sRGB, Grey 16-bit linear or Grey 8-bit sRGB.
- 8-bit uses a provisional sRGB curve and profile. It has fewer levels than 16-bit linear.
- 16-bit linear: a converted image ([Develop](develop.md)) carries a linear sRGB (or linear grey) profile, so that Photoshop shows it as X1 Scan does; the scanner’s raw values, not converted, carry no profile.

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

## See also {#see-also}

- [Export](export.md)
- [Master DNG](master.md)
- [Scan journal](journal.md)
- [Metadata](metadata.md)
