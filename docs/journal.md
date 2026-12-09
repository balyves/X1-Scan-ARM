# Project journal

## 2026-11-12: first contact with a real X1

Setup: Flextight X1, Intel Mac on macOS 10.14 Mojave, FlexColor 4.8.13.

1. **Enumeration**: the X1 appears in IOKit as a standard SBP-2 SCSI scanner
   (type 6), `Imacon` / `Flextight X1` / `R185`, open to SCSITaskUserClient.
2. **First commands from our own code** (`tools/x1probe`): INQUIRY,
   TEST UNIT READY and REQUEST SENSE answer correctly, cold, without
   FlexColor ever having run.
3. **Initialisation captured** (lldb): FlexColor only reads (INQUIRY, vendor
   mode pages, log page, registers). No firmware download: the X1 runs from
   flash.
4. **Our tool replays these reads**: the serial number is in vendor mode page
   0x26.
5. **Preview captured** with the scanner's responses: full sequence
   (calibration, positioning loop, SCAN, line counter, READ, stop) and wait
   rule on 0xDF.
6. **Preview decoded without FlexColor** (`tools/decode`): RGB 16-bit LE
   interleaved, flat field from the calibration lines, one-line R/B gap, 3:1
   aspect. Geometry identical to FlexColor's preview of an IT8.7/1 target.

Lesson: FlexColor's alert "Impossible de terminer votre requête à cause de ."
means another program already has the scanner open.

Next: capture a full-resolution scan; replay a preview from our own code.

## 2026-11-12: preview fixtures

Added `tests/fixtures/`: the 766 SCSI exchanges of one preview
(serial number anonymised, no image data) and the per-column white / dark
calibration levels. They will drive a simulator and a conformance test.
Correction: vendor page 0x25 is not static. Byte 21 changes over time
(0x1c / 0x1d back and forth within one preview), so it is a live reading,
probably a sensor, not a firmware date.

## 2026-11-12: X1Kit, step 1 (no user interface)

Swift package `X1Kit/`: transport (IOKit with a read-only guard, and a
simulator replaying the preview capture), protocol (commands and response
parsers), FlexColor's preview sequence, image decoding and 16-bit TIFF export.
Our preview sends the same commands as FlexColor (CDB, transfer length,
data_out, same order) and waits on 0xDF at the same points; the decoded
simulated preview matches the synthetic film. Nothing has run on a real
scanner. Decisions are in `decisions.md`.

Found while writing the sequence:
- After SCAN, FlexColor does not wait for 0xDF `00 00`: it starts reading as
  soon as it reads `00 01`.
- White and dark references are read after `F0 01 01 00 01` and
  `F0 01 00 00 01`: they differ in flag B, not C (protocol.md §8 corrected).

## 2026-11-12: application, step 2 (shell on the virtual X1)

The macOS application `X1 Scan` (`app/`): AppKit window with toolbar
(Preview, Scan disabled, Stop, Export), a floating glass tool capsule (hand,
zoom, crop rectangle without effect), the image area (fit, zoom, pan, 3:1
aspect at display only) and a palette column (Scanner, Histogram, Info,
Export) that folds into an icon bar. English and French.

The preview runs on the virtual X1 only and the image builds up line by
line. The real X1 is only read (identity, state, counters), on request, and
closed right after. Nothing has run on a real scanner.

X1Kit changes:
- `PreviewRunner.run(progress:)` reports steps, phases, page 0x20 reads and
  READ data; the command sequence is unchanged (tested).
- `IncrementalPreviewDecoder` decodes block by block, identical to the batch
  decoding (tested).
- `SimulatedX1` accepts an early `DB` after SCAN (emergency stop) and replays
  the 0xDF states captured after FlexColor's end-of-scan stop. How a real X1
  answers a `DB` sent mid-scan is not captured **[hypothesis]**: a clean stop
  on the virtual X1 proves nothing for the real scanner.
- `PreviewGeometry.pixelAspectRatio` (3, hypothesis) is the only place the
  aspect factor is set.

Open: colour space for display (linear sRGB, provisional), aspect factor,
floating palettes and workspaces (modelled only).

## 2026-11-14: roadmap and related software

Roadmap gains a read-only calibration backup step (read-only commands only,
kept outside the repository) and future ideas; a commercial Flextight
application noted as a source of feature ideas only (see decisions.md); holder identification noted
as a hypothesis in protocol.md, where we also note that the holder type used
during the captures was not recorded.

## 2026-11-14: read-only policy matches the captures byte for byte

`CommandPolicy.readOnly` now compares each CDB with the captured one: only
the MODE SENSE page and per-page length and the 0xEE address vary, within
the values seen; a test replays every captured read of the fixture.

## 2026-11-14: application step 2b

Scanner menu and Scanner Information window replace the Scanner palette;
detailed zoom (steps 6.25-1600 %, Fit, Fill, typed values, recomputed on
resize); Window menu to show and hide palettes; Settings window (language,
serial masking, appearance, background, startup zoom and source, export);
Stop red only during a preview; square-root histogram; real next export
name. Nothing sent to a scanner changed; the app still only reads the real
X1, on request.

## 2026-11-14: future ideas and candidate building blocks

README roadmap gains future ideas (linear DNG, ICC profiles, densitometer,
3F re-opening, strip batch scanning, metadata palette); decisions.md lists
candidate building blocks and their licences, to check again before use.

## 2026-11-14: colour, licences and 3F precautions

IT8.7/1 profiling stays in roadmap step 8; the future idea keeps only the
ICC profile embedded at export. decisions.md adds licence details (lcms2
core only, DNG SDK and DNG patent licence to check, output profiles never
committed) and the rules for existing 3F files.

## 2026-11-14: application step 2c

Palettes: several open beside the icon bar, drag-and-drop order, floating
panels (detach, attach); Palettes button in the toolbar group; custom
background colour; file name builder with roll, frame and counter
settings; Settings with an icon toolbar; Fit no longer computed from an
unknown view size. Two timing-sensitive session tests made robust (slower
virtual image reads in the tests). Nothing sent to a scanner changed.

To do later: make the stop tests deterministic (the virtual X1 waits for a
signal from the test instead of a 100 ms delay per image read).

## 2026-11-14: procedure for the next scanner session

`docs/test-session.md`: preparation, read-only ASFireWire test on the
development Mac, capture of a real scan on the reference Mac, what to keep
and pass on. `cap3.py` gains `X1CAP_RAW` and `X1CAP_SCAN_MB` (image data
after each SCAN limited to a contiguous start; calibration reads, CDB
byte 5 = 01, never skipped).

## 2026-11-14: application step 3, settings panel

Palettes replaced by a fixed settings panel on the right (Scanner,
Original, Main / Advanced, Output, Preview and Scan buttons), with a tool
column beside it and no window toolbar; R G B, estimated file size and
zoom in the bottom bar. Exports in RGB or grey, 16 bits (linear,
raw) or 8 bits (sRGB curve and profile, provisional), with no compression,
LZW or ZIP (with the horizontal predictor), written by our TIFF writer and
read back by ImageIO. Zoom menu applies only confirmed choices (likely
cause of the 6.25 % report); token buttons insert at the caret.

## 2026-11-14: film holders

Holder menu fed by a data file of the 21 holders of Hasselblad's
compatibility table (reference, format, opening, frames; data only) and by
custom holders, managed in Settings > Holders. protocol.md: the X1 might
report the reference of the inserted holder (a commercial Flextight
application shows "6×7 [50200420]") **[hypothesis]**, to check at the next session by noting the
reference of the holder used.

## 2026-11-14: step 3 fixes after testing

Scanner section removed from the panel (source in Settings > Scanner);
explanation under the buttons when Preview is unavailable on the real X1;
all panel sections open at first launch. The panel could not be widened:
its holding priority (750) was above the divider drag, and the width code
expected two subviews where macOS 26 also counts the divider; now 260-640
pt, restored after the first layout. Zoom shows "—" without an image and
Fit applies when the preview arrives; no R G B without an image.

## 2026-11-16: step 4, captured preview on the real X1 (code only)

FlexColor's captured preview can be replayed on the real X1, behind a
hidden setting, a confirmation before every run, and a guard that lets
through only the captured sequence, byte for byte, built from the capture
itself. Every command and response is logged in cap3.py's format. Not run
on the scanner yet. Found in the capture: FlexColor reads image lines
before the line counter announces them; the run follows it, with a 30 s
READ timeout (pending the user's approval). Usage counters observed (counters 1 and 6 ≈ minutes of
operation, counter 3 = scans) **[hypothesis]**. Name of the commercial
Flextight application removed from the documents (history unchanged).

## 2026-11-16: CI back to green; step 4 adjustments

The CI's app job had failed since 2026-11-14 (runs X1Kit #5-#7): the stop
tests depended on timing, and on GitHub's slower runners the preview passed
SCAN, or ended, before the stop arrived. The virtual X1 can now be paused at
a chosen command until the test lets it go on: the stop tests are
deterministic (the "to do later" of 2026-11-14). IOKit timeouts and other
delivery failures are now reported as such (SCSI service response), not
read as a scanner status (0x02 would have read as CHECK CONDITION). The user
approved the 30 s READ timeout (10 s for other commands). Scanner
menu: Read Identity and the source items removed (Scanner Information and
Settings > Scanner have them). The capture of 2026-11-12 used the 6×7
holder, reference 50200403.

## 2026-11-16: first preview on the real X1 (13:14)

Development Mac, ASFireWire 0.6.0, IT8.7/1 in the 6×7 holder (50200403).
The run stopped at step 38, the first page 0x20 read after `CF 00 01 80`:
position 8 203 against 6 155 in the capture. Nothing moved; the X1 was
restarted. The user's analysis: that read shows the state left by earlier
use, not a measurement. After power-on page 0x20 holds 2 048 × 3 (bytes
19-24), 8 203 and 0 lines; the capture, made after several previews, had
1 936 / 1 846 / 1 891, 6 155 and 824 (protocol.md §5). The position
tolerance now applies only after a window that requests a position.

## 2026-11-16: the sequence right after power-on

Three more tests on the real X1 (13:27, 13:29, 13:31). The first two still
ran the previous build and stopped at the first page 0x20 read again. The
third ran the new build, went past it and stopped at a wait on 0xDF: `08
07` after the first `F0`, a state the runner did not know. Nothing was sent
after either stop.

The user then captured FlexColor right after power-on (cold lamp, 6×7
holder 50200403): 821 commands, all status 0x00. The sequence differs from
the warm one: a page 0x28 read before the session start, other calibration
windows (ratio 16 000 000; first noted as 62 500, read one byte off), more `F0`, and the busy states `08 02`, `08 03`,
`08 06`, `08 07`. From the preview-width calibration on it is the same.
The two sequences already differ before the first page 0x20 read, so the
choice between them cannot be made there: the user chose to send only the
cold sequence for now, behind a check of the power-on values (2 048 × 3).

To do later: a warm capture right after a cold one, without switching the
X1 off, to see what triggers the page 0x28 read.

Holder timing in the cold capture (user, 2026-11-16): inserted after
FlexColor was opened, just before the preview, which matches the 0xD3
activity between the initialisation and the session start. Test-session E3
now inserts it at the same point (after Read Identity, just before the
preview). The confirmation of a real preview gets a fourth check: the X1
was switched off and on since the last real preview.

## 2026-11-16: first complete preview on the real X1 (15:14)

Development Mac, macOS 26 Tahoe, ASFireWire 0.6.0, the sequence right
after power-on (test-session part E). **Success**
**[confirmed]**:

- the 208 commands outside polling were identical, byte for byte, to
  FlexColor's capture right after power-on (`flexcolor-froid.txt`);
- 380 statuses, all 0x00;
- 0xDF states `08 01`, `08 02`, `08 03`, `08 06`, `08 07`, `08 40`, then
  `00 00` (all already listed in protocol.md §7);
- it ended with `DB` and `CF 00 02 80`;
- the decoded image is correct. Mean white reference about 54 148 /
  52 342 / 44 168 (R/G/B), dark about 314 / 288 / 305.

This is the first complete preview driven by our own code: roadmap step 6
("Preview driven by our own code") is done. It also means the large READs
(47 952, 120 240 and 240 480 bytes) went through ASFireWire. The run log stays outside the
repository.

Also observed today (once): after the FireWire cable was moved from one Mac
to the other, the X1 was detected only once it had been switched off and on
again. Test-session now asks for it wherever the cable changes Mac.

## 2026-11-17: what makes FlexColor choose the cold or the warm sequence

Two more FlexColor captures by the user (logs outside the repository): A,
the X1 just switched on, two previews in one FlexColor session; B,
FlexColor restarted with the X1 still warm, one preview. Analysed against
the two fixtures (protocol.md §11):

