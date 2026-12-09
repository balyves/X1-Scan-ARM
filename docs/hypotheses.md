# Open hypotheses

One line per open **[hypothesis]**: the statement, the evidence that is
missing, and the capture (or test) that would settle it. Remove a line
when it is confirmed or refuted (and say so in `docs/journal.md`). First
version (2026-11-19): the hypotheses of the work since 2026-11-17; the
older ones in `docs/protocol.md` §1-§11 are still to be added.

## Scan windows (protocol.md §9)

- Offset 62 is computed from FlexColor's own frame coordinates. Missing:
  those coordinates. Settle: frames typed numerically, if FlexColor allows
  it, scanned at several resolutions.
- At coarse resolutions FlexColor moves the frame to its output pixel
  grid (−48 at 600 ppi). Against it: the moved frame's −63. Settle: one frame
  at 600 and 300 ppi at several sub-pixel positions (zoom 100 %).
- One unit of offset 62 is 1/28 800 inch (0.88 µm). Missing: an
  independent length. Settle: a target of known size scanned with frames
  at known distances.
- Offsets 54 / 58 move the CCD and the lens (thin-lens model in the
  optical resolution O). Missing: values for other holders. Settle: scans
  at several resolutions with one other holder.
- *M* (highest optical resolution) is 3 200 for the 6×7, 6 300 for the
  35 mm strips, 2 040 for the 4×5. Missing: scans near those limits.
  Settle: scans at 3 300, 4 100, 6 300 ppi with each holder.
- The 400-line step sweeps the focus and FlexColor keeps the sharpest
  line. Missing: FlexColor's sharpness measure. Settle: frames on targets
  of known focus behaviour.
- Our sharpness measures (gradient energy, Laplacian variance,
  normalised gradient energy; `X1Image.FocusSweep`) pick a line close
  enough to FlexColor's *i* for the image (today 0 to 31 lines apart on
  the 29 6×7 scans at 1 000-3 200 ppi, mean 6.6 to 7.1). Missing: what a
  difference of n lines does to the sharpness of the image. Settle: one
  frame of a fine target scanned with FlexColor, then the same 400 lines
  read by our measure, and scans at *i* and *i* ± 5, 10, 20, 30 lines
  (computed windows: only after CLAUDE.md rule 4 is changed).
- The manual focus correction (in lines of the sweep, 50 units each)
  moves the plane of best focus in proportion, the same way at every
  resolution. Missing: any scan with a correction. Settle: the same scan
  with corrections −10, 0, +10 on a fine target (same condition).
- One line of the sweep is 50 units of 54 / 58 and line 0 is base +
  10 000 (protocol.md §9). The 31 scans only show multiples of 50 from
  base + 10 000: they do not tell a sweep of 50 per line from FlexColor
  rounding a continuous focus value to 50, or another start. Settle: a
  target with a known depth step (or tilted) read by the 400-line step,
  where the sharpest line must move by a predictable amount.
- At 600 ppi offset 62 predicted by option A is 43 to 53 units above
  FlexColor's (family 2, three predictions; 600 ppi left out of the
  menu). Likely the same cause as the 600 ppi move to the output pixel
  grid above. Settle: the same frame at 600 and 300 ppi at several
  sub-pixel positions (zoom 100 %).
- Option A (offset 62, decisions.md "Offset 62 of the 400-line window")
  counts the middle of the frame from offset 18: offset 18 + (offset 26 −
  2 × gap − 2) ÷ 2 lines: offset 18 is taken as the first image line (the
  2 × gap + 2 extra lines of offset 26 do not move it) and the image as
  offset 26 without those extra lines. Missing:
  the drum position of the image lines (option A is within −6 to +24 units
  of FlexColor's value, which does not separate this from other
  conventions). Settle: a target with a mark at a known position along the
  drum, scanned with frames typed so that their middle is on the mark;
  the mark must appear in the 400 lines of the focus step.
- Calibration and references are skipped for some scans by a rule not
  known. Settle: the same scan repeated at timed intervals.
