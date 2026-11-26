# Master DNG

Each scan is saved once, as a master, in the export folder (or its batch sub-folder).

## The file {#master}

- Each scan is saved once as a master: a linear DNG, still a negative, neither turned nor cropped.
- It is compressed losslessly and holds the scan’s details: holder, resolution, frame sent, date, app version.
- The master’s Lens field holds the holder, in English, e.g. “Film holder 6×7 (50200401)” (“6x7” in EXIF).
- Settings › Export › “Scanner owner”: written in each master (Owner field in Lightroom). Empty by default: nothing is written.
- It is never written again. Its recipe notes its SHA-256 fingerprint.
- It is locked in the Finder if the disk allows it. Otherwise the status bar says “not locked”.
- Its colours are provisional, until a profile of the X1 exists: a colour negative should keep its orange mask.
- Settings › Export › “Also save a raw TIFF” adds a 16-bit TIFF of the same pixels, next to the master. If it cannot be written, the status bar says so.

## Before a scan {#before-scan}

- X1 Scan checks that the export folder exists and can be written to.
- Otherwise the scan does not start and a message says why.
- If the master cannot be written after the scan, “Choose Another Folder…” saves it in the folder you choose, without scanning again. That folder becomes the export folder.
