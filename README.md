# X1-Scan-ARM

**Open-source scanning software for the Hasselblad Flextight X1 on modern macOS (Apple Silicon).**

> **Status: research.** The X1 protocol is being decoded from captures of
> FlexColor. On 2026-11-16 our application ran a complete preview on a real X1
> from macOS 26 Tahoe, by replaying FlexColor's captured sequence byte for
> byte; it cannot run a full-resolution scan yet. Do not use anything in this
> repository on a real scanner unless a tool explicitly says it is read-only,
> except the preview of `docs/test-session.md` part E, under its conditions
> only: the captured sequence right after power-on, the X1 switched on just
> before, the holder of the capture.

## Why

The Flextight X1 is still an excellent film scanner, but its only software,
FlexColor 4.8.13 for Mac, is a 32-bit Carbon/QuickTime application. It stopped
working with macOS 10.15 Catalina, and Hasselblad has ended support. Owners are
left with old Intel Macs running Mojave, or Windows machines with FireWire cards.

X1-Scan-ARM aims to let the X1 scan again from a current Mac.

## How it works (what we know so far)

- The X1 connects over **FireWire 800** and presents itself as a generic
  **SCSI device over SBP-2**. No proprietary kernel driver is involved.
- On macOS it can be reached through Apple's public **SCSITaskUserClient** API
  (IOSCSIArchitectureModelFamily).
- On Apple Silicon the hardware chain is: Thunderbolt 3 → Thunderbolt 2 adapter
  (A1790) → Thunderbolt → FireWire 800 adapter (A1463) → X1.
