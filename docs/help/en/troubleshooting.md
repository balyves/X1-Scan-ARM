# Troubleshooting

Every error message of X1 Scan has a “Help” button. It opens the entry of the same name here. These entries add to the message: when the case happens, and what it means.

A safety check may stop the scanner. This is on purpose: it protects the device as soon as a response differs from what is known. The message says what to do.

The “Details” part of a message holds the technical text. “Copy Details” copies it for a bug report. For the real X1, the log in the X1-captures folder of your home folder keeps all the details too.

## Access to the X1 {#access}

### No X1 found {#no-scanner}

- The Mac sees the X1 only when it is on, connected and recognised by the FireWire driver.
- On macOS 26 Tahoe, this driver is ASFireWire. Without it, the X1 stays invisible, even when on.
- USB to FireWire adapters do not work. See [Hardware and connection](hardware.md).
- The message’s “Check Installation…” button shows what is missing: see [Checking the installation](hardware.md#installation).
- Without a scanner, you can try the application in [discovery mode](discovery.md).

### The X1 is busy {#scanner-busy}

- Only one program at a time can open the scanner.
- FlexColor keeps the scanner as long as it is open. Quit it completely.

### This scanner is not an X1 {#not-an-x1}

- X1 Scan reads the scanner’s identity first. If it is not a Flextight X1, it stops there.
- Other Flextight models are not supported.

### The X1 could not be read {#scanner-read-failed}

- Reading only sends requests for information. Nothing moves.
- Switch the X1 off and on, then try again.
- If it happens again, the “Details” part gives the code to add to a report.

### The X1 no longer answers {#disconnected}

- A cable that moves, an adapter not pushed in, or a power cut can break the exchange.
- After a cut during a preview or a scan, the X1 must be switched off and on again.

### The X1 did not answer in time {#scanner-timeout}

- Every command has a time limit. A command without an answer stops the operation.
- The usual causes are the adapter chain or the cable.

## Starting a preview or a scan {#start}

### Reference sequences missing {#capture-missing}

- X1 Scan drives the real X1 only with validated sequences, shipped in the application.
- If they are missing, the application is incomplete. Nothing is sent to the scanner.

### The log could not be created {#log-failed}

- Every session on the real X1 is written to a log, in the X1-captures folder.
- It is a safety measure: without a log, X1 Scan sends nothing.

## Safety checks {#safety}

A safety check compares every command and every response with a validated sequence. At the first difference, it stops everything. The scanner is not necessarily broken: the stop is on purpose, to protect it.

After a stop by a safety check, switch the X1 off and on again before starting again, unless the message says otherwise.

### Command refused {#guard-refused}

- The blocked command was never sent.
- This points to a problem in X1 Scan. A bug report with the details helps to fix it.

### Unexpected state {#unexpected-state}

- During a sequence, the scanner reports its state regularly. An unexpected state stops the sequence.
- The cause is not known from the state alone. The “Details” part gives the state received.

### Waited too long {#state-timeout}

- The scanner had to reach a state within a time limit. It did not.
- If the holder may have moved, check that it is fully in.

### Unexpected position {#position-out-of-tolerance}

- X1 Scan checks the carriage’s position at several moments.
- A difference that is too large stops the sequence before the next movement.

### Position out of range {#position-out-of-range}

- Before focusing, the position read must stay within a validated range.
- Switch the X1 off and on, then run a complete preview before scanning.

### Carriage position {#carriage-position}

- Before placing the carriage for the preview, X1 Scan checks its position.
- If it is not the expected one, the preview stops before the carriage is positioned.

### Unknown starting state {#start-state-unknown}

- X1 Scan knows two starting states: right after power-on, and after earlier use.
- Here, neither matched. Only reads, the startup command and the session start were sent: no window, mode or image.

### Preview needed {#scan-needs-preview}

- A scan always follows a complete preview, with no restart in between.
- After restarting the X1, run a preview first.

### Line counter {#line-counter}

- The scanner’s line counter must always move forward.
- Going back stops the sequence.

### Unexpected response {#unexpected-response}

- The scanner returned a status, a length or a content other than the validated sequence’s.
- The “Details” part gives the step and the value received.

## Stop {#stop}

### Stopped on request {#stopped-by-user}

- Stop (⌘. or Esc), a change of source or quitting the application stop the running sequence.
- Once scanning has started (first SCAN), X1 Scan sends the stop command and waits for the scanner to be ready.
- On the real X1, the message says whether the X1 must be switched off and on.

### The stop sequence did not complete {#stop-incomplete}

- The scanner did not confirm it was ready after the stop command.
- Start nothing else before switching it off and on again.

## The image, by symptom {#image}

Symptom, probable cause, remedy. These entries concern the conversion and its settings ([Develop](develop.md), [Tones](tones.md), [Colour](color.md)). Always start with Auto, in the Tones title row.

### Orange edges or a washed-out image {#orange}

- Cause: the film edge, or light passing beside the film, is inside the measured area: the starting levels are stretched on it.
- Remedy: raise the [margin](develop.md#margin), or draw a frame inside the image (Crop). On a scan the frame does not apply: raise the margin.

### Flat image, no contrast {#flat}

- Cause: the range is wider than the image (an edge, a perforation or stray light in the measured area), or the Soft rendering is chosen.
- Remedy: Auto; then narrow the [range](density-range.md) until a slight clip (“Clipped” around 0.1 %), choose the Standard or Contrasted rendering, or raise Contrast. If an edge is the cause, raise the [margin](develop.md#margin).

### Blocked highlights {#blocked-highlights}

- Cause: the range's white end is too low, Exposure or Whites are too high; “Clipped” shows a high share of white.
- Remedy: move the range's white handle out (see [range](density-range.md)), lower Exposure or Whites, or tick Soften › Highlights; negative Highlights brightens the light tones less.

### Blocked shadows {#blocked-shadows}

- Cause: the range's black end is too high, or Blacks is negative; “Clipped” shows a high share of black.
- Remedy: move the range's black handle (see [range](density-range.md)), tick Soften › Shadows, or raise Shadows; positive Blacks gives a softer black.

### Colour cast on a colour negative {#colour-cast}

- Cause: Auto stretches each channel on its own; a scene dominated by one colour (sky, foliage) is pulled towards grey, and the film edge in the measured area shifts the colours.
- Remedy: raise the margin so that the edge leaves the measured area; then the [grey pipette](tool-grey-pipette.md) (key N) on a grey of the scene, or the [C/M/Y balance](color.md#balance): Global first, then Highlights, Midtones or Shadows if the cast changes with the luminance.

### Colour cast on a black and white image {#bw-cast}

- Cause: with B&W negative the image is grey by construction; a cast comes from the colour (a C/M/Y balance or a saturation set) or from a wrong film (Colour negative instead of B&W negative).
- Remedy: check Film in [Conversion](develop.md#conversion); put the colour back to neutral (Reset, in the Colour title row), or lower Saturation to −100 for a strict grey. A slight tint is made with the C/M/Y balance.

### The histogram does not move with the settings {#histogram-still}

- Cause: the histogram shows the image analysed (“Analysed” chosen), or the image is not converted; it may also still be computing right after a preview.
- Remedy: choose “Rendered” under the [histogram](information.md#histogram); convert the image in [Conversion](develop.md#conversion). The zoom never changes it: it counts the whole frame.

### No values under the pointer {#no-values}

- Cause: the conversion has just changed and the image is still being measured, or the pointer is outside the image.
- Remedy: wait a moment; the values of [Measures](information.md#measures) and of the densitometer come back as soon as the measure is done.

## Image and files {#files}

### The image could not be decoded {#decoding-failed}

- The scanner finished its sequence. Only turning the lines into an image failed.
- The X1 does not need a restart.

### No export folder {#no-export-folder}

- See [Folder](output.md#folder).

### Export folder not found {#export-folder-missing}

- An external disk or a network volume disconnected, or a renamed folder, give this message.

### The file could not be written {#write-failed}

- An existing file is never overwritten: that is not the cause.
- After a scan, the image stays shown: “Choose Another Folder…” saves its master elsewhere.

### The disk is full {#disk-full}

- The free space is not checked before the scan: this message comes when writing fails, after a scan or an export.
- If writing fails after the scan, the image stays shown: “Choose Another Folder…” saves its master in the folder you choose, without scanning again. The panel opens on Pictures (or the Desktop). That folder becomes the export folder.

### Cannot write to the export folder {#export-folder-unwritable}

- Possible causes: a protected folder, a read-only disk, a network volume (NAS) that no longer responds or refuses a write operation.
- On some network volumes, the master is written in another way than on a local disk. It never replaces an existing file.
- A disconnected network volume gives “Export folder not found” instead.
- Before a scan, X1 Scan checks that the folder can be written to.

### The file could not be opened {#file-unreadable}

- File › Open… reads a master DNG written by X1 Scan, and the pixels of FlexColor 3F files (.fff, .3f).
- The Open panel offers .dng, .fff and .3f files only. A DNG from a camera (a mosaic) or a compressed 3F is refused with this message.
- The “Details” part says what the file contains that X1 Scan does not read.

### No holder, or holder not supported {#holder-missing}

- This message is planned for a later version. X1 Scan does not detect the holder yet.

### Unexpected error {#unknown}

- A case X1 Scan does not know yet.
- The “Details” part holds everything useful for a bug report.

### FlexColor archive: the image differs from FlexColor {#flexcolor}

- No question when opening a 3F: an X1 Scan recipe already lies next to the file (it decides), the 3F has no settings, or Settings › Develop › FlexColor Files is on Never.
- Lighter or darker than in FlexColor: FlexColor’s contrast, brightness and lightness are not taken yet (“Not applied” in Develop › Conversion); set Tones by hand.
- Different colours on a colour negative: FlexColor also applied a film curve and a CC correction, not taken ([Re-opening a FlexColor archive](flexcolor.md#differences)).
- Range and Density have no effect: FlexColor’s levels are on; switch them off in Develop › Conversion.
- The Preset menu is empty: no preset imported yet (File › Import FlexColor Presets…), or the files chosen were presets of a single tool (the import report says “Skipped”).
- A preset seems to have no effect: its levels are close to the image’s own, or the FlexColor Levels checkbox is off. Its CC correction and curves are not applied (“Not applied” under the levels).
- A preset’s name shows “(not imported)”: the recipe comes from another Mac; import the same presets here to choose its neighbours.
- A file is missing after Export FlexColor Files…: it is listed in the report (“Not exported”) with the reason; a 3F that cannot be read opens neither with File › Open….
