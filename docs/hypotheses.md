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

- The pixels of a FlexColor 3F (IFD 0) are linear transmissions from
  before FlexColor's gradation, so that the conversion in densities applies
  to them as to a master. Missing: a real 3F read by File › Open…. Settle:
  the user's copies (colour negative, B&W negative, slide) in
  `~/X1-captures/archive-test/`, opened and compared with FlexColor's
  rendering of the same files.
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
- The provisional starting levels (0.1 / 99.9 % per channel, the density
  read as an sRGB-encoded value) give a readable positive on real
  negatives. Missing: real colour and B&W negatives. Settle: the user's
  tests of lot 3a.

## Metadata (lot 3a+)

- The device fields of a TIFF export disappeared in the user's
  application after a metadata Save because the rewritten XMP packet began
  with an XML declaration, so that the application ignored the packet.
  Missing: the application named and the same file re-saved with the fix.
  Settle: the user's retest of lot 3a+ test 6.

## Roadmap (decisions.md, "Roadmap of the application")

- FlexColor's gamma 2.2 corresponds to midtone 1.20, and FlexColor 4.5's
  film profiles are calibrated for midtone 1.00 (the user's note). Missing:
  the source, or a measurement. Settle: the same .fff rendered by
  FlexColor at gamma 2.2 and at midtone 1.20, compared.
