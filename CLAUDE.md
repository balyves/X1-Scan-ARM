# CLAUDE.md

Instructions for Claude Code working in this repository.

## Project

X1-Scan-ARM: open-source software to drive a **Hasselblad Flextight X1** film
scanner from modern macOS (Apple Silicon). FlexColor 4.8.13, the original
software, is 32-bit and stopped working after macOS 10.14 Mojave.

The protocol is being decoded from captures of FlexColor on a real X1. Read
`docs/journal.md` first, then `docs/protocol.md`. Every statement in the docs
is marked **[confirmed]** or **[hypothesis]**: keep that discipline, and
never present a hypothesis as fact.

Scope: **Flextight X1 only**. Other Flextight / Imacon models are out of scope.

## Language

- Talk to the user in **French**.
- Code, comments, commit messages and documentation in **English**.

## Hard rules

1. **No Hasselblad material in the repository**: no FlexColor binary,
   firmware, FPGA bitstream, film profile, setup file or excerpt of their code.
   Describing behaviour observed in captures or static analysis is fine.
   FlexColor presets (.xml) and 3F settings blocks (tag 50457) never enter
   the repository, not even as test fixtures or excerpts: tests build their
   property lists from dictionaries written in the test code (lot 4;
   `x1-check` refuses the keys `ImageSetting`, `ImageSettings`,
   `ImageCorrection` and `ImageDescription` written as XML keys, in any
   file). Key names
   and value ranges may be described in `docs/format-3f.md`.