- The warm and cold sequences are identical up to the first page 0x20 read
  after the session start, apart from the page 0x28 read, and diverge right
  after it; that read shows the power-on values before both cold runs and
  values left by earlier use before the warm ones. **[confirmed]** It is the
  only response that separates cold from warm runs in all five sessions
  (the 0xD3 activity also comes before a warm one). FlexColor choosing from
  it is a **[hypothesis]**.
- Page 0x28 was not read this time: the cold run A1 is the cold fixture
  without it. **[confirmed]** It is not what selects the sequence.
- B is command for command the warm fixture of 2026-11-12; it becomes a
  second warm fixture, `preview-sequence-warm-2.json`. **[confirmed]**
- A second preview in the same FlexColor session is a third, shorter
  sequence, with a window and a READ found in neither fixture (calibration
  partly reused **[hypothesis]**).
- Measured positions differ between captures by 128 (B) and 192 (A1). With
  the tolerance of 100 our runner would have stopped A1 (checked reads) but
  not B (the difference is on the unchecked read). A1 is the cold sequence,
  the one sent to the real X1: the threshold has to be decided again
  (decisions.md).

## 2026-11-17: first scans captured (1 000, 2 000, 3 200 ppi)

Three FlexColor runs by the user, each a preview then a scan of a small
frame, plus FlexColor's 16-bit TIFF of each scan (all outside the
repository). Fixtures `scan-sequence-1000ppi.json`, `-2000ppi`,
`-3200ppi`; new decoder `tools/decode/decode_scan.py`. Details in
protocol.md §9, §10 and §12. **[confirmed]** unless noted:

- SET WINDOW offset 10 = resolution × 50 000 / 3 at 1 000, 2 000 and
  3 200 ppi (that the preview is 160 ppi is a **[hypothesis]**).
- Lines have 24 more pixels than asked (8 at 1 000 ppi, binning 3), at
  the start of the line, dark in the image.
- A scan reads its own white and dark at full width (50 + 180 lines), then
  a 400-line step after `1b 00 08 06 01 00`. Those 400 lines are not dark:
  one place of the film, at the middle of the frame along the drum, read
  over and over, with a sharpness peak in the middle: a focus sweep
  (**[hypothesis]**, strongly supported). The order of the two steps
  changes between captures. 0xDF shows a new state, `00 06`, before that
  step's reads.
- The image follows `1b 00 00 01 01 00`: 41 one-line priming reads (15 at
  1 000 ppi) = 2 × the R/B gap (20, or 7) + 1, then 20-line blocks.
- FlexColor reads exactly floor(TIFF lines × 5/3) image lines. Decoded,
  realigned and resampled by 3/5, our image matches FlexColor's TIFF
  (correlation of log values 0.997-0.999 at 2 000 and 3 200 ppi). The
  "about 1.7" factor is 5/3.
- MODE SENSE page 0x24 (32 bytes) appears, once per scan; not in the
  read-only policy.
- No cold session in these runs; all six sessions are warm and follow the
  page 0x20 rule. No page 0x28.
- A scan cannot be a pure replay of a capture: its windows carry the frame
  and a position measured during the same session.


## 2026-11-17: scan decoding in Swift, scans on the virtual X1 (step 1)

First step of the plan for real scans (decided today, docs/decisions.md
to follow with step 2): everything on the virtual X1, nothing sent to the
real scanner.

- `X1Image/ScanDecoding.swift`: the steps of `tools/decode/decode_scan.py`
  (margin, flat field from the full-width calibration, R/B gap from the
  priming lines, 5/3 → 1 resampling). On the three real scans of
  2026-11-17 it gives the same linear values as the Python decoder (largest
  difference below 1e-4 on every pixel, once Python's clip at 1e-4 is
  applied; optional test `sameResultAsThePythonDecoderOnARealScan`, fed by
  `decode_scan.py --export`, run locally with the captures, which stay
  outside the repository).
- The simulator now serves scans: synthetic per-column white and dark,
  dark margin pixels, the line gap of each SCAN taken from the capture's
  priming lines. A test replays each scan fixture and checks the decoded
  image against the synthetic film.
- Still open before a real scan (step 2): the position tolerance (192 or
  256; largest difference seen on a checked read: 192), page 0x24 in the
  read-only policy, 0xDF `00 06` only during a scan, and the single
  substitution of the measured position in the 400-line window.

## 2026-11-17: real preview, cold or warm chosen by page 0x20 (step 2, part 1)

User's decisions of the day, in docs/decisions.md ("Real X1: cold or warm
sequence"). Nothing was sent to the real X1.

- The runner sends the part common to both captured previews, reads page
  0x20 and goes on with the cold sequence (power-on values) or the warm one
  (values left by earlier use); anything else stops there, before any
  window, mode, exposure or READ (only reads, D2 and the session start
  come before it).
  The cold sequence no longer reads page 0x28.
- The guard follows either capture; where they differ, the first command
  decides.
- Position tolerance 256 (largest difference seen on a checked read: 192).
  The run's log notes the chosen sequence and every position that differs
  from the capture.
- Page 0x24 (32 bytes) joins the read-only list.
- The "switched off and on" box is asked only after a real preview that did
  not complete.
- `CaptureLog` now writes `-- 0 octets` for commands without data, like
  cap3.py: the converter could not read our own logs without it.