- 32 units of offset 62 (0.028 mm) do not change the focus found.
  Settle: on the real X1, the same frame with offset 62 shifted: a window
  never captured, so only with the user's explicit approval and a change
  of CLAUDE.md rule 4 (decision of 2026-11-19: simulator only until then).

- A scan cancelled in another step stops the same way as during the
  400-line step (§12). Settle: a FlexColor scan cancelled during the image.
- Byte 49 is the horizontal binning; offset 18 is the start of the frame
  along the drum (§9). Settle: already strongly supported; a frame typed
  at a known position would confirm offset 18.

## Holders (protocol.md §13)

- The low-resolution passes of the 6×6 / 6×4.5, 6×6×2 and 24×36 do not
  depend on the original (two originals each). Missing: very different
  originals. Settle: a first preview with an empty holder and with a dense
  film.
- The low-resolution passes find the film, the mask or the frames.
  Settle: those holders with and without film.
- The meaning of the bits of the holder code. Settle: holders not read
  yet.
- The preview window of each holder is fixed by FlexColor (rule not
  found). Settle: a holder not captured yet.
- Stopping right after the holder code read (other holder than the 6×7)
  leaves the X1 in a harmless state. Settle: the first such stop on the
  real X1, then a preview (the stop is decided, not implemented yet).
- Session start values after a cold-type start come from FlexColor, not
  the X1. Settle: two cold starts with FlexColor's preferences reset.

## Calibration

- Values that come from the X1's calibration (positions, 54 / 58, page
  contents) may change after a recalibration (every capture up to
  2026-11-19 was made with the original one: the user's statement; the
  recalibration planned for 2026-11-20 had not been made on 2026-11-25:
  the user's statement). Settle: docs/test-session.md part J.
- With the X1's original calibration (no recalibration: the user's
  statement of 2026-11-25), the page 0x20 read after
  `F0 00 00 01 01 01` in the cold sequence spreads from 13 579 to
  14 219: FlexColor 14 219, 14 027, then 14 155, 13 963, 13 963 (three
  cold starts, 2026-11-26); X1 Scan 14 027 to 14 219 (2026-11-16 to 18),
  13 579 and 13 963 (2026-11-25), 13 707 and 14 219 (2026-11-26); the
  first page 0x20 read was 8 203 every time. Since 2026-11-26 those reads
  accept 13 451 to 14 475 (decisions.md, "Real X1: cold calibration
  positions"). The cause of the spread is unknown (cold start itself,
  temperature, holder present or not, holder type at power-on, or a
  difference between X1 Scan's run and FlexColor's, such as the 0xD3 /
  0xEE reads or the timing between commands: possible causes, none
  checked). Both values below 13 963 come from X1 Scan, one of them with
  the X1 on for more than 20 minutes. Missing: whether FlexColor ever
  reads that low, and what differs in X1 Scan's runs that do. Settle: more
  FlexColor cold starts on the reference Mac, and X1 Scan's real cold
  previews logged with the time since power-on.

## Application (lot 1)

- Preview columns 0-4, whose white reference is at the dark level, are
  masked or unlit CCD pixels (the preview's part of the width margin,
  protocol.md §10), not image. The fixtures' image reads already hold
  these columns (at most about 300-480), but the holder's edge is dark
  there too, so they do not settle it. Settle: a preview whose image is
  bright at its left edge (clear film or an empty holder at that edge),
  in part J. If confirmed, the exposure measure leaves them out (user's
  decision of 2026-11-20, not coded yet).