2. **No personal data**: no scanner serial number (use `FX1xxxxxxx`), no
   client or studio names, no IPTC credits from scan files, no capture logs or
   raw image files (one exception: the eight holder code lines of
   `tests/fixtures/holders/holder-code-lines.json`, docs/decisions.md, "Film
   holders"). One exception for names: the name of the icon's copyright
   holder, **only** in `LICENSE` (its copyright line,
   `Copyright (c) 2026 <holder>`, part of the standard MIT text),
   `LICENSE-ICON`, the licence section of
   `README.md`, the app's copyright line (Info.plist / About:
   `project.pbxproj`, `InfoPlist.xcstrings`) and the icon files of
   `app/X1Scan/Icon/`; everywhere else, write "the icon's copyright
   holder" (docs/decisions.md, "Application icon"). Check before every
   commit.

   Screenshots of the interface show only X1 Scan's own windows, never the
   whole screen nor the whole menu bar: other windows and status icons may
   show the user's private data (user's decision of 2026-11-21). Prefer
   the debug snapshots on the virtual X1 (`-StartupSource virtual`; serial
   always masked); a `screencapture -o -l <window id>` capture must not
   show an unmasked serial, a client's film or a private path. Written
   outside the repository (`~/X1-captures/ui/<date>/`).

   Never drive the interface of any application, X1 Scan included, also
   an instance launched for a test (user's decision of 2026-11-29): no
   clicks, keystrokes or synthetic events, no window or menu control
   through AppleScript, System Events, the accessibility API or
   `CGEvent`. Allowed: launching an app (`open`, a binary with arguments,
   the debug snapshot options), other commands that send no event to an
   interface (build, tests, `defaults`, `screencapture -l` with a window
   id read from `CGWindowListCopyWindowInfo`), and `kill` on a process the
   agent launched itself; quitting any other instance is left to the
   user. On 2026-11-28, keystrokes meant for a test instance reached the
   user's own instance and terminal.
3. **Licence**: the project is MIT, except the application icon
   (`app/X1Scan/Icon/`, `LICENSE-ICON`; docs/decisions.md, "Application
   icon"). `LICENSE` stays the standard MIT text, unchanged except its
   copyright line (rule 2), so that GitHub recognises it; the icon's
   exclusion is stated in `LICENSE-ICON`, the README's licence section and
   the About panel. Do not copy code from GPL projects
   (notably eigenshell/flextight-shenanigans). Their documentation can be
   read as a reference; the code must be our own.
4. **Scanner safety**:
   - Read-only commands may be used freely. They are exactly those allowed
     by `CommandPolicy.readOnly`
     (`X1Kit/Sources/X1Transport/CommandPolicy.swift`): each CDB must match
     byte for byte, with its length, one captured from FlexColor or sent by
     `tools/x1probe` to a real X1 (TEST UNIT READY, REQUEST SENSE).
     - 0x00 TEST UNIT READY `00 00 00 00 00 00` (no data);
     - 0x03 REQUEST SENSE `03 00 00 00 12 00` (18);
     - 0x12 INQUIRY `12 00 00 00 60 00` (96);
     - 0x4D LOG SENSE, page 0x30 only: `4d 00 30 00 00 00 00 00 34 00` (52);
     - 0x5A MODE SENSE `5a 00 PP 01 00 00 00 LL LL 00`, only the captured
       pages and lengths: 0x20 (34), 0x21 (12, 100), 0x23 (12, 60),
       0x24 (32), 0x25 (24), 0x26 (56), 0x27 (20), 0x29 (14);
     - 0xD3 status / sensors `d3 00 00 00 02 00` (2);
     - 0xDF scanner state `df 00 00 00 02 00` (2);
     - 0xEE register, bank 1, addresses 0x04-0x19 only:
       `ee 00 00 00 01 AA 00 00 01 00` (1).

     Any other page, length, register or CDB byte counts as a command not
     seen in a capture (next point). See `docs/decisions.md`, "Read-only
     guard".

     `tools/x1probe` sends a subset of these reads (no 0xDF, no page 0x20, no page 0x24,
     only the longest read of pages 0x21 and 0x23).
   - **Any command that moves the scanner or changes its state** (0x24, 0xF0,
     0xE4, 0x1B, 0xDB, 0xCF, 0xD2, 0xE0, 0x55, 0x3B, or anything not seen in a
     capture) requires the user's **explicit approval before running**, must
     reproduce byte for byte a sequence captured from FlexColor, and must
     stop at the first unexpected status or response. In the app, the only
     path for such commands is `IOKitTransport(capturedSequence:)`, created
     in `AppModel.swift`.
   - **One exception to "byte for byte", for the scan only** (user's
     decision of 2026-11-17, docs/decisions.md, "Real X1: scan"): the
     target position (bytes 50-51) of the window right before `1b 00 08 06
     01 00` carries the position read on page 0x20 just before, as FlexColor
     does, only if it is within 16 395 to 17 227: 16 651, 16 907 and 16 971
     (FlexColor's 2 000 ppi scans of `scan-sequence-2000ppi*.json`) ± 256;
     essai-I's 16 331 (a 1.0 × 3.0 cm frame) is outside, by the user's choice
     (decision of 2026-11-19, `ScanScript.focusPositionRange`); otherwise the
     scan stops before that window. Later page 0x20
     reads are compared with the position sent (tolerance 256). Every other byte of
     every command stays the captured one, and the guard
     (`CapturedSequenceGuard.scan`) accepts no other difference. The 0xDF
     state `00 06` is accepted only as the wait after that command, in the
     scan script.
   - Never guess parameter values for positions, motors or exposure.
5. **Instructions involving the scanner**: at every step, state explicitly
   the required state of the **X1 (on / off)** and of **FlexColor
   (open / closed)**. Only one program can open the scanner at a time.
6. **Git**: never force-push. Show `git status` and a summary of the diff
   with every push. The shared scheme
   `app/X1Scan.xcodeproj/xcshareddata/xcschemes/X1Scan.xcscheme` carries
   the user's local changes (user's decision of 2026-12-06): leave it
   modified in the working tree, never stage, commit or restore it (stage
   files by name, never `git add -A` or `commit -a`), and do not ask about
   it. Who decides the push (user's decision of 2026-11-19):
   - documentation (`docs/`, `README.md`), the journal and fixtures
     (`tests/fixtures/`): push without waiting, once an `x1-reviewer` pass
     has no "Bloquant" item; except the fixtures the app replays on the
     real X1 or builds its guards from (`preview-sequence.json`,
     `preview-sequence-cold.json`, `scan-sequence-2000ppi.json`) and the
     sections of `docs/decisions.md` that set scanner safety (read-only
     guard, "Real X1: …", tolerances, position ranges): those follow the
     next point;
   - code that talks to the scanner (the runner, the guards, the sequences
     and scripts, the window calculator, the transport) and the files
     above: the user's approval before every push;
   - anything else, and any change to these rules (`CLAUDE.md`, the
     subagents' instructions in `.claude/agents/`): the user's approval
     before push.

   After every push (whoever decided it), find the CI run of the pushed
   commit (`gh run list --commit <sha>`), follow it to its end (`gh run
   watch <id> --exit-status`) and give its result in the report (user's
   decision of 2026-11-20); a failure is analysed (`gh run view <id>
   --log-failed`) and its cause reported.
7. **Review before every commit**: run the `x1-reviewer` subagent
   (`.claude/agents/x1-reviewer.md`) on the changes, and show the user its
   full report together with `git status` and the diff summary. Fix or
   discuss every "Bloquant" item before committing. Number of passes: one
   for documentation (if it has a "Bloquant" item: fix it and run one more
   pass, or give it to the user); at most two for code that talks to the
   scanner (points still open after the second pass go to the user, and
   nothing is pushed until the user decides). For interface changes,
   run the `x1-ui` subagent as well and show its opinion. Exception (user's
   decision of 2026-11-25): an interface fix that touches no file talking
   to the scanner (rule 6's list) gets one `x1-ui` pass and no
   `x1-reviewer` pass; the rule 2 check before the commit is still due. The pre-commit hook
   (`tools/git-hooks`, install with `git config core.hooksPath
   tools/git-hooks`) and the X1Kit CI workflow are additional checks, not a
   substitute.
8. **Swift for the CI** (user's decision of 2026-11-20): the CI builds
   with an older Xcode than the development Macs (macOS 26 Tahoe): Xcode
   26.5 (Swift 6.3), pinned in `.github/workflows/x1kit.yml`, against
   Xcode 27 (Swift 6.4) locally. Its type checker gives up on long
   expressions that build fine locally. Write long expressions, in tests especially (closures building
   arrays, literals mixing conversions and arithmetic), with typed
   intermediate variables and typed closure parameters.

   X1ScanCore's suite runs optimised by default, locally as in the CI
   (user's decision of 2026-12-06): `swift test -c release -Xswiftc
   -enable-testing` in `app/X1ScanCore` (about 20 s, plus about 2 minutes
   to build). `swift test` in Debug (about 10 minutes, the model's tests
   rendering on the CPU) only when needed, e.g. to debug a test.

## Reports to the user

Every report has a fixed form:

1. **Décisions qui vous attendent**: numbered, first (or "aucune").
2. **État**: commit (hash) or not, pushed or not (and after a push, the
   CI result), X1 touched or not.
3. **Détail**: short.

No wide tables (they are cut in the terminal): lists instead.

## Machines

- A reference Mac on **macOS 10.14 Mojave** with FlexColor 4.8.13 and the X1,
  used for captures (`tools/capture/cap3.py`, lldb, i386).
- Current Macs on **macOS 26 Tahoe** (Apple Silicon) for development and
  production. Apple removed FireWire in Tahoe; the X1 works there through
  the ASFireWire DriverKit driver (beta; complete preview with 0.6.0 on
  2026-11-16).

Details about the user's machines are kept in `CLAUDE.local.md`, which is
not committed.

The user is not always next to the scanner. Do not assume hardware is
available; ask.

## Repository layout

- `docs/`: protocol, hardware chain, FlexColor internals, 3F format, journal,
  open hypotheses (`hypotheses.md`); `docs/help/fr` and `docs/help/en`: the
  built-in help's Markdown pages (the only source of the help text).
- `tools/x1probe/`: read-only probe (C, IOKit SCSITaskUserClient).
- `tools/capture/`: lldb capture script for FlexColor on Mojave, and its
  converter to fixtures.
- `tests/fixtures/`: FlexColor captures (anonymised; of image data, only the first
  64 bytes of each read, except the eight holder code lines of
  `holders/holder-code-lines.json`, user's decisions of 2026-11-18).
  `preview-sequence.json` (warm, after earlier previews) is replayed by the
  virtual X1; `preview-sequence-cold.json` (right after power-on, without
  its page 0x28 read) and `preview-sequence.json` are the two sequences
  sent to the real X1; `preview-sequence-warm-2.json` is a
  second warm preview; `scan-sequence-1000ppi.json`, `-2000ppi`, `-3200ppi`
  are a preview then a scan each (docs/protocol.md §12), replayed only by
  the simulator in tests; `scan-sequence-2000ppi-twice.json` (two scans
  without a preview between them), `preview-sequence-warm-3` to `-5` and
  `holders/` (one preview per holder, and the holder code lines, §13)
  document FlexColor; tests read `-warm-3` to `-5` and the code lines;
  `scan-windows-2026-11-18.json` and `-19.json` (windows and positions only,
  of the part G, H and I captures) are read by `ScanWindowRulesTests` (§9,
  "Window rules"). See `tests/fixtures/README.md`.
- `tools/decode/`: preview and scan decoders (Python, numpy, Pillow;
  `decode_scan.py --compare` also needs tifffile).
- `X1Kit/`: Swift package (transport, protocol, preview sequence, image,
  scan decoding in `X1Image/ScanDecoding.swift`, holder code in
  `X1Image/HolderCode.swift`); `swift test` runs against
  the simulator, never against a real scanner. `X1Geometry`: the window
  calculator and its guard, simulator only, rule 4 unchanged (no
  dependency, not in the X1Kit product: nothing in the app or the
  transport can reach it; docs/decisions.md, "Window calculator").
- `app/`: macOS application. `X1Scan.xcodeproj` and `X1Scan/` (AppKit
  shell, SwiftUI settings panel and tool column, String Catalog; `Icon/`:
  the app icon, its two SVG layers and the Icon Composer document,
  not under the MIT licence: `LICENSE-ICON`), `X1ScanCore/` (models and view
  models, plus the reusable views of the compact settings panel in `UI/`,
  `swift test`; `Geometry/`: the recipe, orientation, crop, straightening
  and Lanczos rendering of exported files, on pixels already received,
  never sent to the scanner; `Issues/`: the error catalogue, presentation
  only; `Discovery/`: discovery mode's sample film; `Installation/`: the
  installation check's detection, from the I/O Registry read only, no
  device opened, no command; docs/decisions.md, "Installation check").
  `X1Scan/Help/`: the help window; `X1Scan/Issues/`: the error messages; `X1Scan/Discovery/`: the
  banner; `X1Scan/Sample/`: the place of discovery mode's future photograph
  (README only). Discovery mode runs on the virtual X1 and opens no
  transport to a real X1; the presence check (`ScannerPresence`,
  `cx1_find`) only looks up the I/O Registry. The preview runs on the
  virtual X1; on the real X1, only FlexColor's captured preview (cold or warm, chosen by the first page
  0x20 read), behind the hidden setting `EnableRealPreview`, a confirmation
  before every run and `CapturedSequenceGuard` built from both captures
  (docs/decisions.md, step 4 and "Real X1: cold or warm sequence").
  Scan: FlexColor's 2 000 ppi scan session (`ScanScript`), on the virtual
  X1, and on the real X1 behind the hidden setting `EnableRealScan`, after a
  complete real preview, with a confirmation and `CapturedSequenceGuard.scan`
  (docs/decisions.md, "Real X1: scan"). Otherwise the real X1 is only read.
- `tools/git-hooks/`: `x1-check` (serial numbers, scan and firmware files, size,
  commit messages), run by the pre-commit and commit-msg hooks and by the CI.
- `.claude/agents/x1-reviewer.md`: pre-commit review subagent.
- `.claude/agents/x1-ui.md`: read-only review of interface changes against
  `.claude/skills/compact-settings-panel/SKILL.md` (settings panel conventions).
- `.github/workflows/x1kit.yml`: CI, runs `x1-check` on every pushed commit, builds
  X1Kit and runs its tests, tests X1ScanCore and builds the app.

Captures and raw files stay outside the repository (see `.gitignore`).

## Built-in help

Every batch that adds or changes a feature updates its help page(s) in
docs/help/fr and docs/help/en; x1-ui checks it. These Markdown pages are
the only source of the help text (docs/decisions.md, "Built-in help").

## When something new is learned

Update `docs/protocol.md` (with [confirmed] / [hypothesis]) and add a dated
entry to `docs/journal.md`. Keep `docs/hypotheses.md` up to date: one line
per open [hypothesis] (statement, missing evidence, capture that would
settle it); remove the line when it is confirmed or refuted.