- Option A (user's decision, after the review): the warm sequence's page
  0x20 read before the window with target 25 000 is always checked
  (tolerance 256). In the 2 000 ppi run's preview it gave 24 523 and
  FlexColor skipped that window; we stop there instead. Why 24 523: a state
  left by an earlier session is the **[hypothesis]** (that preview was the
  first session of its FlexColor run), to check at the next capture
  session.

## 2026-11-17: the 2 000 ppi scan on the simulator (step 2, part 2)

- `ScanScript.flexColor4813Scan2000ppi`: FlexColor's scan session of the
  2 000 ppi capture, command for command, with its 0xDF waits (including
  the windows, after which FlexColor polled 0xDF too), `00 06` after
  `1b 00 08 06 01 00`.
- The runner fills the window of the 400-line step with the position read
  just before, within the tolerance; the scan guard accepts that one
  difference only (docs/decisions.md, "Real X1: scan"; CLAUDE.md rule 4).
- On the simulator, the run goes through the guard and the decoded image
  is 609 × 614 pixels, FlexColor's size for that scan. Nothing was sent to
  the real X1; the app does not run scans yet.
- After the substituted window, page 0x20 reads are compared with the
  position sent, not the captured one (user's decision). In the captures
  the position after that window stays constant: at the target at 2 000
  and 3 200 ppi, 83 below it at 1 000 ppi (8 081 sent, 7 998 read).

## 2026-11-17: scan in the app, on the virtual X1 (step 2, part 3)

Interface validated by the user before it was written (docs/decisions.md,
"Real X1: scan", "In the app"). On the virtual X1 the Scan button replays
FlexColor's 2 000 ppi scan session, decodes it (609 × 614 px) and saves a
16-bit TIFF at 2 000 ppi in the export folder. On the real X1 it is behind
`EnableRealScan`, a complete real preview and a two-box confirmation;
tested only against the simulator behind the scan guard. Phases come from
the commands sent ("Focusing" for the 400-line step, a **[hypothesis]**).
The run log is now closed after the end of the session, so that it can
note the file saved. Nothing was sent to the real X1.


## 2026-11-18: 0xDF `08 00` after the final DB of a real preview

First real preview of the day: the cold sequence was chosen by the first
page 0x20 read, the position differences were -64 (within 256) and the
image was complete. Right after the final `DB`, 0xDF answered `08 00`, a
state never seen before (FlexColor's captures show `08 01`, then `00 00`).
The runner stopped at that step (step 205), sent its emergency `DB`, and
the X1 answered `08 01`, then `00 00`. The state is **[confirmed]**
(observed once); that it ends by itself without the second `DB` is a
**[hypothesis]**.

Fix (user's decision): `08 00` is accepted as busy only during the wait
that follows the final `DB` of the preview or of the scan, and the wait
after the emergency `DB`. Anywhere else, including after the scan's
middle `DB`, it still stops the run (`ScannerState.isBusyAfterStop`,
`StateAfterStopTests`; protocol.md §7, decisions.md "Waits on 0xDF").

## 2026-11-18: 0xDF states of the scan captures

Before the first real scan, every 0xDF state of the three scan captures
was listed with the wait where it appears. `ObservedStatesTests` walks the
warm previews (five captures), the cold preview and the 2 000 ppi scan
session against the scripts; the 1 000 and 3 200 ppi scan sessions, which
have no script, were checked by hand, listing their states.
The 2 000 ppi scan session itself shows only states already accepted.
Two states are outside the global list, both **[confirmed]**:

- `08 80`, after `08 01` and for a long time (69 and 96 reads), then
  `08 40`, `00 00`: after the first `f0 00 01 01 01 01` of the warm
  preview before the 2 000 ppi scan (seq 325), and after the
  `f0 00 01 01 01 01` of the 3 200 ppi scan session (seq 809).
- `08 04`, once: 1 000 ppi scan session, seq 803, a step without
  equivalent in the 2 000 ppi scan.

User's decision: accept a state only in the waits where a capture shows
it. `08 80` is accepted in the warm preview's wait after its first
`f0 00 01 01 01 01` only; not in the cold preview, and not in the
2 000 ppi scan (at that step only the 3 200 ppi capture shows it). `08 04` is
accepted nowhere. The warm previews before the scans, the cold preview
and the 2 000 ppi scan session are now walked against the scripts in the
tests: every state they show is accepted at its step.

## 2026-11-18: second stop on 0xDF `08 00`, in the middle of the cold preview

A second real cold preview stopped at step 81, in the wait after the
first `f0 00 01 01 01 01`: `08 07`, `08 03`, `08 01` ×6, then `08 00`
(before SCAN, so no emergency `DB`). Second observation of `08 00` that
day **[confirmed]**; FlexColor's captures never show it.

User's hypothesis, noted as **[hypothesis]**: `08` = busy, the second
byte = the activity in progress, and `08 00` a short transition between
two activities that FlexColor, polling more slowly, never caught.

User's decision: in every 0xDF wait, preview and scan, `08 00` is
accepted as busy when it follows an `08 xx` state accepted in that wait
(`ScannerState.isTransientAfter`, `TransientStateTests`). Not after
another `08 00`: two in a row were never seen, and after SCAN that would
delay the emergency `DB` by up to 120 s. Only 0xDF
reads, same time limit; `08 80` (scan) and `08 04` stay refused. Our
polling interval: 100 ms pause after each read, at most 120 s per wait.

## 2026-11-18: first real scan, stopped at the references

Cold preview complete (`08 00` accepted). The scan then went through
calibration and the 400-line step: measured position 16 843, 192 above
the captured 16 651, substituted within the tolerance. It stopped at
step 458, during the white and black references (8 016-pixel reads):
"line counter went back from 11 to 10". In the 2 000 ppi capture the
counter read 11 (0x0b) at both reads of that phase; here 11, then 10
**[confirmed]**.

The runner checked the counter after any SCAN-type command, including
the focus sweep `1b 00 08 06 01 00`. In all the captures the counter
only goes up between the image SCAN `1b 00 00 01 01 00` and the next
`DB` (9 image phases checked). User's decision: check it in that phase
only, preview and scan; elsewhere, not at all (nothing we send depends
on it). Its meaning outside the image phase is a **[hypothesis]**
(`LineCounterTests`, protocol.md §5).

## 2026-11-18: first real scan, complete

At 08:39 X1 Scan ran FlexColor's captured 2 000 ppi scan on the real X1,
on macOS 26 Tahoe, after a complete cold preview: 746 exchanges, no error
status. The focus step measured 16 779, 128 above the captured 16 651,
and that position was substituted (within the tolerance of 256). The
TIFF is 609 × 614 pixels, RGB 16-bit, 2 000 ppi, and the image is
correct (checked outside the app) **[confirmed]**.

Three corrections that morning, each after a stopped run (entries
above): 0xDF `08 00` accepted after a final or emergency `DB`; `08 00`
accepted in every wait right after an accepted `08 xx`; page 0x20's line
counter checked in the image phase only.

One display bug: the app showed the scan stretched vertically, with the
preview's pixel aspect ratio of 3. Scans are now shown with square
pixels (`Viewport.setImage(width:height:pixelAspectRatio:)`). The hidden
settings `EnableRealPreview` and `EnableRealScan` were turned off
afterwards (test-session.md F4).

## 2026-11-18: FlexColor captures: two scans in a row, warm previews, holders

Captures on the Mojave Mac with FlexColor 4.8.13 (fixtures in
`tests/fixtures/`, README there; details in protocol.md §11-§13):

- **F**: X1 switched on just before, a cold preview, then two 2 000 ppi
  scans of the same frame with no preview between them. FlexColor does
  everything again for each scan **[confirmed]**; the second scan session
  differs only by one `F0` less, one page 0x20 read more, the target
  position of the 400-line window (16 907, then 16 971) and offsets 54 / 58 after the 400-line
  step: 750, then 450 below the base, hence +300 in the image window.
  Page 0x24 is identical in every scan; all corrections are multiples of
  50, consistent with a focus sweep of 400 steps of 50 from base + 10 000
  and FlexColor keeping the sharpest line **[hypothesis]**. The cold
  preview read 25 675 after `F0 00 00 01 01 01` and sent the window with
  target 25 000, which the cold capture of 2026-11-16 did not: in every
  capture that window follows a position above 25 000 **[confirmed]**,
  so FlexColor seems to send it only then **[hypothesis]**.
- **G1-G3**: three warm previews, FlexColor restarted before each:
  commands identical to the warm capture; 25 931, 25 995, 25 931 before
  the window with target 25 000. The 24 523 case did not come back. G3
  also shows 0xDF `08 00` for the first time in a FlexColor capture:
  `08 01` ×8, `08 00`, `08 40`, `00 00` after the first
  `f0 00 01 01 01 01`; FlexColor kept polling **[confirmed]**. Our runner
  accepts that sequence (`08 00` right after an accepted `08 xx`).
- **H**: eight previews, one per holder, Format menu never touched.
  FlexColor reads one CCD line at the holder's leading edge: a code of
  bright bars at a regular pitch, different for each of the seven
  holders **[confirmed]**; every other non-image response is the same
  whatever the holder, so FlexColor decodes the code itself
  **[hypothesis]**, strongly supported. For holders with two formats or two
  frames it adds two low-resolution passes (`1b 00 01 01 01 00`). The
  preview resolution depends on the holder (102 to 265 ppi), apparently
  to fit the opening in a fixed preview size **[hypothesis]**. In the
  wait after `f0 00 01 01 01 01` some of these previews also show 0xDF
  `08 04` and `08 05`, briefly, between other busy states **[confirmed]**;
  our runner would refuse them, which is safe: on the real X1 we only
  send the 6×7 sequences.

Nothing was sent to the real X1.

## 2026-11-18: holder code decoder

`X1Image.HolderCode` decodes the holder code from one line of raw pixels:
bright runs (runs much shorter than the typical bar ignored), pitch from
the span of slots 0-16, slots rounded to the pitch, one bar per slot;
the frame slots (0-3, 5, 6, 16 bright, 4 dark) must be there, and the code
is the set of bright slots 7-15. It gives the seven codes of the holder
previews and nothing for a line without the holder edge
(`HolderCodeTests`, on the seven code lines kept in
`tests/fixtures/holders/holder-code-lines.json` with the user's
agreement). Not used by the app yet; nothing was sent to the X1.

## 2026-11-18: one cold sequence only

The two cold FlexColor captures diverge at the first window after the
first page 0x20 read (ratio 16 000 000 and offsets 54 / 58 = 354 583 /
576 354 on 2026-11-16; 32 000 000 and 454 612 / 856 631 on 2026-11-18),
before the read that gave 14 219 and 25 675. With the windows of
2026-11-16, which our cold sequence sends, that read gave 14 027 to
14 219 in every capture and real preview (14 219 on 2026-11-16, 14 027 and
14 155 on 2026-11-18). The earlier note that our sequence "would stop" on
a run like the second capture was wrong: that case came from FlexColor's
own windows. User's decision: keep only the cold sequence of 2026-11-16
(protocol.md §12, decisions.md). The exception for the seven holder code
lines is now in CLAUDE.md rule 2 and the reviewer's instructions;
test-session.md part G lists the next capture session.

## 2026-11-18: guided capture session, timestamps in cap3.py

`tools/capture/guided-session.sh` guides the capture session of
test-session.md part G on the reference Mac (bash 3.2, nothing to
install): one lldb run of FlexColor with `cap3.py` per capture, named,
ended when FlexColor is quit; each step shown, timed in
`essai-notes.txt`, with screenshots (whole screen and every FlexColor
window); `--from N`
to resume. It never talks to the X1. Tested here in its dry-run mode
only (no FlexColor, no lldb): the 22 steps, resumes at steps 8, "08" and
"010", invalid options, end of input. Not yet run with lldb on Mojave:
`lldb --batch`, Ctrl-C (lldb in its own process group) and the window
list for the screenshots are to be checked there.

`cap3.py` now ends each CDB line with `  t=HH:MM:SS.mmm`.
`cap3_to_fixture.py` keeps it as `time`, and accepts more than 9 999
commands (a 5-digit counter, which the 4-digit pattern did not match);
both decoders ignore it. Checked on a capture rewritten with timestamps
and numbers past 9 999: same fixture and same decoder input as before.

## 2026-11-18: guided session (part G): window rules, holder previews

The guided script ran on the reference Mac for steps 1-22 (X1 on,
FlexColor launched by the guide under lldb for each capture; X1 off and on
for step 22), with no error or stop. Captures stay outside the repository;
`tests/fixtures/scan-windows-2026-11-18.json` keeps their windows, page
0x20 positions and motion/mode commands only. Deviations from the plan,
from the windows and FlexColor's TIFFs: step 6 was scanned at 3 000 ppi
(not 2 500); step 12 kept a 1.0 × 1.0 cm frame (not 3.0 × 1.0); step 17
was first made with the 24×36×4 by mistake, then again (`--from 17`) with
the 24×36.

Findings (protocol.md §9 "Window rules", §12, §13), checked by
`ScanWindowRulesTests` on the 15 scans:

- Image window: ratio = resolution × holder factor × 50 000 / 3 (factor
  1, 0.977, 1.0245, 0.8855 for the 6×7, 24×36×4, 24×36, 4×5); binning =
  min(4, ⌊*M* ÷ resolution⌋), *M* per holder (3 200 for the 6×7, 6 300 and
  2 040 for the 35 mm strips and the 4×5 are hypotheses; the scans only
  bound them); width = TIFF width; lines = ⌊TIFF height × 5/3⌋ + 2 × gap +
  2 with a gap of round(20 ÷ binning). [confirmed] on these scans.
- 6×7: offset 14 and offset 18 put the same frame at the same place at
  every resolution (CCD pixel 3 996 fixed on the film; offset 18 in lines
  of ratio ÷ 10 000 per inch), matching where FlexColor drew the frame on
  its preview. Offsets 54 / 58 before the focus step follow the optical
  resolution (resolution × binning) by a thin-lens-like model, within 1 on
  six values. [hypothesis] as general rules.
- The focus step and its correction behave as described before (base +
  10 000, then a multiple of 50 on both). Offset 62 of the focus window is
  probably 32 bits (byte 64 set in three windows: up to 97 134) and depends
  on the frame by a rule not found: a calculator cannot produce it yet
  (found later the same day: see the next entry).
- The references come before the focus step when the optical resolution
  is 3 000 or more, after it otherwise (20 scans).
- The first session of a FlexColor run starts with the ratio and optics
  of the holder used last (warm), other values after a cold-type start;
  it also reads the holder code, at full CCD width: the earlier note that
  the first preview has no code was wrong. New code: 6×7 = 14, 15. Each
  holder's preview window is the same as in the morning.

holders.json now gives the openings in inches as Hasselblad's holder sheet
(v4, 2019; facts only, sheet not in the repository) writes them, the
maker, the patent printed on Hasselblad holders (US 6,081,352) and the
code read for the eight formats captured; Settings > Holders and the
guide show mm and inches. User's decisions: the labels follow the sheet's
titles (50200407 and 50200410, where the sheet contradicts itself, keep
the title with a `note`), and the 6×7 code line (essai-K, full CCD width)
is the eighth code line kept in the repository (CLAUDE.md rule 2,
decisions.md); `HolderCodeTests` decodes it as 14, 15.

## 2026-11-18: offset 62 of the focus window; application icon

Offset 62 of the 400-line window does not seem to come from the
preview's content [hypothesis]: none of the measures tried on the
flat-fielded preview inside each frame (mean, density, contrast,
gradients, raw maximum) follows it (|r| ≤ 0.6 on the twelve 6×7 scans, seven distinct frames).
It follows the frame's position along the drum: 15 500 + 28 800 × the
middle of the frame's image lines in inches (offset 18 and offset 26
without the priming lines, divided by ratio ÷ 10 000), within 21 on the
20 scans of 2026-11-17 and -18 (four holders). [confirmed] on those
values; that it is the drum position of the focus line, 28 800 per inch
from 15 500 at line 0, is a [hypothesis], strongly supported. The exact
rounding is not known (protocol.md §9). `ScanWindowRulesTests` checks it
on the 15 scans of the afternoon.

The application has an icon: a design of the icon's copyright holder
(not under the MIT licence: `LICENSE-ICON`), split into
two SVG layers and assembled as an Icon Composer document
(`app/X1Scan/Icon/AppIcon.icon`); rendered with `ictool` in the light,
dark and tinted appearances at 1024, 128, 32 and 16 px, and shown by the
Finder. The fixtures the app does not read (holder previews and code
lines, warm-3 to -5, two scans in a row, the window fixture) are no longer
copied into the app bundle. The About panel shows both licences, copied
into the app; the copyright line is in English and French. The CI pins
Xcode 26.5 and checks the icon and the licences in the built app.

## 2026-11-18: standard MIT LICENSE; icon option D

With a line excluding the icon, GitHub no longer recognised `LICENSE` as
MIT ("Other", `NOASSERTION`). `LICENSE` is the standard MIT text again;
the exclusion stays in `LICENSE-ICON`, the README's licence section and
the About panel (CLAUDE.md rule 3, decisions.md).

The user chose option D of the icon among four renders (kept outside the
repository): the blue gradient also in the dark appearance, and a
14-unit stroke on the "X1" for the 16 and 32 px sizes.

## 2026-11-18: LICENSE copyright line

GitHub recognises `LICENSE` as MIT again after the standard text was put
back. Its copyright line now names the same holder as the About panel
(user's decision), instead of the project's author "and the X1-Scan-ARM
contributors"; every commit so far is by the user's account. The rest of
the MIT text is unchanged. CLAUDE.md rules 2 and 3, the reviewer's
instructions and decisions.md allow the holder's name in `LICENSE` on
that line only.
The About panel's copyright line follows: "© 2026 <holder>. Code: MIT
licence; icon not under the MIT licence" (and in French).

## 2026-11-19: part H planned (offset 62)

docs/test-session.md part H and the guide (`--part H`, steps 23-32): one
FlexColor run, 6×7 holder: one 0.50 × 0.50 cm frame left untouched at
2 000, 600 and 3 200 ppi (does offset 62 follow the frame or the rounded
window lines?), then moved by FlexColor's smallest steps and given two
other heights, to find the rounding behind the −6 to +21 residuals of
offset 62. Its unit is probably 1/28 800 inch (about 0.88 µm) [hypothesis]. Not
run yet.

## 2026-11-19: original calibration; parts I and J; holder decision

Tomorrow (2026-11-20) another program recalibrates the X1 and writes the
new calibration into the scanner. **Every capture and real run up to
2026-11-19 inclusive was made with the X1's original calibration.** Parts
H and I are to be captured today, still with it.

docs/test-session.md part I and the guide (`--part I`, steps 33-41): the
first preview of each holder whose run starts like our warm sequence (a
run after a 6×7-type holder), the 6×6 and 6×6×2 again with another
original. Part J: the check after the recalibration (reads only, then
FlexColor captures, then a comparison, and only then X1 Scan on the real
X1).

User's decision for the real X1: a holder other than the 6×7, detected
from the code line our sequences already read, stops the run right after
that read with a clear message (decisions.md, "Holder detection"; not
implemented yet).

`InfoPlist.xcstrings`: the bundle names Xcode extracted (CFBundleName,
CFBundleDisplayName) are kept, with the French value "X1 Scan".

## 2026-11-19: parts H and I captured (original calibration)

Both done with the guide, 08:21-09:12, the last captures with the X1's
original calibration (protocol.md §9, §12, §13; `scan-windows-2026-11-19.json`):

- Part H: FlexColor's zoom was at 160 %, so it scanned at PPP × 1.6
  (3 200 and 960 ppi). The untouched frame gave 59 542 at 3 200 ppi (twice)
  and 59 515 at 960 ppi: offset 62 follows the window at each resolution,
  but no formula of the window's values alone is exact (best within about
  ±10 units, 0.01 mm). FlexColor probably uses its own frame coordinates
  [hypothesis]. The lens model of offsets 54 / 58 matched a seventh,
  unfitted value (O = 2 880) within 1. Four of the eight scans skipped the
  calibration and references (rule unknown). A scan cancelled during the
  400-line step shows how FlexColor stops there: no more reads, 0xDF
  polled until `00 00`, then `DB` and `CF 00 02 80`. The heights typed at
  steps 30 and 31 were not taken; the step of that field is not known.
- Part I: the nine codes match the table; for the 6×7, 6×9, 6×6 / 6×4.5,
  6×6×2, 4×5, 24×36×6 and 24×36 runs, the commands up to the code read
  are those of our warm sequence; the 6×7 run is `preview-sequence.json`
  itself, and the 6×6 / 6×4.5 and 6×6×2 runs repeat 2026-11-18 to the end,
  low-resolution passes included, with another original. Every holder read
  now has a warm first preview starting like ours. The references typed
  were not the numbers: the guide's question is clearer now.

The guide now says that the 24×36 / 36×24 holder (50200401) has two
openings, one horizontal and one vertical (holders.json still lists one
24 × 35 mm opening: to be corrected after the user's answer), and asks to check FlexColor's
zoom at 100 % in part H. README roadmap: moving the crop frame with the
keyboard (arrows one step, Shift + arrows ten), with VoiceOver.

## 2026-11-19: two openings for the 24×36 / 36×24 holder

User's decision: `holders.json` gives the 24×36 / 36×24 holder (50200401)
its two openings, one vertical (24 × 35 mm, 0.94″ × 1.38″) and one
horizontal (35 × 24 mm, 1.38″ × 0.94″), as the holder sheet; Settings >
Holders shows both.

## 2026-11-19: part K planned (offset 62, zoom 100 %)

docs/test-session.md part K and the guide (`--part K`, steps 42-50,
essai-N): FlexColor's zoom at 100 %, one 0.50 × 0.50 cm frame untouched
at 3 200, 2 000, 1 000 and 600 ppi, then moved twice by one preview pixel
at 3 200 ppi and read again at 600 ppi. Part H could not tell whether
offset 62 follows FlexColor's own frame coordinates or the window's
lines (zoom 160 %, two resolutions). To be captured before the
recalibration of 2026-11-20 if possible.

## 2026-11-19: real scan stopped at 16 971; focus position range widened

A real scan (X1 Scan, 2 000 ppi, log x1scan-scan-121232, outside the
repository) stopped before the window of the 400-line step: position read
16 971, the rule then accepted 16 651 ± 256. FlexColor itself had measured
16 907 and 16 971 there (essai-F, 2026-11-18), and our real scans 16 843
and 16 779 (2026-11-18). The rule came from the capture of 2026-11-17
alone. User's decision: accept 16 651, 16 907 and 16 971
(`scan-sequence-2000ppi*.json`) ± 256: 16 395 to 17 227
(`ScanScript.focusPositionRange`); the value sent is that position,
so it is bounded the same way; the check after the window is unchanged
(± 256 around the position sent). The guard accepts the same range.
Tested on the simulator with 16 971 (and 16 395, 17 227; 16 394 and
17 228 refused). CLAUDE.md rule 4 and decisions.md updated. Not tried on
the real X1 yet.

Positions read before that window in the captures, for reference: at
2 000 ppi, 16 651 (2026-11-17), 16 907 and 16 971 (essai-F); in part G
(essai-I, other frames) 16 843 five times, 16 907, and 16 331 for the
1.0 × 3.0 cm frame; other resolutions and holders: 4 907, 6 155 (twice),
7 691, 7 831, 8 081 (twice), 12 145, 24 203, 24 971 (in three captures:
the 3 200 ppi scan of 2026-11-17, essai-I, essai-L).

## 2026-11-19: part K captured (offset 62, zoom 100 %)

Done with the guide, 11:04-11:29, the last capture with the original
calibration. One frame left untouched gives offset 62 = 59 713 at 3 200,
2 000 and 1 000 ppi [confirmed], where the windows would have made them
differ by about 4: not the window's lines [confirmed], FlexColor's own
frame coordinates [hypothesis, strongly supported]. At 600 ppi it is 48
less (one 600 ppi output pixel; an output grid [hypothesis]), and the
moved frame 63 less, which that does not explain. From the window's values
alone the formula stays within −6 to +24 on all 37 focus windows: no
byte-for-byte formula. A tolerance limited to that field is proposed for
the user's decision (decisions.md). `ScanWindowRulesTests` now covers 31
scans; the lens model of offsets 54 / 58 holds for part K too.

## 2026-11-19: decision on offset 62

User's decision (decisions.md, "Offset 62 of the 400-line window"): a
future window calculator takes offset 62 from its own window (option A,
recomputable by the guard); 32 units are the validation criterion on
captured frames, at 600 ppi and above; no free frame below 600 ppi.

## 2026-11-19: InfoPlist.xcstrings, Xcode's form

Contrary to the entry above (the bundle names kept with
`extractionState: extracted_with_value` so that Xcode would leave the
file alone), Xcode removed that field from both names and the final
newline; values and translations are unchanged. The file is committed in
that form.

Reference scans made before the recalibration (IT8 target, outside the
repository, kept for docs/test-session.md part J): with FlexColor at
2 000 ppi (neutral settings twice, default settings once, FlexColor's
default frame), and with X1 Scan (twice a preview then the replayed scan
of the capture of 2026-11-17; one preview TIFF and two scan TIFFs kept).

## 2026-11-19: working rules

User's rules, now in CLAUDE.md: reports in a fixed form (decisions
waiting first, then the state, then a short detail; no wide tables);
documentation, journal and fixtures are pushed after one x1-reviewer pass
with no blocking item, while code that talks to the scanner still needs
the user's approval before push; one review pass for documentation, at
most two for that code; `docs/hypotheses.md` lists the open hypotheses
(first version); x1-reviewer plays devil's advocate on every new
[confirmed] conclusion.

## 2026-11-19: part K added to the post-recalibration check

docs/test-session.md J2 now runs part K again after the previews
(essai-N2, zoom 100 %), and J3 compares its windows with essai-N of
`scan-windows-2026-11-19.json`: offsets 54 / 58 and the focus positions
decide J4; offset 62 is noted only. The guide still writes `essai-N`
(its name is fixed in `guided-session.sh`); essai-N2 is the analysis name.

## 2026-11-19: window calculator, simulator only

`X1Geometry.ScanWindowCalculator` (docs/decisions.md, "Window
calculator"): 6×7, 600-3 200 ppi, constants in one set
"origine-2026-11-19". Family 1 (round trip, consistency only): offset 54
1 too high at O = 2 000, 2 880, 3 000. Family 2 (prediction across
resolutions): offset 14 up to 5 pixels, 18 and 22 by 1, and offset 62
43 to 53 units above FlexColor's at 600 ppi, beyond the 32 accepted. A
validation on the real X1 (target, frame asked against frame obtained)
is needed before any real use, after CLAUDE.md rule 4 is changed.
Open for the user: offset 14 in prediction, and whether 600 ppi stays
allowed given offset 62 there.

## 2026-11-19: window calculator v1, step 1 (library, simulator only)

User's decisions (docs/decisions.md, "Window calculator v1"): 6×7 only;
menu 1 000, 1 500, 2 000, 3 000, 3 200 ppi (600 left out: offset 62 there
43 to 53 units above FlexColor's in prediction; the 32 units stay the
criterion); focus by our own measure on the 400 lines plus a manual
correction in lines, the result always one of the 400 lines swept.

- `ScanWindowCalculator.imageWindow(_:focus:sharpestLine:correction:)`:
  with FlexColor's *i* it gives 54 / 58 of FlexColor's image window
  exactly in all 31 captured scans (*i* = 149 to 224).
- `ComputedWindowGuard` (X1Geometry, simulator only): offset 62 recomputed
  by option A, the 400-line window's other fields, 54 / 58 one of the
  positions swept, every other field of the image window unchanged by the
  step. It accepts the calculator's windows of the 28 6×7 scans and
  refuses each field the tests alter.
- Sharpness: `tools/decode/export_focus.py` exports the 400 lines of the
  36 captured scans that have them (essai-C to -N; essai-L session 5,
  cancelled, left out), and `FocusSweepReportTests` (X1_FOCUS_CHECK_DIR)
  compares our line with FlexColor's. Our − FlexColor, in lines:
  - all 36 scans: gradient energy max 47, mean |diff| 7.8; Laplacian
    variance 47, 8.4; normalised gradient energy 47, 8.2;
  - 29 scans of the 6×7 at the menu's resolutions: 31 / 6.6, 31 / 6.9,
    31 / 7.1; within 5 lines: 19, 18, 18 scans; within 10: 22, 21, 21.
  - The largest: essai-I 2 (600 ppi) −47, essai-N 4 (2 000 ppi) −31,
    essai-I 4 (1 500 ppi) −27; the three measures agree on most scans.
  No criterion chosen: the user's decision. Scans whose session has no
  calibration read use the last earlier one of the capture with the same
  width (essai-D 2, essai-I 2-4, the other holders).

User's decisions on that report (2026-11-19, decisions.md, "Window
calculator" and "Window calculator v1"):

- Sharpness: gradient energy is the provisional measure; no criterion,
  set after the recalibration. The report now gives, for each scan, each
  measure's score at FlexColor's line in % of the highest score of our
  curve. 29 6×7 scans at the menu's resolutions: lowest 60.0 / 59.4 /
  59.9 % (essai-I 4, 1 500 ppi), mean 95.1 / 93.8 / 95.1 %. Of the 36
  scans: 100 % on the four where the three measures agree with FlexColor
  (three of them in the 29); below 90 % with gradient energy:
  essai-I 2 (600 ppi, 69.0 %), essai-I 4 (60.0 %), essai-N 4 (88.1 %),
  N 5 (88.5 %), N 8 (85.9 %).
- Offset 14 in prediction: ±5 pixels, simulator only, provided the frame
  stays in the CCD; provisional, to be reviewed after part J (checked in
  family 2).
- Offsets 18, 22 and base 54 / 58 within 1: proposed, decided after part J.
- The "[confirmed]" of the calculator's rules is limited to the round
  trip for offsets 14, 18 and 22; option A's middle of the frame counted
  from offset 18 added to docs/hypotheses.md.
- The four open review suggestions are left for step 2.


## 2026-11-19: lot 1, layout and geometry (application, virtual X1)

Lot 1 of the application, from the user's brief (docs/decisions.md, "Lot 1:
layout and geometry" and "Lot 1: exposure indicator"). Five commits, A to E:
panel sections with summaries; orientation (exact turns and mirror) and the
recipe, with the raw scan kept as master and versions `_v1`, `_v2`… on
Export; the grid and a tool column with active tools only; the exposure
indicator on the preview's raw samples (provisional thresholds); crop
frame, proportions, fine angle, straightening rule, Lanczos-3 rendering.
Nothing sent to the scanner changed: the scan sequences, guards and
transport are untouched. Tried on the virtual X1 only; the user tests the
application next, then on the real X1.

## 2026-11-19: lot 1, step F (user's decisions after the first report)

The crop frame now follows the image: exact quarter turns of the frame
(named ratio exchanged) and mirror (fine angle negated), tested for the
four turns, the mirror and back; a ratio chosen keeps the frame's
direction. CLAUDE.md gains a line on `X1ScanCore/Geometry`.

## 2026-11-19: lot 1 finished, waiting for the user's tests

Lot 1 is done: steps A to F, then the grid (one thin line, with a choice
of colour and opacity), the rule in the crop frame's colour and the noise
zones in violet, and a test of a custom ratio turning with the frame.
11 commits, not pushed, wait for the user's tests of the application (on
the virtual X1, then the real one). The order of the panel's sections is
not changed until the new organisation of the panel is approved.

## 2026-11-20: custom ratio, user's decision

A custom ratio keeps the width and height typed, whatever the frame's
direction, and turns with the frame at a quarter turn (13×18 becomes
18×13), as lot 1 does (docs/decisions.md, "Lot 1: layout and geometry").

## 2026-11-20: exposure patches on the virtual X1

The virtual X1's previews now show two patches, one clipped and one
dense, to try the exposure overlay (decisions.md, "Lot 1: exposure
indicator"). Asked where the thin violet line at the edge of the overlay
comes from: on the virtual X1, apart from the dense patch, the only
pixels near the noise floor are preview columns 0-4, at the left edge,
whose white reference is at the dark level in the calibration profile of
2026-11-12 (protocol.md §10) **[confirmed]**; that they are masked CCD
pixels is a **[hypothesis]**. A line elsewhere around the image would
not come from the overlay's zones.

## 2026-11-20: lot 1 fixes after the user's tests (virtual X1)

From the user's tests of lot 1 on the virtual X1 (decisions.md, "Lot 1:
layout and geometry"): crop handles stop at the image's edge and at a
smallest size, never flipping over; Done and Return go back to the tool
used before the crop mode, Esc puts back the recipe of the mode's start
(a running preview or scan is stopped first), and Reset gives the whole
image with no fine angle. Nothing sent to the scanner changed; not pushed.

User's answers the same day: Reset's free proportions and Esc putting
back the whole recipe (turns included) are confirmed; preview columns
0-4 are to be left out of the exposure measure once part J has checked
them on real captures; key X now works in crop mode wherever the focus
is in the main window, except while typing in a field.

## 2026-11-20: lot 1b, panel reorganisation (application, virtual X1)

From the user's brief and a mock-up (decisions.md, "Lot 1b"): panel tabs
Prepare, Scan and Output with a permanent Framing section, an
Information area common to every tab, the tool column in groups with an
exposure zones toggle, the fine angle by whole degrees while the
straightening rule keeps its tenths, a tooltip on every control, and the
language note in Settings. Seven commits (steps A to F, then the
documentation), not pushed. Nothing sent to the scanner changed:
sequences, guards and transport are untouched. Tried on the virtual X1
only; the user tests the application next.

## 2026-11-20: lot A, help and welcome (application)

From the user's brief and the answers to its plan (decisions.md, "Built-in
help", "Lot A: error catalogue", "Lot A: discovery mode"): a built-in help
in English and French from `docs/help`, with a Keyboard Shortcuts page made
from the shortcuts' own table; error messages that say what to do, each
with a stable identifier, a Help button to its Troubleshooting entry and
the technical text in a folded Details part; and a discovery mode on the
virtual X1, with a banner and exports marked as samples. A presence check
(the I/O Registry only: nothing opened, nothing sent) gives "No X1 found"
at launch when the source is the real X1. Four commits (steps A to C,
then the documentation), not pushed. Nothing sent to the scanner changed:
sequences, guards, runner and transport commands are untouched; X1Kit
gained only `cx1_find`, `ScannerPresence`, a TIFF description for samples
and a film from an image for the simulator. Tried in the application on
the virtual X1 only (debug snapshots); the X1 was not touched.

## 2026-11-21: lot A follow-up (application, virtual X1)

From the user's tests of lot A (tests 1, 2, 5 and 6 passed; test 4, X1
busy, left for the next session with the X1; test 3, "No X1 found",
unclear to the user, to be explained and redone):

- Discovery mode: two tests try each `!discoveryMode` guard alone (real
  source, every hidden setting and check on; discovery mode set through a
  test-only hook that keeps the source), and the same call without it
  reaches the simulated X1. Removing any one of the five guards makes
  one of them fail (checked by hand). README roadmap: the sample photograph will
  need two images (user's decision), the preview's pixels being drawn 1:3
  (a [hypothesis], "Pixel aspect") and the decoded scan's square; found
  on the way: `SampleFilm` gives one film with `rowsPerColumn` 1 to both
  passes today, so no photograph is to be added before that changes.
- Tool column: Grid and Exposure Zones moved up, right under Crop and
  Rule (the flexible space removed); their order is still to be decided.
- Help: a Hardware and Connection page (Apple adapters with model and
  part numbers, the FireWire 800 cable, ASFireWire as a third-party
  project in beta, linked to its repository and website), and the icon of
  each tool and icon button next to its name, drawn when the page is shown
  from the interface's own table (`AppIcon`); no image of a system symbol
  in the repository.
- Settings panel: dragging the divider to the right edge hides it, the
  tool column staying; ⌥⌘P does the same; a drag from the edge, ⌥⌘P or
  ⌥⌘1 to ⌥⌘3 show it again, at its width. Saved, and the same in full
  screen (synthetic drags, `-X1ScanDragProbe`). Scanner > Scan added so
  that the scan stays at hand; the divider has a tooltip.
- User's answers: test 3 passes; ⌥⌘P hiding the panel alone is kept;
  Scanner > Scan… takes ⇧⌘R and the Scanner menu reads "Preview…" and
  "Scan…"; the two sample images are planned later, before the
  photograph is added.

## 2026-11-25: real X1 session after lots 1 and 1b (real preview and scan)

The user's session on the real X1 (development Mac, ASFireWire; logs and
files outside the repository):

- **Cold preview stopped by the position guard.** The first preview
  after power-on took the cold sequence and stopped at the first checked
  page 0x20 read (after `F0 00 00 01 01 01`, step 47): 13 579 measured,
  14 219 expected, tolerance 256 (−640). Before SCAN, as designed. The X1
  was switched off and on; the next cold preview read 13 963 twice
  (−256, accepted: |difference| ≤ 256) and completed. In both, the first
  page 0x20 read gave 8 203, the power-on value: the same start, the
  difference appears after the move. Before: 14 027 to 14 219 (2026-11-16
  to 18). The X1 still had its original calibration (no recalibration:
  the user's statement). The expected value comes from the capture of 2026-11-16
  only: nothing is changed (no code, no guard); open line in
  `hypotheses.md` (Calibration), protocol.md §12, a dated note in
  decisions.md. User's decision: no change of range until three cold
  starts are captured with FlexColor.
- Two warm previews: one complete, one stopped by the user on purpose
  (stop sequence ended ready). The 2 000 ppi scan completed; the position
  read before the focus step was 16 843, the same as essai-N.
- **Fixes from the session** (application only, nothing sent to the
  scanner changes):
  - the straightening rule's line stayed after Esc or Reset: it now
    lives in the model and goes with them, without a click;
  - X1-12.tif, exported from the stopped preview with a 6×6 frame, was
    1 038 × 75 px: the frame (normalised on the whole preview area, as on
    screen) was applied to the 177 rows received out of 817, and without
    an angle the preview's 1 × 3 pixels were kept. Export now always
    writes square pixels (Lanczos-3) and renders a stopped preview at its
    expected height, the missing rows black. The scan's export with a
    turned recipe (X1-13: 270°, −45°) was checked: 503 × 411 px, square
    pixels, the size announced by the panel;
  - Reset "did not work" on the real preview: an angle typed in the
    field and not confirmed stayed in it and was applied when the field
    lost the focus, after Reset (reproduced with `-X1ScanAngleProbe`:
    4° back after Reset). Reset and Esc now drop such a value;
  - the Angle field: Return (and the keypad's Enter) applies the value
    and gives the keyboard back to the image, in and out of crop mode; a
    text that is not a number beeps and keeps the field; the unit the row
    shows ("3°") and a minus written − or – are understood. Synthetic
    Return and Enter applied the value in every case tried on the virtual
    X1, but the probe found the keyboard taken back by the field after the
    move to the image (the field's focus state), at first only sometimes:
    the likely cause of "Return does not validate", not confirmed on the
    user's side.
- User's decisions after the report: the Rule's line stays while Space
  is held; Export is disabled on an incomplete preview; the Output size
  no longer applies the scale (Export does not apply it yet); the field
  behaviour goes into the compact-settings-panel skill; an interface fix
  that touches no file talking to the scanner gets one x1-ui pass, no
  x1-reviewer (CLAUDE.md rule 7).
- Later the same day: the frame is not applied to a scan (fixed area
  until the window calculator is connected); Space gives the temporary
  hand with the pointer over the image, whatever the focus. Installation
  check, lot 1 (detection only, registry read only; docs/decisions.md,
  "Installation check"): two new [hypothesis] lines in docs/hypotheses.md
  (the adapter's controller as a 1394 PCI device; a DriverKit driver on it
  is ASFireWire), to settle with an `ioreg` listing at the next session
  with the X1, kept outside the repository.

## 2026-11-26: registry listing with the X1 (installation check)

Setup: MacBook Pro on macOS 26.6.2 (Apple Silicon), Thunderbolt to
FireWire adapter, ASFireWire, X1 on and connected, FlexColor not
involved. Three `ioreg -l -w0` listings (read only, nothing opened, no
command; kept outside the repository; only class names, the PCI class
code and the INQUIRY strings taken from them, no serial, GUID or path).

- The two installation [hypothesis] lines of 2026-11-25 are
  [confirmed] as observed on this setup: the adapter's controller is an
  `IOPCIDevice` of class code 0x0C0010, tunnelled through Thunderbolt;
  ASFireWire shows under it as DriverKit entries (`ASFWDriver`,
  `ASFWSCSIController`, `IOUserServerName` `net.asfw.driver`), one level
  down. That only ASFireWire can attach there is not tested
  (docs/decisions.md, "Installation check").
- The first two listings (16:04, 16:05) did not show the X1: two
  unregistered entries `@0` and `@1` under `ASFWSCSIController`, no
  SBP-2 unit, no `SCSITaskUserClientDevice`; the presence check would
  have found nothing. The third (16:07, after the user checked the X1
  and its cable) showed it: an `ASFWSBP2Nub` under `ASFWDriver`, a new
  registered entry `@0` (another registry id; `@1` still unregistered),
  then `IOSCSITargetDevice`, the logical unit (`Imacon` /
  `Flextight X1` / `R185`, type 6) and `SCSITaskUserClientIniter`. The
  adapter was not replugged and the driver did not restart (same
  registry ids). What the delay was is open (docs/hypotheses.md).

## 2026-11-26: X1 session (registry over time, cold starts)

Same setup as the entry above (adapter A1463 / MD464 behind A1790 /
MMEL2). Registry listings read only, kept outside the repository.

- **X1 switched off** (cable in place, 16:38-16:39): the registry still
  showed the X1 (`ASFWSBP2Nub`, `SCSITaskUserClientDevice`, `Imacon` /
  `Flextight X1`) in two listings a few seconds apart: the presence
  check would have reported an X1 that was off **[confirmed]** (once).
- **After the FireWire cable was unplugged while live**: the listings
  showed no adapter (no Thunderbolt device of the adapters, no 1394
  controller, no ASFireWire entry) at 16:39, nor in 40 listings at 30 s
  intervals from 16:42 to 17:01 (X1 switched on at 16:41:10, time noted
  by the user) **[confirmed]** (once); it came back only when the chain
  was plugged into the Mac again. Whether the cable itself or a disturbed
  Thunderbolt link caused it is open (docs/hypotheses.md).
- **Power-on with the chain plugged in** (X1 off, chain replugged, X1 on
  at 17:07:52, time noted by the user): adapter, controller and
  ASFireWire present at 17:08:10 without the X1; X1 visible at 17:08:40,
  so between 18 s and 48 s after power-on **[confirmed]**: the delay of a
  normal start, for reference.
- These go to docs/hypotheses.md (Installation check): the assistant may
  later need "unplug and plug the adapter again", and the presence check
  can report an X1 that is off.
- **Cold starts captured with FlexColor** (essai-K, -2, -3, X1 off and on
  before each): the page 0x20 read after the cold calibration's
  `F0 00 00 01 01 01` gave 14 155, 13 963, 13 963; `F0 00 00 01 01 01`
  was sent 91 s, 21 s and 17 s after power-on (times noted by the user). Between the end of initialisation
  and `CF 00 01 80`, FlexColor polls 0xD3 (28, 3 and 1 reads, about one
  per second, no response value that it waits for): the time before the
  user clicked Preview **[hypothesis]** (docs/hypotheses.md): essai-K-3
  moved after one read, and essai-K, which reached LOG SENSE 54 s after
  power-on, polled the most. X1 Scan sends no 0xD3 or 0xEE reads (by design,
  `PreviewScript`); the cold fixture has 198 0xEE reads, FlexColor 88 in
  each of today's captures.
- **X1 Scan, real cold previews**: 13 707 (−512, stopped before SCAN; X1
  on for more than 20 minutes) then 14 219. User's decision: the two
  reads after that move accept 13 451 to 14 475 (docs/decisions.md,
  "Real X1: cold calibration positions"; protocol.md §11).

## 2026-11-26: lot 2, step A (master DNG)

- The scan's master is now a linear DNG written by X1 Scan's own encoder
  (docs/decisions.md, "Master DNG"); the raw TIFF becomes an option.
- ImageIO (Preview) did not decode our DNGs with Deflate tiles
  **[confirmed]** for those files (macOS 26, throwaway files; whether any
  Deflate DNG is refused, or ours were malformed, was not checked with a
  validator): the encoder uses lossless
  JPEG, as cameras do. ImageIO also gave no image for our smallest DNGs
  (150 × 150 and below, 257 × 30) **[confirmed]**; its rule is not known.
- Colour matrix provisional (linear sRGB primaries, no white balance)
  **[hypothesis]** until the DNG is opened in Camera Raw and Lightroom.
- Adobe's DNG patent license asks for a notice in the source and the
  documentation; it is in the encoder's source, its place in the
  documentation is for the user to decide.

## 2026-11-26: lot 2, steps B and C (names, batch sub-folder, journal)

- User's tests of step A: points 1, 2 and 4 passed (user's words); the
  holder did not appear in the metadata shown by Lightroom and Camera Raw,
  so it is also written as the lens (XMP aux:Lens, EXIF LensModel);
  Software names the publisher, read from the app's copyright line.
- Step B: tokens {holder}, {ppi}, {batch}; optional batch sub-folder;
  {n} remembered per folder.
- Step C: X1Scan-journal.csv, messages disk-full and
  export-folder-unwritable, check of the folder and free space before a
  scan, "Choose Another Folder…" after a failed save (docs/decisions.md,
  "File names, batch sub-folder, journal").

## 2026-11-26: lot 2, master on a network volume

- User's test on a Synology share: master refused, "Operation not
  supported" (ENOTSUP), and the retry led to the same refusal. Cause
  assumed: RENAME_EXCL not supported on SMB **[hypothesis]**
  (docs/hypotheses.md). Fallback: exclusive creation of the final file
  (decisions.md, "Master DNG").
- User's retest on the Synology share: the master is written there since
  the exclusive creation fallback **[confirmed]**; removed from
  docs/hypotheses.md.

## 2026-11-26: lot 2, steps D, E and F (export, metadata, help)

- After the NAS retest: Lens field in English ("Film holder 6×7 …"),
  Scanner owner (EXIF CameraOwnerName, XMP aux:OwnerName), "Choose Another
  Folder…" opening on Pictures.
- Step D: export as TIFF or DNG (a version of the master, the recipe as
  Lightroom instructions: crop space and angle sign a [hypothesis],
  docs/hypotheses.md), Open with, export after each scan.
- Step E: IPTC templates, default template in exports and (author,
  copyright) in the master; File › Edit Metadata of Files… (in place for
  TIFF/DNG with XMP, sidecar for masters, .fff/.3f and the others).
- Step F: help pages Export, Master DNG, Scan journal, Metadata (fr/en),
  About (DNG notice), Shortcuts; README.
- The check of free space before a scan (step C) was removed at the
  user's request (f63fc27); the check of the export folder stays.

## 2026-11-28: lot 2, user's tests of D, E, F

- Master without owner in Lightroom: the app's preferences held an empty
  owner when read afterwards; the path is now tested (preferences kept,
  export settings to the master). Not explained further.
- Camera Raw showed 300 ppi for a master. The file holds 2000/1 in
  XResolution / YResolution (IFD 0 read back) **[confirmed]**; `sips`
  reads 72. The resolution is now also in XMP; whether Camera Raw takes
  it is a [hypothesis] (docs/hypotheses.md).
- TIFF version without make, model, owner or lens: TIFF exports now
  carry them (IFD 0 Make / Model, XMP), as DNG exports already did.
- Raw TIFF beside a master: its sidecar is `<name>.tif.xmp`, the
  master keeps `<name>.xmp` (user's decision of 2026-11-28, option a).
- Export of a preview: holder and owner frozen when the preview
  completes (user's decision of 2026-11-29).

## 2026-11-29: roadmap of the application updated

- The user's plan of the functions is transcribed in docs/decisions.md,
  "Roadmap of the application", without naming commercial software. The
  scanner's ICC profile leaves lot 2 for a lot 2b "Scanner profile",
  before lot 3, with the output profiles; the film metadata fields are a
  complement of lot 2, planned after its push.
- The plan's firmware item (firmware sent by FlexColor at each start)
  contradicts protocol.md §2 **[confirmed]**; it is on hold until the
  user decides. The stitched strips idea needs a window never captured:
  in reserve, no trial on the X1 (rule 4).
- User's answers: the firmware item follows protocol.md §2 (no transfer
  ever observed); lots 3, 5 and 6 are split into 3a / 3b / 3c, 5a / 5b
  and 6a / 6b; the step 3 heading no longer names the software that
  inspired it.

## 2026-11-29: lot 3a (rendering engine and conversion)

- File › Open… reads X1 Scan's master DNGs and the pixels of FlexColor
  3F files, read only; no settings, no private tag, no serial number read
  (docs/decisions.md, "Lot 3a: opening files, film type, DNG content").
  Only synthetic 3F files were read so far: that a 3F's IFD 0 holds linear
  values from before FlexColor's gradation is a [hypothesis]
  (docs/hypotheses.md); the user's archive copies will settle it.
- Conversion in densities on the GPU (one Metal compute kernel, 32-bit
  floats; its CPU reference within 2 steps of 16 bits), a preview pyramid
  (the screen within 1 % of the export on a smooth image), a Develop tab
  with a Conversion section, a base pipette with a pixel loupe, an
  analysis margin (0-10 %, 3 % by default), a base applied to the roll,
  a positive or raw DNG export.
- User's tests of stop 1: opening, conversion and undo work. Fixed: an
  opened file's export went next to it (now the export folder); a large
  3F took long to open in a debug build (a loop per sample, about 105 s
  for 35 Mpx; now 0.1 s, a reduced copy shown first). Film type: one
  value per image, shared by Prepare and Develop (user's decision).
- Lot 3a+ added to the roadmap: the rule scrolling the image near the
  edge, a Metadata tool in the tool column.

## 2026-11-29: lot 3a, user's tests of stop 2

- Opening, exports, margin and roll work. The base pipette's cursor is
  now an eyedropper.
- A margin of 0 gave a dark, blue-green positive on an archive copy: the
  holder's edge along one side (about 5 % transmission, neutral, not
  saturated) set the white of the levels **[confirmed]** (measured on the
  file: 80 columns, density 1.1 above the base against 0.24-0.35 for the
  image). The levels now leave out such bands on their own, and pixels
  near saturation or opaque; on the eight archive copies a margin of 0
  gives a readable, nearly neutral positive.
- Black anchored on the base (the user's option 1): measured on the eight
  copies, it changes nothing on seven (the black percentiles sit on the
  base within 0.01 D) and would make the blue brighter on the eighth; not
  applied (docs/decisions.md, open point).
- TIFF and positive DNG exports hold the same converted values when no
  geometry is applied **[confirmed]** (a test reads both back; the TIFF
  has the geometry rendered, the DNG carries it as an instruction). What
  differs on opening comes from the applications [hypothesis]: the 16-bit
  TIFF was linear without an ICC profile, so an image editor would read it
  in its working space (darker, more contrasted); Lightroom would render
  the DNG with its default profile and tone curve (brighter, more
  contrasted). Hence a linear profile in the TIFF and a linear tone curve
  in the positive DNG (docs/decisions.md); opening both settles it.

## 2026-11-29: lot 3a pushed; lot 3a+

- User's decisions after stop 2: a linear sRGB profile in a converted
  TIFF and a linear tone curve in a positive DNG (lot 2's Q3 revised for
  converted images); black anchored on the base postponed to lot 3b; the
  base pipette stays active until Return or Esc. Reviewed (x1-ui,
  x1-reviewer), pushed with the user's approval.
- Lot 3a+ (not pushed): the Straightening Rule scrolls the image near the
  edge of the image area; a Metadata tool shows and edits the IPTC
  fields of the image shown (sidecar .xmp for a master, never rewritten).

## 2026-11-29: lot 3a+, user's tests

- Rule scrolling and Metadata tool work. After a Save on a TIFF export,
  the device fields (make, model, lens, owner) were gone in the user's
  application. In X1 Scan's own tests every field was still there, read by
  ImageIO **[confirmed]**; but the rewritten packet started with an XML
  declaration before its `<?xpacket begin?>` wrapper, not the packet's usual form.
  That a strict reader then dropped the whole packet is the [hypothesis]
  (docs/hypotheses.md); lot 2's Edit Metadata of Files… shared the code.
- Fixed: the merged packet is written as a standard XMP packet (wrapper
  first, no declaration), everything else kept; a test writes then reads
  back every original field (ImageIO's TIFF, Exif, ExifAux; the packet's
  properties; the TIFF tags) for the Metadata tool (TIFF, DNG) and the
  batch edit.
- Test 6 again: the device fields were in the DNG export but not in the
  TIFF export. Measured in X1 Scan's own tests: the exports of a master
  opened with File › Open… (TIFF raw or converted, and DNG) lacked the
  holder and the owner **[confirmed]**, since lot 3a (the opened file's
  export metadata did not read the master's); the converted TIFF's linear
  profile was not the cause. Fixed: they are read from the master's XMP;
  a 3F's exports name make X1 Scan and model Flextight X1 (user's
  decision). A test exports raw and converted TIFFs and a DNG and checks
  make, model, lens and owner.

## 2026-11-30: slow scan test on the CI

- `exportAfterEachScan` (X1ScanCore) failed once on the CI: in run
  46324924806 the export after its virtual scan waited longer than the
  test's 120 s (green on a rerun); in run 46329157277 (green) the test
  took 504 s, against 3.3 s locally for the scan and 0.9 s for the export.
  The slowness is specific to the CI's environment **[confirmed]** (same
  test and commit, green on a rerun and fast locally); its cause (the
  runner's load, or the CI's older toolchain, Xcode 26.5) is a
  [hypothesis] about the CI, not the protocol, so it stays out of
  docs/hypotheses.md; running the test locally with Xcode 26.5 would
  settle it. The wait is now 300 s (83afb1e); the test is kept as it is
  (user's decision).
- The scan's time is the simulator's synthesis of the captured script's
  full-width calibration lines (8 016 px) and their decoding; a simpler
  film changes nothing (3.2 s against 3.3 s). In reserve, if the CI
  becomes a nuisance: compute once per read what depends only on the
  column in `SimulatedX1` (no change of behaviour; a transport file, so
  the user's approval before push, rule 6).
- Measured on a 35 Mpx image: the export progress of d3ccb3f costs about
  1 % (8.7 s → 8.8 s), the usual spread between two exports.


## 2026-11-30: lot 3b plan, step A (tones and colour: recipe, Undo)

- Lot 3b's plan validated by the user (docs/decisions.md, "Lot 3b: tones
  and colour"): order of operations, recipe version 4, the named
  renderings (Linear, lot 3a's, by default), the bounds of the tone
  settings (contrast, highlights, shadows ±100), C/M/J points of 0.025 D,
  the density window, key N for the neutral pipette, the layout. Black
  anchored on the base abandoned after measures on the user's eight
  colour negatives (worse neutrality on seven).
- Step A: `ToneSettings` and `ColorSettings` in recipe version 4 (in the
  file only when not neutral; versions 1-3 still read), and Undo of every
  tone and colour change, one step per change or per slider drag. Nothing
  renders them yet: the image is lot 3a's.
- 3F linearity: the user's new copies (a slide, a B&W negative, a strip
  of slides with the TIFF FlexColor saved from it, and screenshots of
  FlexColor's settings) point to 3F pixels encoded with a power of about
  2, not linear: a "Gamma" setting of 2 in every 3F's settings block, the
  TIFF (Adobe RGB, gamma 2.2) equal to the 3F after levels and a further
  power of about 1/1.1-1/1.3, and densities read on 3F files about half
  the usual ones (docs/hypotheses.md, measures). A [hypothesis]; no
  correction in lot 3b (user's decision).
- FlexColor settings of the strip (screenshots): film type Positive,
  settings "RGB standard", Auto levels on (histogram 12 / 1.00 / 255),
  curves straight, contrast, brightness, shadow detail, colour correction,
  saturation, sharpening and FlexTouch at 0; no gamma shown in them. The
  TIFF is 8 bits per channel (not 16), a part of the strip resampled by
  about 1/1.027 along the strip.

## 2026-11-30: lot 3b, steps B1 and B2 (tones)

- B1: the tones run in the conversion's Metal kernel, after Auto, for the
  screen and the exports: exposure, the four renderings, contrast,
  highlights, shadows, whites and blacks (one table of 4 096 floats),
  midtones (a strict gamma), density (moves the window). Each formula has
  its CPU reference; the GPU stays within 2 steps of 16 bits for every
  setting and film type; neutral tones run lot 3a's code unchanged.
- B2: Develop › Tones (Auto and Reset in its title row, a slider per
  setting, the rendering menu with ‹ ›), Settings › Develop for Auto's
  percentiles, the Tones help page in French and English; Auto is one
  Undo step (test). Stop for the user's tests.

## 2026-11-30: lot 3b, step B3 (gamma of 3F files)

- FlexColor sends the X1 no gamma table or LUT (only 0xF0, SET WINDOW and
  0xE4 carry data in the 18 captures) **[confirmed]**; that the masters'
  LinearRaw is therefore right is a [hypothesis] (x1-reviewer, 2026-12-03:
  the sensor or the firmware may have a response of their own; a step
  wedge would settle it). Nothing changed in their writing.
- Opening a 3F now reads its `Gamma` setting (2 in thirteen of the user's
  files, 2.27 in one) and linearises the pixels; the recipe records it,
  Information › Scan exposure (renamed from Exposure) shows it.
- The B&W negative's jump to 2.4 D: the holder's edge along its right side
  was no longer left out once the pixels were linear (lot 3a's uniformity
  threshold had been set on encoded 3F pixels); now 0.4. After the
  correction: colour negative bases about 0.27-0.36 / 0.62-0.77 /
  0.90-1.04 D, B&W base 0.23 D and range 1.12 D, slides 2.1-2.5 D.

## 2026-11-30: lot 3b, after step B3 (user's answers)

- Band threshold 0.4 validated by the user; it serves masters as well
  (one code path), checked on a simulated master with the holder's edge.
- 16-bit TIFF of the strip written by FlexColor without Auto levels:
  compatible with a pure power of 2 in the 3F (ratio about 1.15 against
  1.10), not a proof (docs/hypotheses.md). The gamma of 1.8 in
  FlexColor's preferences is its grey output profile's, not the 3F's. The
  next session with the X1 scans the same frame with X1 Scan and with
  FlexColor to settle it.
- For later lots (user's notes of 2026-11-30, to place in the roadmap):
  - a "Neutralise" option for blacks and whites, tied to Auto;
  - numbered target values for black and white;
  - a selective colour correction;
  - a lot for sharpness, noise and dust;
  - the choice of the output profile, and a grey TIFF for B&W;
  - an approval level as an XMP label;
  - the 24×36 resolutions (up to 6 300 ppi).

## 2026-12-02: lot 3b, Auto and its percentiles (user's tests of B2)

- The user's tests of B2 and B3 pass except two: Auto had no visible
  effect, nor had a change of percentile in Settings › Develop.
- Auto: the conversion is measured with Auto's points from the start
  (lot 3a's levels), and Auto only put back Whites, Blacks and the density
  window: right after a conversion, or with Exposure moved, it changed
  nothing and said nothing. Now it also puts back Exposure and Density
  (everything that moves the black and white points, the curve's shape
  kept) and the status bar says what it did for 4 s, "already applied"
  included.
- Percentiles: the field applied its value on Return or when it lost the
  focus, but clicking Auto in the main window leaves the focus in the
  Settings window: the value typed was never applied. The field now also
  applies it when its window stops being the key window, and a change
  measures the image shown again at once (one Undo step); the status bar
  says so. Measured on three of the user's copies, 0.1 % → 0.5 % moves the
  colour negative's white by about 5 % of its range: visible.
- One test for each case (`autoAlwaysReports`,
  `percentileChangeMeasuresAgain`).

## 2026-12-02: the angle to the tenth of a degree

- User's tests: a whole degree left a visible tilt. The rule, the recipe
  and the DNG's `crs:CropAngle` already kept tenths (lot 1b); the slider
  and the Angle field went by whole degrees. Both now go by tenths
  (`CropSettings.angleStep` 0.1, `CompactValueFormat.cropAngle`); the
  arrow keys keep 1° and 5° (`angleKeyStep`). Tests: `angleGoesByTenths`,
  and the DNG test writes 1.3°.

## 2026-12-02: the Scan tab merged into Prepare

- User's decision: three tabs, Prepare ⌥⌘1, Develop ⌥⌘2, Output ⌥⌘3. The
  Scan section (resolution, scale, input and output sizes) is now the last
  section of Prepare, foldable with its summary; a layout saved on the
  Scan tab opens on Prepare (test `savedScanTabOpensOnPrepare`). The help
  page scan.md became the "Scan" section of prepare.md, with the same
  anchors; links and the ⌥⌘N of the help renumbered. The Scan tab's
  tooltip and View menu item are gone from the catalog; Prepare's tooltip
  names resolution and scale.

## 2026-12-03: lot 3b pushed to step B; step C (density range)

- The user's tests 1-15 passed; the nine commits of lot 3b so far were
  pushed after an x1-reviewer pass (no blocking item; LinearRaw of the
  masters now a [hypothesis], docs/hypotheses.md).
- Step C: Develop › Tones › Range, a two-handle slider of the density
  window printed (its width in D), Clipped (black and white shares, from
  Auto's histograms) and Soften › Shadows / Highlights (soft toe and
  shoulder, a quadratic knee of 0.15 of the window). The window keeps the
  channels' offsets; Density moves it; Auto and a double-click put Auto's
  back. Formulas in decisions.md ("Density window, step C"); CPU
  references tested, GPU within 2 steps of 16 bits with a window and soft
  ends.

## 2026-12-03: lot 3b, step D1 (colour)

- The C/M/Y balance (global and by range) and the saturation run in the
  conversion's kernel after the tones, with their CPU reference
  (`ColorParameters`); GPU within 2 steps of 16 bits. Formulas in
  decisions.md ("Colour, step D1"). No interface yet (D2).

## 2026-12-03: lot 3b, step D2 (Develop › Colour)

- Develop › Colour after Tones: the Balance menu (Global, Highlights,
  Midtones, Shadows) chooses the range the Cyan, Magenta and Yellow
  sliders show (printer points, ±20), then Saturation; Reset in the title
  row; folded, Global's points, "ranges" and the saturation. Help page
  color.md (FR/EN), in the home index with Density range (step C).

## 2026-12-03: lot 3b, step D3 (neutral grey pipette)

- The grey pipette (key N, tool column, Tools menu, Colour title row): a
  click makes the 5 × 5 area grey by setting the Global C/M/Y points,
  ranges and saturation kept; the loupe shows the area as printed and its
  cast; Return keeps, Esc puts the colour back. Formula and refusals in
  decisions.md ("Neutral grey pipette"); tests on the correction (cast
  under 0.003 D after a click) and in the model. Help page
  tool-grey-pipette.md (FR/EN).

## 2026-12-03: lot 3b, step E (exports, help)

- The TIFF and the positive DNG take the tones and the colour through the
  same parameters as the screen; a test exports +4 points of cyan and
  reads the red multiplied by 10^−0.1, green untouched.
- Help FR/EN: Density range has its own page (density-range.md, from
  Tones); Troubleshooting › The image, by symptom gains flat image,
  blocked highlights, blocked shadows and a cast on a B&W image, and the
  colour negative cast now points to the grey pipette and the balance.
  README updated.
- Final x1-reviewer pass on steps C to E (no blocking item): a positive's
  window now reads a level lifted above full transmission by Density (a
  negative density) instead of bounding it at 1, so that moving one handle
  no longer shifts the other (test); "C/M/Y" in the English code and
  docs; the printer point's density passed to the kernel; the grey pipette
  judges a clip on the area as it is and says when the image is still
  being measured.

## 2026-12-04: lot 3b, user's tests of C, D and E

- C passes (the range to be judged in use). The soft ends show little,
  and the histogram does not show them: it counts the image analysed
  (the scanner's samples, the negative), not the rendering **[confirmed]**
  (`AppModel.refreshHistogram`); a histogram of the rendering is lot 3c's.
- Grey pipette: a click "did nothing visible" and the loupe always said
  "Area not uniform": at 8 % on a 56 Mpx scan the 5 × 5 source pixels
  measured are under one screen pixel, and the film's grain made each
  correction differ by 5 to 11 points from the next pixel (measured on
  the user's copy). The area is now sized to the screen (5 × 5 cells of
  about 2 points, each the mean of its pixels; tests). The pipette could
  not be left with Return or Esc when the focus was in the panel (after
  the Colour title's button): both now reach it from the window (test).
- The two pipettes share one button of the tool column (small triangle,
  long press or right click), each with its cursor and banner; "Area not
  uniform" explains itself. A macOS notification ends an export of more
  than 5 seconds (the status bar's progress bar exists since lot 3a+).
- Notes for later lots (user's requests, nothing coded):
  - lot 5: colour wheels for the balances by range, as in some raw
    editors, the numbered sliders kept;
  - lot 6: a queue of several exports;
  - lot 3c: the histogram of the rendering (the soft ends visible there).

## 2026-12-04: lot 3b pushed; CI duration

- Lot 3b pushed (C, D, E and the fixes after the user's tests); the
  roadmap holds the user's ideas for later lots (docs/decisions.md).
- The CI's app job (X1ScanCore tests, then the Debug and Release builds)
  now takes 26 to 30 minutes on GitHub's runner, against a limit of 30:
  it was cut once during the build (run 47321592018), then passed when
  run again. Its limit is now 45 minutes (user's decision); the job is to be made faster
  later (for instance the X1ScanCore tests, about 4 minutes on a development Mac,
  run in parallel, or one build instead of two).

## 2026-12-04: lot 3c, focus position of the masters

- The lot 3c plan said the master keeps the focus position: true of its
  format only. `MasterInfo.focusPosition` has been written as
  `x1scan:FocusPosition` since lot 2 when known, and read back since lot
  3c step A, but no scan fills it: the position read on page 0x20 and
  sent in the 400-line window stays in the runner (X1Kit) and never
  reaches the app **[confirmed]** (`AppModel.scanInfo(date:)`). So the
  histogram's info line shows no focus position on today's masters.
- Carrying it to the master is a scanner track, with lot 2b or the next
  X1 session (user's decision; docs/decisions.md, "Roadmap of the
  application").

## 2026-12-05: lot 3c, measuring and viewing

- Steps A to E (docs/decisions.md, "Lot 3c: measuring and viewing"):
  rendered histogram and one source for the clipped shares; values under
  the pointer, frozen points and the status bar densitometer; navigator;
  before / after in three modes; the help pages (Information, the new View
  page, Hand, Zoom, Rule, Density range, Shortcuts, Troubleshooting).
- The navigator first showed the rendering; the brief asked for the
  negative: fixed in step D (the user's remark).
- Debug snapshots: `cacheDisplay` does not always draw the SwiftUI views
  laid over the image (the navigator, the pipette banner): the navigator
  and the loupe are rendered on their own (`-X1ScanZoom`,
  `-X1ScanLoupeSnapshot`). A `screencapture -l` of a test window gave a
  strip of the screen instead of the window: not used again, the image
  moved aside unopened.

## 2026-12-06: the Straightening Rule's edge scrolling

- The user's tests of lot 3a and 3c: at a high zoom the image did not
  scroll when the rule's end rested near the edge. A diagnostic journal of
  the drag (Settings › Display, lot 3c) showed, with the trackpad and the
  mouse, the timer moving the clip view 12 points a tick at 200 %, the
  button reported down throughout, while the user saw a still image
  [confirmed]. With the Core Animation transaction flushed at each tick,
  the user saw the same gesture scroll (one gesture of each). The flush is
  kept without an A/B trial (user's decision); that it is the cause stays a
  [hypothesis] (hypotheses.md). The diagnostic journal stays.

## 2026-12-06: lot 4, step A, FlexColor's settings read

- The settings block of a 3F (tag 50457) holds an array of *versions*
  (`ImageSettings`, 1 to 5 in the user's fifteen files) and `CurrentIx`;
  every version of a file shares its pixels (one IFD 0) [confirmed]; that
  they do not depend on a version's settings is a [hypothesis]. Lot 3b's step B3
  read the first `Gamma`, not the current version's: three files read 2.0
  where their current version holds 2.11 to 2.27.
- `Gamma` = 2 × a midtone factor of the master `Gray`, exactly, on the
  four versions where it is not 2 (Gray 110, 115, 120, 129) [hypothesis];
  so the encoding stays 2.0 and the rest is the user's midtone setting
  (docs/format-3f.md; user's decision for step B: docs/decisions.md,
  "Lot 4: FlexColor heritage").
- The crop is in centimetres at the version's output resolution, in the
  3F's unturned coordinates [confirmed on the strip of slides: FlexColor's TIFF of
  that version is 6 882 × 7 087 px, the crop's size at 300 ppi]; its
  origin at the top-left corner is a [hypothesis] (x1-reviewer: sizes
  alone do not tell it from a bottom-left origin). IFD 0
  states 72 ppi in every file.
- Signature, Copyright and Caption are IPTC datasets (tag 33723, a copy in
  34152), not settings. The approval level is in none of the files, nor in
  their Finder label, resource fork or `.xmp`.
- The user's local presets (186 .xml, `~/X1-captures/presets/`, never in
  the repository) sorted read only: 98 film presets of 8 makes (one exact
  duplicate), 5 standard negative and 8 standard positive presets (the
  CMYK ones repeat the RGB tones), a collection of 60 colour negative
  grids (shadow × highlight, holes in the grid), 3 FlexFrame settings
  (neutral, profile only) and 12 tool presets, ignored.
- Step A adds the reader (`FlexColorSettings`, `IPTCRecords`), their tests
  on synthetic property lists, and the safeguards (x1-check refuses
  FlexColor settings keys; `.gitignore`; CLAUDE.md, rule 1). Nothing is
  applied yet: opening a 3F looks as before.

### To make on the Mac Pro (X1 off; FlexColor open on Mojave, offline)

Reference TIFFs and screenshots, written outside the repository
(`~/X1-captures/lot4-references/<date>/`), each from an existing 3F, one
setting changed at a time from the version as it is, TIFF RGB 16-bit,
Adobe RGB (1998) embedded, no sharpening:

1. One positive (a slide), one colour negative, one B&W negative: each as
   it is (the reference), then:
   - levels per channel moved (shadow and highlight of R only);
   - master Gray at 110, then at 145;
   - Contrast at +30 and −30; Brightness at +30 and −30; Lightness at +30
     and −30 (if the tool shows it);
   - Saturation at 0, then at 30 (colour only);
   - one version with Zoom at 50 % and a crop.
2. Screenshots of FlexColor's windows only (not the whole screen):
   - Histogram tool with Gamma set to 2.2: the Gray and midtone fields it
     shows; then with Gray at 110 and 145;
   - Gradation tool (its sliders and their ranges);
   - the CC tool next to a preset whose CC values are known;
   - the mode menu (the Mode numbers);
   - a thumbnail with an approval badge, then the folder listed
     (`ls -la@`) before and after setting it.
3. If available: the FlexColor 4.5 Addendum's sentence on gamma 2.2 and
   midtone 1.20.

## 2026-12-06: lot 4, step B, FlexColor's settings taken at opening

- A 3F opened without a recipe of its own: its current version's
  settings are taken, offered or left (Settings › Develop › FlexColor
  Files: Always, Ask by default, Never). Taken in one Undo step: film type,
  rotation and crop, FlexColor's levels (recipe version 5, in the
  conversion), Midtones from the master grey, Saturation one for one, and
  the creator, copyright and caption (a `.xmp` next to the file first)
  over the default template at export. The rest is listed under the
  levels ("Not applied: …") and kept in the recipe.
- FlexColor's levels are a mode of the conversion (CPU reference and GPU
  kernel): the working value is √T (1 − √T for a negative, on the mean
  for a B&W negative), stretched per channel between FlexColor's black
  and white, then raised to 2 / f(grey) [hypothesis, docs/hypotheses.md].
  Neutral levels on a positive give the transmission back exactly (a
  test). While they are on, the density window and Density do not apply
  (Tones › Range says so, Density is inactive) and no base is used.
- The encoding gamma is now the current version's Gamma ÷ the master
  grey's factor, to four decimals (FlexColor stores Gamma as a 32-bit
  float: 2.267 716 6 ÷ 144/127 gives 2.000 000 1). The file whose only
  version holds 2.27 is linearised with 2.0 and gets Midtones +18 when its
  settings are taken (user's decision of 2026-12-06).
- Checked on a synthetic 3F only (debug snapshots, virtual X1): the
  user's tests on the archive follow.

## 2026-12-06: lot 4, steps A and B, review

- The user's tests of step B passed. The shared Xcode scheme keeps the
  user's local changes and is never committed (CLAUDE.md, rule 6).
- x1-reviewer on steps A and B: test levels and names had been copied
  from presets of the local collection (rule 1), and greys and crops from
  the user's 3F files. The two local commits were rewritten before any
  push with invented values, checked against the presets and the archive
  (no array of values matches; a branch `lot4-before-review-fix` keeps
  the old commits locally).
- Narrowed to what the evidence shows: one IFD 0 per 3F [confirmed], its
  pixels independent of the settings [hypothesis]; the levels in 1/64 of
  a level [confirmed], their full scale 255 [hypothesis]; the crop's unit
  and unturned frame [confirmed], its top-left origin [hypothesis];
  `ApplyCC` governing Saturation [hypothesis, from FlexColor's per-tool
  presets]. The help no longer states these as facts.
- Fixed: no levels taken (nor announced) without a known film type; the
  question asked again for a 3F opened while it was shown; a typed
  closure for the CI; `.gitignore` covers `Standard Negative` folders.

## 2026-12-06: lot 4, step C, FlexColor film presets

- File › Import FlexColor Presets… copies film presets (a root with one
  `ImageSetting` and black and white points) into Application Support,
  by the folder they came from; Develop › Conversion › Preset chooses
  them by brand and film, with a black × white grid (the Points row) and ‹ › for a film
  whose presets differ by their points only (docs/decisions.md, "Lot 4:
  FlexColor heritage", step C). One Undo step per choice; None gives
  back the values from before the first preset.
- The film's name goes into exports as `x1scan:FilmStock` (TIFF and DNG).
- Checked with synthetic presets and a synthetic 3F (debug snapshots,
  English light and French dark); the user's collection was not read by
  the app nor copied.

## 2026-12-06: lot 4, step D, FlexColor files exported in a batch

- File › Export FlexColor Files… exports 3F files or folders one after
  the other with their settings taken (or the recipe next to them), as
  Output says, named after each 3F, without showing them; Stop, progress
  in the status bar, a notification and a report (docs/decisions.md, "Lot
  4: FlexColor heritage", step D).
- Checked on synthetic 3F files (tests; a debug run, `-X1ScanBatch`, in
  English and French: two exported, one unreadable listed).

## 2026-12-06: lot 4, step E, help, comparison script, review

- Troubleshooting: empty Preset menu, a preset without effect, a preset
  "(not imported)", a file missing after a batch.
- `tools/decode/compare_flexcolor.py`: X1 Scan's export against
  FlexColor's TIFF, per channel. Not run yet: numpy and tifffile are not
  installed on the development Mac; to run on the user's TIFFs (results
  outside the repository).
- Final review (x1-reviewer, two passes): during a batch, preview and
  scan are now refused (the toolbar's state), and quitting after a batch
  still goes through `stopAndWait` when a run or a read of the X1 is in
  progress; an import holding two folders of the same name no longer
  overwrites one preset with another (reported as not copied); the film
  stock is checked in a real TIFF export.

## 2026-12-06: lot 4, step C, presets by film type

- At the user's request before the push: presets sorted by film type,
  the image's type only in the menu (standard settings first, then brand
  › film), Show All Film Types; repeats and CMYK versions of RGB presets
  set aside at import and when read; the report by film type.
- The user's collection imported into a scratch folder (debug run, never
  the repository nor Application Support): 166 copied (6 positive, 147
  colour negative, 13 B&W negative), 1 exact repeat (one film's preset
  under another film's name) and 7 CMYK versions set aside, 12 tool
  presets left out. A first version compared the tones only and also set
  aside a FlexFrame preset that differs by its profile (x1-ui). The FlexFrame "Std RGB" presets come
  under the positives' standard settings when their folder is imported.

## 2026-12-06: lot 4, after the user's tests of steps C and D

- Brands from the film's name (`FilmBrands`), copies only set aside (the
  same name and content), FlexFrame presets never copied (an earlier
  copy removed), an optional presets step in Check Installation.
- The strip of slides exported by X1 Scan with its settings taken
  (6 882 × 7 087 px, the same size as FlexColor's TIFF), compared with
  FlexColor's TIFF of that version, X1 Scan's linear file encoded with
  2.2: mean differences +0.2 % red, −2.3 % green, +0.9 % blue, RMS 2 to
  3 %, 0.3 to 3.4 % of the pixels more than 5 % apart [measured on one
  file; FlexColor's input profile and Adobe RGB conversion are not
  reproduced]. Without the encoding the X1 Scan file reads 16 % darker:
  it is linear.

## 2026-12-06: lot 4 validated; common films without a preset

- The user validated lot 4 and re-imported the presets. The first launch
  now offers the presets step of Check Installation once, with Later.
  FlexColor's settings folder on the Mojave Mac: not known yet (the user
  will give it); the search is unchanged.
- For a future lot of X1 Scan's own presets: common films the user's
  imported presets do not cover (names compared with the user's list):
  - colour negative: Kodak Portra 800, ColorPlus 200, Pro Image 100,
    Kodacolor 100 and 200; Fujifilm Fujicolor 200; Harman Phoenix;
    CineStill 800T, 400D and 50D; Lomography;
  - covered only by an older film: UltraMax 400 (Gold Max 400, Royal Gold
    400), Pro 160NS (NPS 160), Pro 400H (NPH 400), Reala (Superia Reala
    100);
  - black and white: Ilford Delta 3200; Kentmere 100 and 400; Kodak T-Max
    P3200; Fujifilm Acros 100 II; Fomapan; Rollei RPX.

## 2026-12-09: lot 2c, preset library and film metadata

- Worked in a separate worktree (branch `lot2c`) while the user's main
  checkout served a session with the X1; no command to the scanner, no
  scanner path changed (`AppModel.swift` touched only for the presets'
  Trash and the recipe's film fields).
- Step A (commit 3adb613, user's tests: 13 points good): Settings ›
  Presets, by film type and brand, with stars, hidden films and brands,
  search, Delete to the Trash; the Preset menu starts with the
  favourites. The Settings window went from 520 to 600 pt so that its
  eight tabs fit in French (accepted by the user).
- Step B: the film fields in templates, recipes (version 6) and XMP; the
  original camera and lens replace the scanner and holder only when
  given; the roll's fields applied to a batch with numbered frames.
  Open: what Lightroom shows of the film keyword, the date-only capture
  date, a DNG export's camera and a master's sidecar
  (docs/hypotheses.md, "Film metadata (lot 2c)"), to check in the user's
  Lightroom tests.

## 2026-12-09: FlexColor's tone settings measured

- The user made reference TIFFs in FlexColor without the scanner, from a
  slide strip (positive) and a colour negative: a neutral version
  (Histogram 0 · 1.00 · 255, sharpening off, CC and curves at zero), then
  one setting changed at a time: Contrast ±30, "Luminosité" ±30, midtones
  0.80 (shown 0.79) and 1.20, Saturation 0 and 30. Measured read only
  with `tools/decode/measure_flexcolor_settings.py`; files and results
  outside the repository.
- Midtones: a power of the output values, the same over the tones;
  field 1.20 → exponent 0.84 (X1 Scan Midtones ≈ +24.4 to +24.9), field
  0.79 → 1.17 (≈ −23.1 to −23.2); the two nearly inverse, while the
  field values are not.
  Their Gray and Gamma are still unknown (no settings block in the TIFFs).
- Contrast ±30: the shape of X1 Scan's S on the TIFF's 2.2 values at
  ±75–81 (rms ≤ 0.007); on the sRGB values X1 Scan uses, ±83–111 with a
  worse fit, beyond its ±100 for the negative (x1-reviewer's catch).
  Luminosité +30 ≈ Exposure +1.2 EV; −30 raises the black point to about
  0.35 instead, which X1 Scan cannot do yet. Saturation 0 is the neutral
  version's own value; 30 ≈ X1 Scan Saturation +21 to +23.
- docs/format-3f.md and docs/hypotheses.md updated; the scales away from
  ±30, the Brightness/Lightness keys and the Gray behind each midtone
  field stay open.

## 2026-12-09: lot 2c, the user's tests of the film fields

- Source: a .fff, its fields in the sidecar .xmp. In the TIFF export, in
  Lightroom and Photoshop: ISO present; the day of the shot shown as the
  capture date at 00:00:00 (hypothesis confirmed); make and model still
  "X1 Scan / Flextight X1" with a camera make alone; no film keyword, no
  roll in Lightroom; the DNG export alike.
- Found in the code: the export wrote the scanner in the TIFF header's
  Make and Model, and with a make alone only `tiff:Make` in XMP (no
  model); an opened 3F did not read its sidecar's film fields again at
  export (only in the session that typed them), so that the tested file
  may have lacked the keyword and the roll altogether. That Lightroom
  reads the header's make before the XMP's, and that it takes no keyword
  from `lr:hierarchicalSubject` alone, are [hypothesis]
  (docs/hypotheses.md).
- Fixed: the camera (a make or a model alone) in the TIFF and DNG
  headers too, UniqueCameraModel kept; the file's and sidecar's film
  fields read again at export; the film keyword's levels also in
  `dc:subject`. End-to-end test from a 3F with its sidecar, reopened,
  exported as TIFF and DNG. Open: the roll as Lightroom's Job Identifier,
  the keyword's hierarchy and a DNG's rendering with the camera's make.

## 2026-12-09: lot 2c, film fields confirmed in Lightroom

- Retest of the exports (commit a7879bf), a .fff reopened, imported into
  an empty Lightroom catalogue: camera "Sony" shown; the film keyword in
  its hierarchy; the roll in IPTC › Job Identifier; the DNG with the
  camera in its header renders as before. The matching hypotheses are
  closed (docs/hypotheses.md); whether `lr:hierarchicalSubject` alone
  would have been enough was not tested and no longer matters.