- The exposure indicator's thresholds, clipping at 64 000 and noise floor
  at 1 024 on the 16-bit raw samples (decisions.md, "Lot 1: exposure
  indicator"), are round guesses. Missing: measured levels. Settle: dark
  frames (lamp off or an opaque holder) for the noise floor, an
  over-exposed frame (empty holder, about 58 000) for the clipping level.

## Application (lot 3c)

- Flushing the Core Animation transaction at each tick is what makes the
  Straightening Rule's edge scrolling visible: without it the timer moved
  the clip view while the screen stayed still (decisions.md, "Lot 3c:
  measuring and viewing"). Missing: the same build tried with and without
  it (one gesture per build so far), then why the run loop's own commit
  did not show it. Settle: a build without the flush, the same gesture at
  200 % with the journal on. Not planned: the flush is kept (user's
  decision of 2026-12-06).

## Installation check (assistant)

- On Tahoe with ASFireWire, an X1 on and connected but not yet visible
  (no `ASFWSBP2Nub` under `ASFWDriver`, no `SCSITaskUserClientDevice`)
  becomes visible after some delay without unplugging the adapter; when
  it does not, unplugging and plugging the adapter again is needed. Seen
  once (2026-11-26): X1 on since about 16:03-16:04 (the user's
  statement), not visible at 16:04:32 and 16:05:05, visible at 16:07:15
  after the user checked the X1 and its cable: at least about a minute,
  up to three or four. For reference, a normal start with the chain
  plugged in took 18 s to 48 s (17:07:52 power-on). A case where the X1
  stays invisible until the adapter is replugged, without a hot unplug,
  was never observed. Missing: listings over time in
  both cases (how long, and whether the registry differs between them).
  Settle: `ioreg` listings every 30 s after power-on, then after a chain
  reset, outside the repository.
- After the X1's FireWire cable is unplugged while the chain is live,
  the Mac loses the adapter (no Thunderbolt device, no 1394 controller,
  no ASFireWire entry) until the chain is plugged into the Mac again; it
  does not come back by itself (seen once, 2026-11-26: 20 minutes of
  listings, X1 switched on meanwhile). The assistant should then say
  "unplug and plug the adapter again" (not coded). Missing: a second
  occurrence, whether unplugging at the X1's end or the adapter's end
  matters, and whether the cable or a disturbed Thunderbolt link (the
  adapters' own Thunderbolt devices disappeared too) is the cause. Settle:
  the same hot unplug without touching the adapters, then `ioreg`
  listings.
- With the X1 switched off (cable in place), ASFireWire may keep showing
  the X1 (`ASFWSBP2Nub`, `SCSITaskUserClientDevice`, `Imacon` /
  `Flextight X1`): the presence check then reports an X1 that is off
  (seen once, 2026-11-26, two listings a few seconds apart; how long
  after switching off is not known). Missing: listings over several
  minutes after switching off. Settle: `ioreg` every 30 s after
  switching the X1 off.
- FlexColor's 0xD3 polling between the end of initialisation and
  `CF 00 01 80` (28, 3 and 1 reads in the cold captures of 2026-11-26,
  about one per second) is its idle polling until the user clicks
  Preview, not a wait for a value from the X1 (no common last value:
  `00 00`, `00 0e`, `00 0e`; the run that reached that point latest after
  power-on polled the most). The older reading, a wait for the holder
  (protocol.md §4), is weakened. Missing: a cold capture where the click
  is deliberately delayed. Settle: that capture; the count should follow
  the delay.
- The unregistered `IOSCSIParallelInterfaceDevice@0` and `@1` under
  `ASFWSCSIController` exist with no device connected (they are not
  traces of the X1). Missing: a listing with the X1 off or its cable
  out. Settle: that `ioreg` listing.
- A FireWire controller is seen as soon as the adapter is plugged in,
  with or without a device on it (`InstallationCheck.swift`). Missing: a
  listing with the adapter plugged in and nothing on it. Settle: that
  `ioreg` listing.
- A driver installed but not allowed yet (System Settings) shows
  something in the registry that the assistant could tell apart
  (decisions.md, "Installation check"). Missing: a listing in that
  state. Settle: `ioreg` right after installing ASFireWire, before
  allowing it.

## Master DNG (lot 2)

- The provisional colour matrix (XYZ D65 → linear sRGB, AsShotNeutral
  1 1 1) shows a colour negative with its orange mask in Camera Raw and
  Lightroom (decisions.md, "Master DNG"). Missing: the DNG opened there.
  Settle: open a master of a real scan in Camera Raw and Lightroom.
- ImageIO refuses a DNG below a minimum size on each side, around
  150-160 px (decisions.md, "Master DNG"). Missing: sizes between those
  tried. Settle: a throwaway series of DNG sizes read with `sips`.
- Camera Raw opens a master at its Workflow Options resolution (300 ppi
  by default) whatever the file says, IFD 0 or XMP `tiff:XResolution`
  (decisions.md, "Master DNG", Resolution). Missing: a master with the
  XMP fields opened in Camera Raw. Settle: open a new master in Camera
  Raw, then change the Workflow Options resolution and see whether the
  value shown in Photoshop follows.
- The X1's data is linear in transmission, so the masters' LinearRaw is
  right (decisions.md, "Lot 3b, step B3"). Known: FlexColor sends the X1
  no table or LUT [confirmed]; its TIFF follows a slope of about 0.5 in
  log against our flat-fielded data. Missing: the sensor's or firmware's
  own response. Settle: a step wedge of known densities scanned to a
  master with X1 Scan.

## Export (lot 2)

- Lightroom and Camera Raw read `crs:CropTop/Left/Bottom/Right` in the
  stored image (before the TIFF orientation), and `crs:CropAngle` with
  the sign of X1 Scan's angle (positive clockwise on screen), reversed by
  a mirror (decisions.md, "Export: TIFF or DNG"). Missing: a DNG export
  with a quarter turn, a mirror and an angle opened there. Settle: export
  a scan turned a quarter, mirrored, with an angle of +2°, and compare
  Lightroom's crop with X1 Scan's.

## Metadata (lot 2)

- Lightroom opens the X1's .fff and the Flextight .3f files and reads
  the sidecar .xmp X1 Scan writes next to them (decisions.md,
  "Metadata"). Missing: such files imported into Lightroom. Settle:
  import a .3f and a .fff with their .xmp and look for the template's
  fields.

## Journal (lot 2)

- Two Macs appending to the same X1Scan-journal.csv on an SMB share
  never write over each other's lines (each line is one `write` with
  `O_APPEND`; decisions.md, "File names, batch sub-folder, journal").
  Missing: two Macs scanning or exporting into the same NAS folder at the
  same time. Settle: such a session, then count the lines.

## Opening files and conversion (lot 3a)

- The pixels of a FlexColor 3F (IFD 0) are encoded with a pure power: a
  value v holds a transmission of v^g, without a linear part. Lot 3b
  (step B3) took g to be the 3F's `Gamma` setting and undoes it at
  opening; lot 4 (step A) found that `Gamma` also carries the midtone
  setting, g being `Gamma` ÷ the midtone factor, 2.0 in every version of
  the archive (section "FlexColor heritage (lot 4)" below). Measured on 2026-11-30 (read only, outside the
  repository, on the user's copies: eight colour negatives, one B&W
  negative, one slide, one strip of slides), before the correction:
  - each 3F's settings block holds `Gamma`: 2, and 2.27 in one file;
  - a 3F shown as it is looks normally exposed, not dark;
  - the strip's 3F and the 8-bit TIFF FlexColor saved from it (Adobe RGB
    (1998) profile, gamma 2.2; neutral settings, Auto levels on), matched
    by quantiles over the same area: the TIFF is the 3F after levels
    (black at 2 650 to 3 030 / 65 535) and a further power of 1/1.14 to
    1/1.28 per channel (within 1.8 / 255), near the 2.2 / 2.0 = 1.1 of
    an encoding of 2 re-encoded at 2.2, far from the 1/2.2 a linear 3F
    would need;
  - read as linear: colour negative bases 0.14-0.21 / 0.31-0.35 /
    0.41-0.46 D and density ranges 0.24-0.50 D, B&W base 0.12 D and range
    0.56 D, slide range 1.2 D (Dmin 0.06-0.10 D): about half the usual
    values. Linearised with a power of 1.8 / 2.0 / 2.2, the colour
    negative bases (seven of the eight; the eighth is another stock)
    become 0.24-0.29 / 0.56-0.62 / 0.81-0.84 D, 0.27-0.33 / 0.62-0.69 /
    0.90-0.94 D, 0.30-0.36 / 0.68-0.76 / 0.99-1.03 D (expected about
    0.25 / 0.6 / 0.9); the ranges 0.43-0.89, 0.48-0.98, 0.53-1.09 D; the
    slide's range 1.9-2.2, 2.1-2.5, 2.4-2.8 D (Dmin 0.12-0.24 D); the B&W
    base 0.21 / 0.23 / 0.26 D, its range 1.0 D at 1.8 (at 2.0 and 2.2 the
    99.9 % reaches 2.4 D, probably the analysis's fixed raw thresholds,
    not checked).

  After the correction (the real opening, 2026-11-30): colour negative
  bases 0.27-0.36 / 0.62-0.77 / 0.90-1.04 D (the eighth, another stock,
  0.38 / 0.56 / 0.71 D), ranges 0.48-0.99 D; B&W base 0.23 D, range
  1.12 D; slides 2.1-2.5 D (Dmin 0.13-0.22 D).

  - a 16-bit TIFF FlexColor wrote from the strip's 3F (Auto levels off,
    every setting at 0, converted to Adobe RGB (1998), gamma 2.2, profile
    embedded; the whole strip reduced about 4.37 times), compared by
    quantiles over the whole image: FlexColor still maps 3F values up to
    about 0.05 (3 100 to 3 600 / 65 535) to black and about 0.92 to white;
    between them the TIFF is the 3F to a power of 1/1.135 (R), 1/1.239 (G),
    1/1.062 (B), about 1/1.15 on average (within 0.012 / 1), against the
    1/1.10 (2.2 / 2.0) of a pure power of 2. Compatible with a pure power
    within about ±0.1 on the ratio, not a proof: the conversion to Adobe RGB
    mixes the channels, and the black point at 0.05 may be FlexColor's
    default levels or the sensor's floor in the 3F (the strip's darkest
    values, 0.0455 in every channel, 2.68 D once linearised).
  - the gamma of 1.8 shown in FlexColor's preferences belongs to the grey
    output profile ("Gamma 1.8", user's check of 2026-11-30), not to the
    3F: the 3F files declare 2 (and 2.27 in one).

  Missing: whether the encoding is a pure power (or a curve with a linear
  part or a pedestal near black). Settle: at the next session with the X1,
  the same frame scanned with X1 Scan (a master, linear) and with
  FlexColor (a 3F), compared pixel by pixel (user's plan of 2026-11-30);
  or a step wedge of known densities scanned to 3F.
- 3F files written by FlexColor for other Flextight models share the X1's
  layout (big-endian, IFD 0 RGB 16-bit, uncompressed). Missing: such a
  file. Settle: one 3F of another model from the user's archive.
- What differed between the TIFF and the positive DNG on opening came
  from the applications: an image editor read the 16-bit linear TIFF
  without a profile in its working space (darker), and Lightroom rendered
  the DNG with its default profile and tone curve. A positive DNG's linear
  ProfileToneCurve (tag 50940) makes Lightroom and Camera Raw show it
  without that curve. Missing: the new files opened. Settle: the TIFF
  with its linear profile in Photoshop and the positive DNG in Lightroom
  and Camera Raw, compared with the screen (user's tests after lot 3a).
- Auto's default percentiles (0.1 / 99.9 % per channel, the density read
  as an sRGB-encoded value, lot 3b's Linear rendering) give a readable
  positive on real negatives. Missing: real colour and B&W negatives with
  the tones of lot 3b. Settle: the user's tests of lot 3b (stop after
  step B2).

## FlexColor heritage (lot 4)

Found on the user's fifteen 3F files and 186 presets, read only
(docs/format-3f.md, "Settings block"; 2026-12-06). The reference TIFFs and
screenshots that would settle them are listed in docs/journal.md
(2026-12-06).

- `Gamma` = 2 × f(master `Gray`), f = (254 − Gray) / 127 under 128,
  (384 − Gray) / 256 above, 1 at 128. Missing: more than one point above
  128, and a value of Gray FlexColor itself shows next to a Gamma.
  Settle: screenshots of the Histogram and Gradation tools with Gamma
  2.2, then with Gray 110 and 145. New (reference TIFFs of 2026-12-09):
  the midtone field typed 0.80 shows 0.79 (an integer Gray behind it),
  and the fields 1.20 and 0.79 give nearly inverse exponents (1/1.186
  and 1/0.852; docs/format-3f.md). Which Gray and Gamma each stands for
  is still missing. Settle: the same two field values saved as versions
  of a 3F, their Gray and Gamma read (read only) and compared with the
  measured exponents.
- The encoding of the pixels is 2.0 whatever the version, and the pixels
  do not depend on the settings of the version active at the scan (that
  the versions of one file share its pixels, one IFD 0, is
  **[confirmed]**). Missing: a 3F re-saved after a change of Gamma or
  levels, its IFD 0 compared before and after; and a file
  whose Gamma ÷ factor is not 2. Settle: the reference TIFFs of a version
  with Gray at 110, compared with X1 Scan's rendering of the same version.
- A midtone field above 1 brightens the midtones (measured,
  2026-12-09); that such a field is a Gray under 128 is not yet shown.
  Settle: as above, the Gray of a version saved with field 1.20.
- FlexColor 4.5's midtone 1.20 for an old gamma of 2.2 (the user's note)
  comes from a base of 1.8 (2.2 / 1.8 ≈ 1.22), while the 3F's Gamma / 2
  gives 1.10. Missing: the Addendum's sentence. Settle: the Addendum, or
  FlexColor's midtone field next to a Gamma of 2.2.
- `CurrentIx` names the version FlexColor shows and renders. Missing: a
  file whose current version is not the last. Settle: a 3F re-opened in
  FlexColor, an older version chosen and saved.
- `Shadow`, `Highlight`, `Gray` are [master, R, G, B]; the master is the
  envelope of the channels (lowest shadow, highest highlight). Missing:
  FlexColor's display. Settle: a screenshot of the Histogram tool with
  per-channel values.
- For a negative, the levels are set on the inverted image, encoded with
  a gamma of 2 (value p = 255 × (1 − √T)); for a positive p = 255 × √T.
  Missing: a measurement. Settle: a negative's reference TIFF with set
  levels against its 3F's quantiles.
- The full scale of `Shadow` and `Highlight` is 255 × 64 (values up to
  16 382 seen would fit 256 × 64 as well; X1 Scan clamps at 255).
  Settle: a screenshot of the Histogram tool with a white at 16 382.
- `ApplyCC` governs `Saturation` as well as `ColorCorr` (FlexColor's
  Color Corrections preset holds both); X1 Scan takes Saturation only
  when `ApplyCC` is not false. Settle: a version with ApplyCC off and a
  Saturation, its reference TIFF.
- With `ApplyHistogram` false, the master Gray still leaves the encoding
  (Gamma ÷ f) but is not taken as Midtones; if FlexColor then encoded
  with the whole Gamma, the image is off by f. Settle: a version with
  the Histogram tool off and Gray not 128, its reference TIFF.
- `Mode`: 0 RGB, 1 RGB "+" (16-bit?), 2 and 5 grey, 4 CMYK. Settle: a
  screenshot of FlexColor's mode menu for each.
- Contrast, positive Brightness and Saturation scale in a straight line
  with their value (measured only at ±30 and 30, 2026-12-09: Contrast ±30
  ≈ X1 Scan's S at ±75–81 on 2.2 values, ±83–111 on the sRGB values X1
  Scan uses; Brightness +30 ≈ Exposure +1.2 EV; Saturation 30 ≈ +21 to
  +23; docs/format-3f.md). Missing: other values. Settle: the same
  series at ±10 and ±60.
- FlexColor's Contrast acts on values encoded close to 2.2 (its S fits
  X1 Scan's shape better there than on sRGB values). Settle: the ±10 and
  ±60 series, fitted in both encodings.
- Saturation 0 leaves the colours unchanged (the neutral version had
  Saturation 0, so its TIFF cannot tell). Settle: a neutral version at
  Saturation 15, against Saturation 0.
- The interface's "Luminosité" is the key `Brightness` (not
  `Lightness`), and `Lightness` is a separate setting not yet measured.
  Settle: a version saved with Luminosité 30, its keys read; then a
  reference TIFF with Lightness alone changed.
