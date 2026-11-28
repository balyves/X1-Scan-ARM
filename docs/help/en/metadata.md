# Metadata

Metadata templates gather the IPTC fields of an author or a studio. They are set in Settings › Metadata.

## Templates {#templates}

- The + button adds a template, the − button removes the one shown.
- Fields: template name, author, copyright, contact (e-mail), keywords separated by commas, caption, credit.
- An empty field is not written.
- Keywords are separated by commas or semicolons. They are saved when you press Return or leave the field.

## Default template {#default}

- “Default” chooses the template applied to every export, TIFF or DNG.
- The first template created becomes the default. If you remove the default template, the first one left takes its place.
- Its author and copyright are also written in each master, once, when it is written. The other fields do not go into the master.
- “None”: no template field is written.

## Files already scanned {#files}

- File › Edit Metadata of Files…, or the button of the same name in Settings › Metadata.
- Choose files or a folder (TIFF, DNG, FFF or 3F), then the template to apply. Sub-folders are not gone into.
- A window shows the progress; “Cancel” stops after the file being written.
- The template’s filled fields replace those of the files. The other metadata stay.
- Pixels are never rewritten.
- TIFF and DNG files that already have XMP metadata (X1 Scan’s exports, but also those of other applications): the metadata are changed inside the file.
- Masters, Hasselblad files (.fff, .3f) and TIFFs without XMP metadata (an export of an older version, for example): a .xmp file of the same name is written next to them. The locked master is never changed.
- The raw TIFF written next to a master gets a .tif.xmp file (for example X1-001.tif.xmp): the X1-001.xmp file stays the master’s.
- Lightroom does not read a .xmp file next to a DNG or a TIFF. For a master to carry an author, choose the default template before scanning.
