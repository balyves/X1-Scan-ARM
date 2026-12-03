# Tones

The Tones section of the Develop tab (⌥⌘2) sets the light and contrast of the converted image. Nothing is sent to the scanner and the master is never changed: the settings go into the recipe, then into an export. The image must be converted: choose a film in [Conversion](develop.md#conversion) first.

## Order of operations {#order}

- X1 Scan always applies the settings in this order: geometry (orientation, angle, frame), conversion (with the [range](#range) and its soft ends), exposure, tone rendering and tone settings, midtones, then colour and output.
- Without any setting, the image is exactly the conversion's: a recipe written before these settings looks as it did.

## Auto {#auto}

- Auto measures the black and white points of each channel on the analysis area (the frame, less the bands outside the film and the [margin](develop.md#margin)): 0.1 % of the pixels under black, 0.1 % above white, by default. These shares are set in Settings › Develop (advanced).
- These points are always measured, from the conversion on: right after it, Auto has nothing to change.
- The Auto button, in the section's title row, applies the shares of Settings › Develop to the image shown and puts back to 0 everything that moves the black and white points: Exposure, Density, the [range](#range), Whites and Blacks. The rendering, Contrast, Highlights, Shadows, Midtones and Soften stay.
- For a few seconds the status bar says what Auto did, with the shares used, or “already applied” when there was nothing to change.
- Changing a share in Settings › Develop measures the image shown again at once, its other settings untouched. Edit › Undo (⌘Z) in the main window puts the image back; the setting stays. Every new conversion takes these shares; other images keep those they were rendered with until Auto is clicked.

## The settings {#settings}

- Exposure: −2 to +2 EV, a gain on light, before the rendering curve. +1 EV doubles the light; what goes past white is clipped. Not to be confused with Information › [Scan exposure](information.md#exposure), which measures the part of the sensor’s range the preview uses.
- Rendering: the tone curve applied after the inversion, the same for every film. Linear (the default) keeps the conversion as it is; Standard adds a gentle S; Contrasted a stronger S; Soft flattens the curve. The ‹ › arrows next to the menu go to the previous or next rendering without opening the menu.
- Density: −0.50 to +0.50 D. Moves the range of densities printed, as a print exposed more or less: higher, the image is denser (darker).
- Contrast: −100 to +100. Steepens or flattens the middle of the curve; black, middle grey and white do not move.
- Highlights and Shadows: −100 to +100. Brighten or darken the light tones (most around three quarters) or the dark tones (most around one quarter), without moving white or black.
- Whites: positive, the lightest tones become white (clipped); negative, white becomes a light grey. Blacks: positive, black becomes a dark grey; negative, the darkest tones become black (clipped). Up to 10 % of the scale at ±100.
- Midtones: −100 to +100, a strict gamma on light (γ 0.50 to 2.00): black and white stay, the midtones brighten (positive) or darken. The tooltip gives the gamma.

## Density range {#range}

- Range: the range of densities printed, from black to white, in D above the base (a positive: densities of the film). The number on the right is its width, for example “1.80 D”.
- Drag either handle. By default it is the range [Auto](#auto) measured; the offsets between the R, G, B channels are kept, for neutrality. Density moves both handles; Whites and Blacks act after, on the rendering.
- The slider spans Auto's range, widened by its width on each side (at least 0.5 D). A selected handle also moves with ← →; the tooltip gives both ends.
- A double-click on “Range” goes back to Auto's; so do Auto and Reset.
- Clipped: the share of the analysis area's pixels the range turns black and white, in the channel most clipped. It follows the handles.
- Soften › Shadows (toe) and Highlights (shoulder): instead of a hard clip, the tones just beyond the range (up to 15 % of its width) roll off into black or white; only those further out then count as clipped.

## Undo and reset {#undo}

- A double-click on a slider's name puts it back to its default.
- The Reset button, in the section's title row, puts every tone setting back to its default.
- Edit › Undo (⌘Z) undoes each setting, a slider drag in one step, Auto and Reset too; ⇧⌘Z redoes them. A change of the framing, of the film or of the image empties the history, as for the framing's reset.
- The tone settings stay from one preview to the next and to the scan, as the conversion does; an opened file keeps those of its recipe.

## On screen and in the file {#export}

- The tones are computed by the graphics processor, in the same pass as the conversion, for the screen and the export: the TIFF and the positive DNG hold the same values as the screen ([Develop](develop.md#export)).