- **macOS 15 Sequoia** still includes Apple's FireWire stack.
  **macOS 26 Tahoe** removed it; the open-source
  [ASFireWire](https://github.com/mrmidi/ASFireWire) DriverKit driver
  provides the same SCSI device there: a complete preview ran through
  ASFireWire 0.6.0 on 2026-11-16.
- Unlike older SCSI Flextights, the X1 **boots on firmware stored in its own
  flash memory**: no firmware upload is needed from the host for a preview.
  No Hasselblad firmware is distributed here.

See [`docs/`](docs/) for the protocol, the hardware chain and the project
journal, and [`tools/`](tools/) for the probe, capture and decode tools.

The application has a built-in help in English and French (Help > X1 Scan
Help, written in [`docs/help/`](docs/help/)) and a discovery mode to try it
without a scanner (File > Try Without a Scanner).

## Scope

- **Flextight X1 only.** Other Flextight / Imacon models are out of scope.
- Scanning first; image processing (3F files, film profiles) builds on existing
  open-source work where possible.

## Roadmap

1. ~~Read-only first contact: enumerate the device, INQUIRY, TEST UNIT READY,
   status and serial number.~~ Done (2026-11-12).
2. ~~Capture the real command sequence from FlexColor on a Mojave Mac.~~
   Initialisation and preview done (2026-11-12).
3. ~~Decode preview image data.~~ Done (2026-11-12).
4. Read-only calibration backup: read and save everything the scanner
   reports about itself with the read-only commands (vendor mode pages 0x20,
   0x21, 0x23, 0x25-0x27 and 0x29, those seen in the captures; log page 0x30;
   0xEE registers) before any command that changes its state. Whether EEPROM or flash contents can be read on the X1 is
   unknown; any command outside `CommandPolicy.readOnly` needs a capture and
   explicit approval. The backup will contain the scanner's serial number and
   stays outside the repository.
5. Capture a full-resolution scan.
6. ~~Preview driven by our own code.~~ Done (2026-11-16): FlexColor's
   sequence right after power-on, replayed byte for byte on a real X1 from
   macOS 26 Tahoe through ASFireWire 0.6.0.
7. Full scan. Output (lot 2 of the application, 2026-11-26, on the virtual
   X1 and with FlexColor's captured 2 000 ppi scan): each scan is saved
   once as a linear DNG master (still a negative, lossless, locked, its
   SHA-256 in the recipe beside it); exports as TIFF (recipe rendered) or
   DNG (master's pixels, the recipe as instructions for Lightroom); file
   name tokens, batch sub-folders, a scan journal (X1Scan-journal.csv),
   IPTC metadata templates and the editing of files already saved. No
   .fff/.3f is ever written.
8. Colour: input ICC profile built from an IT8.7/1 target, film rendering.

Planned for lot 3 of the application (`docs/decisions.md`, "Lot 1b"): RGB
values under the pointer in the settings panel's Information area, with
the pipettes and the densitometer (log10 densities next to RGB values).

Discovery mode's sample photograph (`app/X1Scan/Sample/`, not added yet):
two images of the same film, one for the preview and one for the scan
(user's decision of 2026-11-21, `docs/decisions.md`, "Lot A: discovery
mode"). The preview's pixels are drawn three
times taller than wide (1:3, a [hypothesis] until real scans are
captured: `PreviewGeometry.pixelAspectRatio`, `docs/decisions.md`, "Pixel
aspect"); the decoded scan's pixels are square, its raw lines being 3/5
of a column (`ScanDecoding.linesPerOutputLine`). Each image then becomes
its own film (`SampleFilm.film(from:rowsPerColumn:)`: 3 for the preview,
3/5 for the scan). Today one film, with `rowsPerColumn` 1, is given to
both: a photograph added now would come out stretched in the preview and
flattened in the scan.

Future ideas, not scheduled, in no particular order. Those that drive the
scanner (holder detection, HDR, averaging, all openings, guided calibration,
Image Capture and Photoshop integration, strip thumbnails and batch
scanning) depend on sequences captured from FlexColor:

- Holder detection.
- HDR: a second, long-exposure pass.
- Multi-pass averaging.
- Scan all openings of a holder.
- Guided calibration.
- Image Capture and Photoshop integration.
- ICC profile embedded at export (Adobe RGB, ProPhoto, sRGB, Display P3).
- Re-open existing 3F files with their FlexColor settings and export them to
  DNG/TIFF; settings that need a Hasselblad film profile are reported, not
  emulated (see `docs/decisions.md`).
- Thumbnails and batch scanning of all frames of a strip.
- Move the crop frame with the keyboard: arrow keys move it by one step
  (one preview pixel), Shift + arrow keys by ten, with VoiceOver announcing
  the new position and size.
- A preview of the metadata before a batch edit writes them (templates,
  export and batch editing exist since lot 2).

## Related projects

- [eigenshell/flextight-shenanigans](https://github.com/eigenshell/flextight-shenanigans):
  protocol work on the SCSI Flextight Precision II.
- [rohanpandula/flexcolor-tool](https://github.com/rohanpandula/flexcolor-tool):
  FlexColor film profiles and 3F reader.
- [firenzemc/imaconfilm](https://github.com/firenzemc/imaconfilm):
  negative developer for .fff files.
- [wehw93/FlexColor-Next](https://github.com/wehw93/FlexColor-Next):
  3F editor for Apple Silicon (no scanner control).
- [mrmidi/ASFireWire](https://github.com/mrmidi/ASFireWire):
  FireWire on macOS 26 via DriverKit.

## What this repository never contains

No Hasselblad software, firmware, FPGA bitstreams or film profiles. No scan
files. Contributions including such material will be refused.

## Disclaimer

This is an independent, non-commercial project. It is not affiliated with,
endorsed by, or supported by Hasselblad or Imacon. "Hasselblad", "Flextight",
"Imacon" and "FlexColor" are trademarks of their respective owners and are used
here only to describe compatibility.

Driving scanner motors with incorrect parameters can damage the hardware. Use at
your own risk.

## License

[MIT](LICENSE), except the application icon (`app/X1Scan/Icon/`):
© 2026 BBH Solutions Visuelles Sàrl, **not** under the MIT licence; see
[LICENSE-ICON](LICENSE-ICON).

This product includes DNG technology under license by Adobe. (X1 Scan writes
its masters and DNG exports with its own encoder; Adobe's royalty-free DNG
Specification patent license asks for this notice.)
