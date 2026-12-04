# {icon:base-pipette} Base Pipette

The base pipette measures the clear film base of a negative, the part of the film that received no light. The conversion removes it ([Develop](develop.md#conversion)).

- Key: I. In the tool column, the base pipette and the [grey pipette](tool-grey-pipette.md) share a button, marked with a small triangle: a click takes the pipette shown; holding the button or a right click offers the other. The pointer becomes an empty pipette. The tool is available on a complete image whose film is a negative (Prepare › Original or Develop › Conversion).
- A banner at the top of the image, with the pipette’s icon, says what to do: “Base pipette: click the clear edge of the film · Return finishes · Esc cancels”.
- Next to the pointer, a loupe shows the pixels enlarged, the measured area framed (5 × 5 pixels), and its densities R, G, B.
- “Area not uniform”: the area varies too much (dust, grain, the edge of the image, light beside the film). The click measures it all the same; move a little onto a smooth part of the clear edge for a safer measure.
- Click: the area’s mean becomes the base of the image, in its recipe; Develop › Conversion › Base then shows “Measured”, and the conversion is applied. The pipette stays: each click replaces the measure.
- Return: keeps the last measure; the tool chosen before the pipette comes back. Return and Esc act wherever the keyboard is in the window (except while typing).
- Esc: cancels the measures made since the pipette was taken: the base, and whether the conversion was applied, come back as they were. Another image shown leaves the pipette.
- Measure on the clear edge, between the frames or along the perforations, never on the light passing beside the film nor through the holder’s slits.
- The pipette reads the pixels as scanned, before the conversion. Nothing is sent to the scanner.
- The measured base does not change the positive: Auto's black and white points stretch each channel on its own ([Develop](develop.md#levels)). It is kept in the recipe.
