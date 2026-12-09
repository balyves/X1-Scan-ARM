# Metadata

Metadata templates gather the IPTC fields of an author or a studio. They are set in Settings › Metadata.

## Templates {#templates}

- The + button adds a template, the − button removes the one shown.
- Fields: template name, author, copyright, contact (e-mail), keywords separated by commas, caption, credit, and the [film fields](#film).
- An empty field is not written.
- Keywords are separated by commas or semicolons. They are saved when you press Return or leave the field.

## Default template {#default}

- “Default” chooses the template applied to every export, TIFF or DNG.
- The first template created becomes the default. If you remove the default template, the first one left takes its place.
- Its author and copyright are also written in each master, once, when it is written. The other fields do not go into the master.
- “None”: no template field is written.

## Film fields {#film}

The Film section describes the shot: film, camera, roll. Fill it in the [Metadata](tool-metadata.md) tool for the image shown, in a template (Settings › Metadata, for example a usual camera and developer) or for a whole roll (see [Files already scanned](#files)).

- Film stock: the film’s brand and name. When no film is given, the [FlexColor preset](flexcolor.md#presets) chosen fills it (the brand comes from the film’s name when X1 Scan knows it).
- ISO: the box speed, then the speed it was exposed at (a film pushed to 800, for example).
- Developer: the chemistry (C-41, D-76…), then the push (+) or pull (−), from −3 to +3 stops.
- Camera (make, model) and lens of the shot.
- Roll and frame: their numbers.
- Shot on: the day the picture was taken (Add Date, then change it; × removes it).
- The film fields of the image shown are kept in its recipe and written in its exports, TIFF or DNG. The image’s take precedence over the default template’s.

### In Lightroom {#lightroom}

Every field is written in X1 Scan’s own XMP fields (x1scan: namespace). When a standard field exists, it is written there too, so that Lightroom shows it and can filter by it:

- Camera: the file’s make and model (Camera column), in its XMP and in the header of the TIFF or DNG itself. A make alone or a model alone is enough to replace the scanner (“X1 Scan”, “Flextight X1”); a make alone is also written as the model. The scanner stays written in X1 Scan’s fields. Without a camera, the scanner stays the make and model.
- Lens: the file’s lens (Lens column). Given, it replaces the holder, also kept in X1 Scan’s fields.
- ISO: the speed the film was exposed at, or the box speed when that is not given (ISO column).
- Shot on: the capture date, shown by Lightroom and Photoshop at 00:00:00 of that day.
- Roll: the IPTC job identifier (Job Identifier in Lightroom’s IPTC panel; to be checked).
- Film stock: a hierarchical keyword Film › brand › film (Pellicule › … when X1 Scan is in French). Its three words are also written as keywords, so that Lightroom puts them in its keyword list, under one another (to be checked); the Metadata tool does not show them among the Keywords. The file’s other keywords are kept; only those X1 Scan wrote for the former film are replaced.
- Developer, push / pull, box speed and frame number have no standard field: Lightroom does not show them; ExifTool does.
- The film fields of a 3F or of any opened file, kept in its sidecar .xmp, reach its exports, even after the file was closed and reopened.
- The film fields show in Lightroom on exports, not on masters: a master is never rewritten, its fields go to a sidecar .xmp, which Lightroom apparently does not read for a DNG (to be checked). Export the image to find them in Lightroom.
- In a DNG export, the camera is written in the header too; the name of the DNG’s colour matrix stays the scanner’s, so that it should develop as before (to be checked in Lightroom).
- A camera without a lens: the lens stays the holder.

## Files already scanned {#files}

- File › Edit Metadata of Files…, or the button of the same name in Settings › Metadata.
- Choose files or a folder (TIFF, DNG, FFF or 3F). Sub-folders are not gone into.
- Then: a template (or No Template), and the roll’s [film fields](#film), added to the template’s and replacing them where they are filled.
- Number the frames from… gives each file its frame number, in the order of their names (files of the same name, such as a master and its raw TIFF, are one frame), from the number chosen (1 by default). Off, the frame numbers already in the files do not change.
- The files’ recipes are not changed: only the metadata is written.
- A window shows the progress; “Cancel” stops after the file being written.
- The fields filled replace those of the files. The other metadata stay.
- Pixels are never rewritten.
- TIFF and DNG files that already have XMP metadata (X1 Scan’s exports, but also those of other applications): the metadata are changed inside the file.
- Masters, Hasselblad files (.fff, .3f) and TIFFs without XMP metadata (an export of an older version, for example): a .xmp file of the same name is written next to them. The locked master is never changed.
- The raw TIFF written next to a master gets a .tif.xmp file (for example X1-001.tif.xmp): the X1-001.xmp file stays the master’s.
- Lightroom does not read a .xmp file next to a DNG or a TIFF. For a master to carry an author, choose the default template before scanning.
