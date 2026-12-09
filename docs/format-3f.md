# 3F (.fff) file format notes

- Big-endian TIFF, three IFDs:
  0. full image, RGB 16-bit, uncompressed, single strip (14-bit data ×4)
  1. thumbnail, RGB 8-bit
  2. same thumbnail, RGB 16-bit
- IFD 0 states 72 ppi (XResolution) in every file of the user's archive:
  not the scan's resolution **[confirmed]** (15 files, 2026-12-06).
- Private tags:
  - 33723 IPTC-IIM, declared as LONG (see "IPTC fields" below)
  - 34152 a second copy of the same IPTC datasets **[confirmed]** (15 files)
  - 34377 Photoshop image resources: only resource 0x0404 (IPTC) in the
    user's files **[confirmed]**
  - 46277 binary block (film profile name, curves/tables), not yet decoded
  - 46279 software version and scanner serial number
  - 50457 Apple XML property list, FlexColor's settings (see "Settings
    block" below). X1 Scan read only its `Gamma` in lot 3b (step B3); the
    whole block from lot 4, step A (`FlexColorSettings`).
  - 50458 preview (header: channels, width, height as shorts, then RGB)

Readable with `tifffile` (Python).

- **IFD 0's pixels are encoded with a gamma** of about 2: a value v holds a
  transmission of about v^2 **[hypothesis]** (docs/hypotheses.md).
  FlexColor sends the X1 no table or curve (only 0xF0, SET WINDOW and 0xE4
  carry data in every capture, protocol.md §4) **[confirmed]**; that the
  X1's data is linear in transmission, and the gamma FlexColor's, applied
  when it writes the 3F, is a **[hypothesis]** (its TIFF against our
  flat-fielded data follows a slope of about 0.5 in log, protocol.md §10,
  which does not exclude a response of the sensor or the firmware).
- Lot 3b (step B3) took the encoding to be the `Gamma` setting itself, and
  read the first `Gamma` of the block. Lot 4 (step A) found that `Gamma`
  also carries the midtone setting, and that a 3F holds several versions
  of its settings over one set of pixels (below): the encoding is `Gamma`
  ÷ the midtone factor, 2.0 in every version of the user's archive
  **[hypothesis]**. Since lot 4's step B, the app linearises a 3F with
  this encoding (docs/decisions.md, "Lot 4: FlexColor heritage").

## Settings block (tag 50457)

Found on the user's fifteen 3F files (2026-12-06). Our own description;
no setting file or excerpt of one is kept in the repository (CLAUDE.md,
rule 1).

- A 4-byte big-endian length, then an XML property list **[confirmed]**.
- Root dictionary: `CurrentIx` (integer) and `ImageSettings` (array, 1 to
  5 entries in the user's files) **[confirmed]**. Each entry is one
  *version* of the settings: FlexColor keeps the preset the scan started
  from and each version saved since. A file has one IFD 0, so all its
  versions share one set of pixels **[confirmed]**; that these pixels do
  not depend on a version's settings (for example the Gamma of the
  version active at the scan) is a **[hypothesis]** (docs/hypotheses.md).
