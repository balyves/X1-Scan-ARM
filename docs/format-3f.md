# 3F (.fff) file format notes

- Big-endian TIFF, three IFDs:
  0. full image, RGB 16-bit, uncompressed, single strip (14-bit data ×4)
  1. thumbnail, RGB 8-bit
  2. same thumbnail, RGB 16-bit
- Private tags:
  - 33723 IPTC
  - 34152 (binary)
  - 34377 Photoshop image resources
  - 46277 binary block (film profile name, curves/tables), not yet decoded
  - 46279 software version and scanner serial number
  - 50457 Apple XML plist (4-byte BE length + XML) with all image settings;
    among them a key `Gamma` (a `<real>`): 2 in thirteen of the user's
    files, 2.27 in one **[confirmed]** (2026-11-30). X1 Scan reads this key
    only (lot 3b, step B3).
  - 50458 preview (header: channels, width, height as shorts, then RGB)

Readable with `tifffile` (Python).

- **IFD 0's pixels are encoded with the `Gamma` setting**: a value v holds
  a transmission of about v^Gamma **[hypothesis]** (docs/hypotheses.md).
  X1 Scan undoes it at opening (v ↦ v^Gamma); without the key, the pixels
  are taken as linear. FlexColor sends the X1 no table or curve (only
  0xF0, SET WINDOW and 0xE4 carry data in every capture, protocol.md §4)
  **[confirmed]**; that the X1's data is linear in transmission, and the
  gamma FlexColor's, applied when it writes the 3F, is a **[hypothesis]**
  (its TIFF against our flat-fielded data follows a slope of about 0.5 in
  log, protocol.md §10, which does not exclude a response of the sensor
  or the firmware; docs/hypotheses.md).