- A negative Brightness raises the black point (input black 0.33–0.37 at
  −30) rather than lowering the gain; X1 Scan has no setting that does
  this over such a range (Blacks clips at most 0.10). Settle: −10 and
  −60, to see how far the black moves.
- `ColorCorr` is the 6 × 6 CC correction, row by row. Settle: a
  screenshot of the CC tool next to a preset's values.
- `Rotation` 90 turns the image clockwise; `Mirror` is horizontal, before
  the rotation. Settle: the user's tests of lot 4, step B (three files
  turned 90°, 180°, 270°).
- The crop's origin is the 3F's top-left corner (sizes alone do not tell
  it from a bottom-left one). Settle: FlexColor's TIFF of a partly
  cropped version compared pixel for pixel with that region of the 3F.
- `Zoom` does not enter the crop (one version at 57 %). Settle: a
  reference TIFF of a zoomed version.
- IPTC text without a coded character set is Mac OS Roman. Settle: a 3F
  whose Signature or Caption has an accent.
- The approval level is kept outside the 3F (or was never set on these
  files). Settle: a 3F given a badge in FlexColor, then its folder and
  the file compared before and after (to be located in lot 6, user's
  note of 2026-12-09).

## Metadata (lot 3a+)

- The device fields of a TIFF export disappeared in the user's
  application after a metadata Save because the rewritten XMP packet began
  with an XML declaration, so that the application ignored the packet.
  Missing: the application named and the same file re-saved with the fix.
  Settle: the user's retest of lot 3a+ test 6.