- `CurrentIx` names the current version **[hypothesis]**: in the 8 files
  with several versions it is the last one, and its `Name` is a file name
  (the preset's name when there is only one version). The version FlexColor's own
  TIFF of the strip of slides was made with is the one `CurrentIx` names (its
  crop is that TIFF's size) **[confirmed]**, one file; in the user's files
  `CurrentIx` is always the last version, so "current" and "last" are not
  told apart yet.
- Each version: `Name` (string), `Info` (empty string), `Flags` (0),
  `Created` / `Modified` (dictionaries of date fields, all 0),
  `ImageCorrection`, `ImageDescription`.

### `ImageCorrection`

- `FilmType`: 0 positive, 1 colour negative, 2 black and white negative
  **[confirmed]** (the presets' names and folders).
- `Mode`: 0 RGB, 1 RGB "+" (16-bit?), 2 and 5 grey, 4 CMYK
  **[hypothesis]**: 4 is in every CMYK preset, 2 in the B&W presets, 1 in
  versions named "RGB standard+".
- `Shadow`, `Highlight`: 4 integers, [master, R, G, B] **[hypothesis]**
  for the order, in 1/64 of an 8-bit level **[confirmed]** (16 320 = 255 ×
  64 is the presets' default highlight). The full scale is a
  **[hypothesis]**: values up to 16 382 (255.97) are seen, which fits a
  scale of 0…256 as well as 0…255; X1 Scan takes 255 and clamps above
  (docs/hypotheses.md).
  - The master looks like the envelope of the channels: the lowest
    shadow, the highest highlight **[hypothesis]** (true in every file and
    preset seen).
  - For a negative, the levels are set on the inverted image
    **[hypothesis]**: the red shadow (the most transparent orange mask) is
    the lowest of the three, the blue the highest.
- `Gray`: 4 integers, [master, R, G, B], 0…255, 128 neutral **[confirmed]**
  for the default.
- `Gamma`: a real. Its link to the master `Gray` **[hypothesis]**, exact on
  the four versions of the archive where it is not 2:
  - Gray 110 → 2.267 716…, 115 → 2.188 976…, 120 → 2.110 236… (under 128,
    Gamma = 2 × (254 − Gray) / 127);
  - Gray 129 → 1.992 187 5 (above 128, Gamma = 2 × (384 − Gray) / 256; one
    point);
  - Gray 128 → 2.0 everywhere else.

  So `Gamma` = encoding (2.0) × a *midtone factor* f(Gray), and `Gray` is
  the rounded image of that factor. Which way a factor above 1 moves the
  midtones (brighter, as the grey slider of a levels tool, is assumed) is a
  **[hypothesis]**. The user's note that an old gamma of 2.2 is a midtone
  of 1.20 (FlexColor 4.5 Addendum) does not fit Gamma / 2 = 1.10; a base
  of 1.8 would (2.2 / 1.8 ≈ 1.22) **[hypothesis]**, to settle on the Mac
  Pro (docs/journal.md, 2026-12-06).
- **Midtones measured** (2026-12-09, FlexColor's own TIFFs of a slide strip
  and of a colour negative, one setting changed at a time against a
  neutral version; `tools/decode/measure_flexcolor_settings.py`): the
  midtone field acts as a power of the output values, y = x^p, the same
  over the tones (rms 0.003–0.007 on 0…1) **[confirmed]** on these two
  series:
  - field 1.20: p = 0.845 (slides) and 0.841 (negative), 1/p ≈ 1.186,
    the midtones brighter;
  - field 0.79 (typed 0.80, shown 0.79 by FlexColor): p = 1.175 and
    1.173, 1/p ≈ 0.852;
  - the two effects are nearly inverse (p₁ × p₂ = 0.99), while the
    fields' values are not (1.20 × 0.79 = 0.95). The displayed value is
    therefore not the exponent of the output values **[confirmed]** (it
    may be an exponent applied in another encoding); which integer `Gray`
    and which `Gamma` stand behind each field value is not known: no
    settings block is in FlexColor's TIFFs **[hypothesis]**
    (docs/hypotheses.md). In X1 Scan's units (Midtones = 100 log2(1/p),
    a power of linear light being the same power of any encoding): field
    1.20 ≈ Midtones +24.4 (slides) / +24.9 (negative), field 0.79 ≈
    −23.2 / −23.1.
- `Contrast`, `Brightness`, `Lightness`, `Saturation`: integers. Seen in
  the archive: Contrast 0, 10, 20; Brightness −20 … 18; Lightness 0, 15;
  Saturation 0 … 26. `EnhancedShadow`: boolean. Measured on the same two
  series (2026-12-09), each at ±30 or 30 against 0 **[confirmed]** for
  these values:
  - Contrast: an S that keeps 0 and 1. On the TIFF's own values (Adobe
    RGB, 2.2), the shape of X1 Scan's Contrast centred at 0.5 fits it
    with an rms of 0.004–0.007, at +79 / +81 for +30 and −74 / −75 for −30
    (slope at 0.5: 1.47–1.53 and 0.48–0.56). X1 Scan applies its curve to
    sRGB-encoded values instead; there the best match is +92 (slides) /
    +111 (negative) for +30 and −83 / −106 for −30, with a worse rms
    (0.007–0.012) and beyond X1 Scan's ±100 for the negative. FlexColor's
    S therefore acts on values encoded close to 2.2, not on sRGB values
    **[hypothesis]** (the better fit is the only evidence).
  - "Luminosité" (the French interface's name; that it is `Brightness`
    and not `Lightness` is a **[hypothesis]**): +30 is a gain on the
    output values, black fixed, white reached at an input of 0.67–0.70
    (≈ X1 Scan Exposure +1.17 to +1.27 EV, rms 0.005–0.011); −30 raises
    the black instead, the input black at 0.33–0.37, which is no exposure
    (rms 0.08 as one). On the slides the white stays at 1 (output 1.000
    for every input above 0.95), so that the straight line fitted (rms
    0.011–0.015) is only approximate near the top; the negative has no
    input above 0.95. The two signs are two different operations.
  - Saturation: 0 gives the neutral TIFF exactly, so the neutral
    version's own Saturation was 0 (whether 0 leaves the colours
    unchanged is not shown by this: **[hypothesis]**); 30 scales the
    chroma by 1.21–1.23 on linear light around the grey of the TIFF's
    Adobe RGB primaries (1.19–1.22 with Rec. 709 weights), roughly X1
    Scan's Saturation +21 to +23, not +30. The model fits less well than
    for the tones (rms 0.02–0.03): FlexColor also darkens the colours
    slightly (the grey falls by 0.008–0.023 on linear light).
  - How Contrast, positive Brightness and Saturation scale with other
    values than ±30 (a straight line through 0 assumed) is a
    **[hypothesis]**.
- `AutoShadow`, `AutoHighlight`: integers (Auto %), 0 in every file.
  `RemoveCastShadow`, `RemoveCastHighlight`: booleans (Neutralise).
- `ColorCorr`: 36 integers, the 6 × 6 CC correction **[hypothesis]** for
  the layout.
- `Gradations`: 7 curves, each a `Points` array of dictionaries `X`, `Y`
  (0…255) and `DY`. `ApplyCurves`, `ApplyHistogram`, `ApplySliders`,
  `ApplyCC`, `ApplyUSM`, `ApplyDust`, `ApplyCNFilter`: booleans, whether
  each tool is applied (a version with a 5-point master curve and
  `ApplyCurves` false exists). Which keys each switch governs is a
  **[hypothesis]** taken from FlexColor's per-tool presets: the Color
  Corrections tool's preset holds `ColorCorr` and `Saturation` (so
  `ApplyCC` governs Saturation too), the Gradation Sliders tool's
  `Brightness`, `Contrast`, `Gamma` and `Lightness`.
