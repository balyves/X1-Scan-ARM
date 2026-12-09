# {icon:metadata} Metadata

The Metadata button, at the bottom of the tool column, shows the IPTC metadata of the image shown, to see and edit them.

- Available for a saved scan (its master) and a file opened with File › Open…. A preview has no file yet, nor a scan whose master is not saved: the button is disabled.
- Fields: Author, Copyright, Contact, Keywords (separated by commas), Caption, Credit, the same as the templates of [Settings › Metadata](metadata.md).
- Film: film stock, ISO, developer, camera, lens, roll and frame, the day of the shot (see [Film fields](metadata.md#film)). The FlexColor preset’s film is already filled in when none is given. Save also keeps these fields in the image’s recipe, for its exports. In Lightroom they show on the exports, not on the master ([In Lightroom](metadata.md#lightroom)). The section folds; its state is remembered. A film field emptied stays empty, even when the file itself keeps it (a master): the sidecar .xmp marks it as emptied.
- Fill from Template: the template’s filled fields replace those shown; nothing is written before Save.
- Save writes the fields changed, as File › Edit Metadata of Files… does: inside an export that already has XMP metadata; otherwise in a sidecar .xmp next to the file (a master, a 3F, a locked file). A master is never rewritten, nor the pixels of any file.
- A field emptied is removed from what is written. A field written inside a master (the default template’s fields, written once at the scan) stays there; the sidecar’s value replaces it in applications that read the sidecar. Emptied here, it shows again: a note says so.