## Film metadata (lot 2c)

- Lightroom puts the film keyword's levels, written in `dc:subject`
  since 2026-12-09, under one another as `lr:hierarchicalSubject` says;
  whether `lr:hierarchicalSubject` alone would have been enough is open:
  the user saw no keyword on an export made before the fix, whose film
  fields may not have reached the file (as for the roll below), or that
  Lightroom did not read again. Settle: `exiftool -XMP:all` on that
  export, then a new export imported into an empty catalogue.
- Lightroom and Photoshop read a TIFF's header Make / Model before its
  XMP's. Missing: the old export also lacked `tiff:Model` with a make
  alone. Settle: a TIFF whose header and XMP disagree, read in both.
- Lightroom shows `photoshop:TransmissionReference` (the roll) as the
  IPTC Job Identifier. Missing: the user saw no roll in Lightroom on an
  export made before the fix of 2026-12-09, whose fields may not have
  reached the file. Settle: a new export with a roll, imported into an
  empty catalogue, Lightroom's IPTC panel.
- A DNG export whose IFD 0 Make / Model are the camera's (since
  2026-12-09; UniqueCameraModel stays the scanner's) shows that camera in
  Lightroom and develops as before. Missing: an import. Settle: import
  one, read the Camera column and compare its rendering with an export
  without a camera.
- Lightroom ignores a sidecar `.xmp` beside a DNG (so a master's film
  fields do not show there; the help says to export). Missing: a check
  with a master and its sidecar. Settle: import a master whose sidecar
  has film fields.

## Roadmap (decisions.md, "Roadmap of the application")

- FlexColor 4.5's film profiles are calibrated for midtone 1.00 (the
  user's note). Missing: the source. Settle: the Addendum. (The gamma 2.2
  = midtone 1.20 part: section "FlexColor heritage (lot 4)".)
