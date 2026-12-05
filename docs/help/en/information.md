# Information: Histogram, Measures and Scan exposure

The Information area is at the bottom of the panel, in every tab.

## Histogram {#histogram}

- By default, the histogram of the rendering: the pixels as the export writes them (conversion, tones, colour), in red, green and blue, with the luminance as a grey line. The axis follows the encoded values of an 8-bit export: the shadows are not crowded on the left.
- The dashed curve shows what the tones do to a neutral grey; without tone settings, it is the diagonal.
- A small triangle in a top corner means the bars pile up at that end: pixels of the frame rendered black or white, or nearly, film edge included.
- The “Clipped” line gives the shares of black and white of the analysis area, the pixels Auto measures (without the margin or the light beside the film): the same values as in [Density range](density-range.md#range). A film edge inside the frame can therefore make a triangle while “Clipped” stays at 0 %.
- “Rendered” or “Analysed”: “Analysed” shows the image analysed, before the conversion, to judge the scan itself.
- With a frame, only the pixels inside it count. The zoom changes nothing in the histogram.
- “Logarithmic” shows small counts next to large peaks.
- The bottom line gives the holder, the resolution and, for a master that recorded it, the focus position (“focus 16651”). Today’s masters do not record it yet.

## Measures {#measures}

- The “Pointer” row gives, under the pointer, the R, G, B values as the export writes them, then the film’s R, G, B densities.
- The values are in the unit of Settings › Display (0–255, percent or 16-bit). Without a conversion, they are the scan’s corrected values.
- The area measured is the [grey pipette](tool-grey-pipette.md)’s: about 10 screen points, the grain averaged out; at a high zoom, 5 × 5 pixels.
- Frozen points: with the [Hand](tool-hand.md) chosen (H), ⌥-click on the image freezes a point, numbered on the image (4 at most). ⌥-click on a point removes it. Their values follow the settings; a point keeps the area of the zoom it was frozen at.
- Clear, or Esc on the image when nothing else uses it, removes the points. They also go with another image. They go neither into the recipe nor into the export.

## Status bar densitometer {#densitometer}

- At the bottom of the window, next to the zoom: R, G, B under the pointer as the export writes them, then D and the film’s R, G, B densities. It is the “Pointer” row of Measures.
- The tooltip gives the pixel’s position, the size of the area measured and the sensor’s raw values.

## Scan exposure {#exposure}

- Measured after each preview, on the sensor’s raw values.
- “CCD range used”: the part of the sensor’s range the image takes.
- “clipped”: the part of the pixels too bright for the sensor.
- The “Show clipped and noise zones” box shows these pixels on the image: see [Exposure Zones](tool-exposure-zones.md).
- An opened 3F file also shows its gamma: the value FlexColor declares, undone at opening, or “None (linear)” ([Open an image](open.md#types)).
- Measuring changes nothing in the image. To brighten or darken the converted image, see Exposure in [Tones](tones.md#settings).
