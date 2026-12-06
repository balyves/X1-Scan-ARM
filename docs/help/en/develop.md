# Develop

The Develop tab (⌥⌘2) turns the image shown into a positive, then sets its [tones](tones.md). Nothing is sent to the scanner, and the master is never changed: the settings go into the recipe, then into an export.

## Conversion {#conversion}

- Film: Positive, Colour negative or B&W negative. It is the film of the image shown, the same value as Prepare › Original › Film. Choosing a film, in either place, applies the conversion to the image shown; before any choice the image is shown as scanned. Every new preview takes the film of Prepare › Original; an opened file keeps the film of its recipe. Without a film in its recipe (a 3F, a file without recipe), the menu shows Prepare’s film and the image stays as scanned until a choice.
- A positive DNG exported by X1 Scan opens as a positive: its recipe says the conversion is already done.
- A preview is converted once it is complete; while it runs, or if it stopped, it stays as scanned.
- A negative is converted in densities: the density of each channel, minus that of the film base, then inverted. A B&W negative uses the mean of its three channels.
- Base: the clear film base removed. Measured with the [base pipette](tool-base-pipette.md) (I) on the clear edge: the row shows “Measured”. Until then it is estimated from the brightest part of the film, the clear edge when it is in the image; light passing beside the film, perforations and the holder’s slits are left out when they come close to saturation: the row shows “Estimated”. Then come the base’s densities R, G, B.
- Profile: “Neutral (no profile)”. No scanner profile and no film interpretation yet: the scanner’s values are converted as they are. The scanner profile comes in a later version.
- FlexColor: shown when FlexColor settings were taken from a 3F. The Levels checkbox, the Black/White and Grey points of each channel, and the list of settings not taken. See [Re-opening a FlexColor archive](flexcolor.md#levels).
- Preset: a FlexColor film preset imported (File › Import FlexColor Presets…), by brand then film; None gives back the settings from before. Points: the black and white points of a film that has several presets, with ‹ ›. See [Film presets](flexcolor.md#presets).
- Undo Conversion shows the image as scanned again, a negative as a negative. The film and the base stay in the recipe: Apply Conversion brings the positive back.

## Black and white points (Auto) {#levels}

- Each channel is stretched between its black and white points, measured by Auto: 0.1 % of the pixels below black, 0.1 % above white, by default (Settings › Develop). The [Tones](tones.md) section then sets the light and contrast.
- With FlexColor levels on, they set the black and white instead of Auto ([FlexColor levels](flexcolor.md#levels)).
- These points are measured inside the frame (the whole image on a scan, or without a frame), minus the bands outside the film and the analysis margin on each side ([Margin](#margin)), so that the film edge does not count.
- A slide is stretched the same way, on its own values.
- Because each channel is stretched on its own, the base does not change the positive: its densities are a constant per channel, which the stretch takes away. Anchoring black on the base was tried and left out: on real negatives it made the shadows less neutral.

## Margin {#margin}

- Margin (Develop › Conversion): the share of the frame left out on each side by the automatic measures, 0 to 10 %, 3 % by default. It is saved in the recipe.
- Before the margin, X1 Scan leaves out on its own the bands outside the film along the edges (the holder’s mask, light passing beside the film): a band uniform from the edge, then a clear jump. On a negative, pixels near saturation and opaque pixels are left out too. A small margin is then enough. The search also runs inside a frame you draw: a uniform dark sky above a bright horizon may be left out of the levels.
- The clear edge serves the base, never the levels: if a film edge still shows in the measured area, raise the margin until it leaves it.

## Roll {#roll}

- “Apply to the Roll” keeps the base of the image shown for the roll named in Settings › Export › Roll. The next previews and scans of that roll without a base of their own take it: the Base row then shows “From the roll”. A file opened never takes it.
- A new preview forgets the base measured on the previous frame, and takes its roll’s if one was applied. A scan keeps the measured or applied base of its preview.
- The button is disabled without a roll name, or while the conversion is not applied. A base stays with its roll name, also on another day: rename the roll for another film. The finer management of a roll comes in a later version.

## On the screen and in the file {#export}

- The image is converted on the graphics processor, in 32-bit floating point, from the 16-bit pixels. On the screen, a reduced copy that matches the zoom is converted, so that a change stays fluid on a large scan.
- Export as TIFF writes the positive, turned, straightened and cropped first, then converted with the same values as the screen.
- Export as DNG holds the positive (the converted pixels, linear), or the pixels as scanned when Output › Content says so; the geometry stays an instruction for Lightroom and Camera Raw. The positive carries a linear tone curve, so that Lightroom does not add its own curve on top; a DNG “As scanned” is a negative to develop, without it.
- The TIFF and the positive DNG hold the same pixels. The TIFF carries a linear sRGB profile: an image editor shows it as the screen does.
