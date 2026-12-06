#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Compare X1 Scan's export of a 3F with FlexColor's own TIFF of it (lot 4).

Both files must have the same size (the same crop and rotation). Prints,
per channel, the mean and RMS differences and the share of pixels more
than 5 % apart, on values scaled to 0..1, and with --diff writes an
image of the differences (×4). The files and the results stay outside
the repository (CLAUDE.md, rule 2; docs/decisions.md, "Lot 4: FlexColor
heritage").

FlexColor's TIFF is usually in Adobe RGB (a gamma of about 2.2) with its
input profile applied; X1 Scan's is linear, without either: --encode 2.2
raises X1 Scan's values to 1/2.2 before comparing, so that the encodings
match. Expect differences in saturation and in the colour of negatives
(docs/help, "Differences with FlexColor").

Usage: compare_flexcolor.py x1scan.tif flexcolor.tif [--encode 2.2] [--diff out.tif]
Needs numpy and tifffile.
"""
import argparse
import sys

import numpy as np
import tifffile


def load(path):
    image = tifffile.imread(path)
    if image.ndim == 2:
        image = np.stack([image] * 3, axis=-1)
    if image.shape[0] in (3, 4) and image.shape[-1] not in (3, 4):
        image = np.moveaxis(image, 0, -1)
    image = image[..., :3]
    scale = float(np.iinfo(image.dtype).max) if np.issubdtype(image.dtype, np.integer) else 1.0
    return image.astype(np.float64) / scale


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("x1scan")
    parser.add_argument("flexcolor")
    parser.add_argument("--encode", type=float, default=1.0,
                        help="raise X1 Scan's values to 1/ENCODE first (2.2 against an Adobe RGB TIFF)")
    parser.add_argument("--diff", help="write |difference| × 4 as a 16-bit TIFF here")
    args = parser.parse_args()
    a, b = load(args.x1scan), load(args.flexcolor)
    if args.encode != 1.0:
        a = a ** (1.0 / args.encode)
    if a.shape != b.shape:
        sys.exit(f"sizes differ: {a.shape[1]} × {a.shape[0]} and {b.shape[1]} × {b.shape[0]}")
    print(f"size {a.shape[1]} × {a.shape[0]}, X1 Scan encoded with {args.encode:g}")
    for index, name in enumerate("RGB"):
        print(f"{name}: X1 Scan mean {a[..., index].mean():.4f}, FlexColor mean {b[..., index].mean():.4f}")
    difference = a - b
    for index, name in enumerate("RGB"):
        d = difference[..., index]
        print(f"{name}: mean {d.mean():+.4f}  rms {np.sqrt((d ** 2).mean()):.4f}  "
              f"> 5 %: {(np.abs(d) > 0.05).mean() * 100:.1f} %")
    if args.diff:
        tifffile.imwrite(args.diff, (np.clip(np.abs(difference) * 4, 0, 1) * 65535).astype(np.uint16))
        print(f"wrote {args.diff}")


if __name__ == "__main__":
    main()
