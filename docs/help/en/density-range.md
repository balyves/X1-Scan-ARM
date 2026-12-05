# Develop: Density range

At the foot of the [Tones](tones.md) section of the Develop tab (⌥⌘2): the range of densities printed, what it clips, and the softening of its ends. Nothing is sent to the scanner and the master is never changed: the settings go into the recipe, then into an export.

## Range {#range}

- Range: the range of densities printed, from black to white, in D above the base (a positive: densities of the film). The number on the right is its width, for example “1.80 D”.
- Drag either handle. By default it is the range [Auto](tones.md#auto) measured; the offsets between the R, G, B channels are kept, for neutrality. Density moves both handles; Whites and Blacks act after, on the rendering.
- The slider spans Auto's range, widened by its width on each side (at least 0.5 D). A selected handle also moves with ← →; the tooltip gives both ends.
- A double-click on “Range” goes back to Auto's; so do Auto and Reset.
- Clipped: the share of the analysis area's pixels the rendering turns black and white, in the channel most clipped: the range, the softening, the tones and the colour count. It follows the handles and the sliders; the same values as under the [histogram](information.md#histogram).
- Soften › Shadows (toe) and Highlights (shoulder): instead of a hard clip, the tones just beyond the range (up to 15 % of its width) roll off into black or white; only those further out then count as clipped.
