# Develop

The Develop tab (⌥⌘3) turns the image shown into a positive. Nothing is sent to the scanner, and the master is never changed: the settings go into the recipe, then into an export.

## Conversion {#conversion}

- Film: Positive, Colour negative or B&W negative. Choosing a film applies the conversion to the image shown. Before any choice, the menu shows the film of Prepare › Original, and the image is shown as scanned. Once chosen, the film of Develop stays for the next images: it no longer follows Prepare › Original. For a file opened, check the menu: the film of Prepare › Original says nothing about that file.
- A preview is converted once it is complete; while it runs, or if it stopped, it stays as scanned.
- A negative is converted in densities: the density of each channel, minus that of the film base, then inverted. A B&W negative uses the mean of its three channels.
- Base: the clear film base removed. For now it is estimated from the brightest part of the film, the clear edge when it is in the image; light passing beside the film, perforations and the holder’s slits are left out when they come close to saturation. The row shows “Estimated” and the base’s densities R, G, B. The base pipette comes next.
- Profile: “Neutral (no profile)”. No scanner profile and no film interpretation yet: the scanner’s values are converted as they are. The scanner profile comes in a later version.
- Undo Conversion shows the image as scanned again, a negative as a negative. The film and the base stay in the recipe: Apply Conversion brings the positive back.

## Starting levels {#levels}

- So that the positive can be read before the tone settings of a later version, each channel is stretched between its darkest and its brightest values: 0.1 % of the pixels below black, 0.1 % above white.
- These levels are measured inside the frame (the whole image on a scan, or without a frame), minus a margin of 3 % on each side, so that the film edge does not count. They are provisional: Auto and the tone sliders replace them in a later version.
- A slide is stretched the same way, on its own values.

## On the screen and in the file {#export}

- The image is converted on the graphics processor, in 32-bit floating point, from the 16-bit pixels. On the screen, a reduced copy that matches the zoom is converted, so that a change stays fluid on a large scan.
- Export as TIFF writes the positive, turned, straightened and cropped first, then converted with the same values as the screen.
- Export as DNG stays a negative for now: the conversion is noted in its recipe.