- Unsharp mask: `USMAmount`, `USMRadius`, `USMNoiseLimit`, `USMDarkLimit`,
  `USMColFactor` (3 integers). `DustLevel` (FlexTouch), `ColorNoiseRadius`,
  `NoiseFilterBias`, `Threshold`, `DotColor` (14 integers), `EndPoints`.
- Profiles: `InputProfile`, `RGBProfile`, `CMYKProfile`, `GrayProfile`,
  dictionaries with a `Name` (or `false`); `Convert`, `EmbedProfile`,
  `SoftProof`.
- In later versions only: `FilmCurve`, `EV`, `Tint`, `ColorTemperature`,
  `ColorModel`, `LensCorrection`, `VignetteAmount`, `GradationSliders`.

### `ImageDescription`

- `CropLeft`, `CropTop`, `CropRight`, `CropBottom`: reals, in
  **centimetres at `Resolution`**, in the 3F's own coordinates before
  rotation **[confirmed]**, from its top-left corner **[hypothesis]** (a
  bottom-left origin gives the same sizes: docs/hypotheses.md): on the strip of slides, 58.268
  × 60 cm at 300 ppi are the 6 882 × 7 087 px of FlexColor's TIFF of that
  version; on three others, a crop equal to the whole 3F is its size at
  300 ppi (to 1 px) with the file turned 90°, 180° or 270°. Right and
  bottom at 0: no crop **[confirmed]**. That `Zoom` does not enter is a
  **[hypothesis]** (one version at 57 % whose crop fits the 3F at 100 %).
- `Rotation`: degrees (0, 90, 180, 270); clockwise is a **[hypothesis]**.
  `Mirror`: boolean.
- `Resolution` (output ppi), `Zoom` (%), `Frame`, `FeederPosition`,
  `Aperture`, `Exposure`, `ISO`, `AutoFocus`, `CaptureType`, `Descreen`,
  `AdaptiveLight`, `ResizeLevel`.

### Not found

- **Approval level** (the badge FlexColor shows under thumbnails): in none
  of the fifteen files **[confirmed]**: not in the settings block, the
  IPTC (no 2:10), the Photoshop resources, the Finder label (FinderInfo
  colour 0 everywhere), the resource fork (one icon only) or the `.xmp`
  next to three files (dc:creator and dc:rights only). Where FlexColor
  keeps it is unknown **[hypothesis]**: perhaps a file of its own in the
  folder, or none was set on these files.

## IPTC fields (tag 33723)

- IIM datasets (0x1C, record, dataset, length on 2 bytes, value), then
  padding **[confirmed]**. In the user's files: 2:0 (version), 2:116
  (Copyright, empty), 2:80 (By-line: FlexColor's Signature), 2:120
  (Caption), 2:55 and 2:56 (date and time created).
- No coded character set (1:90) is written; Mac OS Roman is assumed for
  non-ASCII text **[hypothesis]**.

## FlexColor presets (.xml)

- An XML property list whose root holds one `ImageSetting`: the same
  dictionary as one version of a 3F's settings block **[confirmed]** (186
  files of the user's local collection, 2026-12-06).
- Tool presets (one tool's keys at the root, with `Default` or `SortKey`)
  are not film presets: Sharpness, FlexTouch, Color Noise Filter, Color
  Corrections, Gradation Curves, Gradation Sliders, Histogram.
- The file name is the preset's name; `Name` inside is empty.
