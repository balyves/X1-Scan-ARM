# Prepare: Original, Framing and Scan

The Prepare tab (⌥⌘1) describes the original and the framing of the image, and sets the scan.

## Original {#original}

### Film {#film}

- Choose the type of film: Positive, Colour negative or B&W negative.
- It is the film of the image shown: the same value as Develop › Conversion › Film. Choosing one converts the image ([Develop](develop.md)).
- For a preview or a scan, the choice is also saved: every new preview takes it. An opened file keeps its own film, in its recipe.
- Nothing is sent to the scanner.

### Holder {#holder}

- Choose the holder that is in the scanner.
- Only the holders ticked in Settings › Holders appear.
- The {icon:more} button on the right opens Settings › Holders. You can add a custom holder there.

## Framing {#framing}

Framing changes the display and the export. It never changes what the scanner scans.

On a scan, the frame is not applied: the scan always covers the same fixed area for now. The orientation and the angle are applied; the frame drawn on the preview is not shown and not exported. A message in the Framing section says so.

### Orientation {#orientation}

- The small frame on the left shows the state: turned or not, mirrored or not.
- {icon:rotate-left} Rotate 90° Counterclockwise (⌘[), {icon:rotate-right} Rotate 90° Clockwise (⌘]) and {icon:mirror} Flip Horizontal.
- The same commands are in the Image menu.
- The frame and the angle follow the image.

### Proportions {#proportions}

- Free, Original (those of the image), common formats, or Custom….
- The {icon:swap-proportions} button next to it swaps width and height (key X while cropping).
- The lock {icon:lock-open} keeps the proportions; closed {icon:lock-closed}, they are locked: the frame keeps its shape while it is resized.

### Angle {#angle}

- Fine rotation of the image, in degrees, up to ±45°, to the tenth of a degree: Angle field, [Rule](tool-rule.md), recipe and DNG export. The slider sets it by eye.
- Type a value (“1.3” or “1,3”), then press Return (or Enter) to apply it. The keyboard then goes back to the image.
- “−3” and “3°” are understood.
- With the Crop tool or the Rule, the ← → arrows go to the next whole degree. With Shift, to the next multiple of 5°.

### Straighten {#straighten}

- “Rule” chooses the [Straightening Rule](tool-rule.md).
- “Auto (Edges)” will come in a later version.

### Frame grid {#crop-grid}

- The grid shown inside the frame while cropping: None, Thirds, Fine Grid or Centre Cross.
- “Tint” sets the colour and opacity of the grid lines, as the [Grid](tool-grid.md) menu does. Display only.

### Constrain to image {#constrain}

- Keeps the frame entirely inside the turned image, with no empty corners.

### Reset Framing {#reset}

- The {icon:reset} button on the Framing title row puts the orientation, proportions, angle and frame back to the original.
- Edit › Undo (⌘Z) cancels it, as long as nothing else has changed.

### Done {#done}

- While cropping, “Done” (Return) keeps the changes and goes back to the previous tool.
- Esc cancels the changes made since cropping started.

## Scan {#scan}

The Scan section, the last one of the Prepare tab, sets the resolution and the scale, and shows the sizes. Folded, it shows the resolution and the scale next to its title.

### Resolution {#resolution}

- The scan resolution, in pixels per inch (ppi).
- It is saved. For now the scan stays at 2 000 ppi.

### Scale {#scale}

- The size of the output relative to the input, in percent.
- It is saved. It will be applied in a later step; until then the Output size does not include it.

### Input and Output {#sizes}

- Input: the pixels of the image under the frame, or of the whole image.
- Output: the size of the file an export would write, in square pixels (see [Export](export.md#export)).

### The Scan button {#scan-button}

- The “Scan” button is at the bottom of the panel, next to “Preview”. Also: Scanner › Scan… (⇧⌘R).
- An [export folder](output.md#folder) is needed first.
- Today the scan replays FlexColor’s 2 000 ppi scan, with its frame. The panel’s frame does not change the area scanned, and is not applied to the scan received: see [Framing](prepare.md#framing).
- “Stop” (⌘. or Esc) stops it.
- At the end, the [master DNG](master.md#master) is saved in the export folder, with its recipe.
