# tools/decode

Decoders and comparison tools, run on the user's captures outside the
repository (their inputs and results never enter it, CLAUDE.md rule 2).

- `decode_preview.py`, `decode_scan.py`: decode the X1's preview and
  scan data from FlexColor captures (docs/protocol.md).
- `export_focus.py`: exports the focus step of every scan in FlexColor
  captures (standard library only).
- `compare_flexcolor.py` (lot 4): compares X1 Scan's export of a 3F with
  FlexColor's own TIFF of the same version, per channel; `--encode 2.2`
  matches X1 Scan's linear file to FlexColor's Adobe RGB encoding.
- `measure_flexcolor_settings.py`: from FlexColor's TIFFs of one version
  with a single setting changed at a time (midtones, contrast,
  brightness, saturation) against a neutral one, measures each setting
  and expresses it in X1 Scan's units (docs/format-3f.md, "Settings
  block").

## Dependencies

Python 3 with numpy, Pillow and tifffile (`decode_scan.py --compare` and
`compare_flexcolor.py` and `measure_flexcolor_settings.py` need
tifffile). Install them in an environment of their own, outside the
repository, for example:

```
python3 -m venv ~/.venvs/x1-decode
~/.venvs/x1-decode/bin/pip install numpy pillow tifffile
~/.venvs/x1-decode/bin/python -I tools/decode/compare_flexcolor.py x1.tif flexcolor.tif --encode 2.2
```
