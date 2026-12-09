#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Measure what FlexColor's tone settings do, from its own TIFFs (lot 4 follow-up).

The folder holds FlexColor's TIFFs of one 3F version: `ref-neutre.tif`
(the settings neutral) and TIFFs where a single setting changed. Each is
compared with the neutral one, pixel by pixel, on near-neutral pixels
for the tones and on every pixel for the saturation, and expressed in
the units of X1 Scan's own settings:

- midtones: the exponent y = x^p of the encoded values (a power is the
  same power in any encoding), median over the middle tones, and X1
  Scan's Midtones 100 log2(1/p);
- contrast: X1 Scan's Contrast (an S centred at 0.5 keeping 0 and 1) that
  fits best, evaluated where X1 Scan applies it: on sRGB-encoded values
  (the TIFF's values decoded with 2.2, encoded with sRGB, the curve, and
  back); the slope at 0.5 of the TIFF's own values;
- brightness: a straight line y = a x + c (levels), its input black and
  white, the highest output where the input is above 0.95, and the X1
  Scan Exposure (a gain on linear light) that fits best;
- saturation: the chroma factor on linear light around the grey of the
  TIFF's own primaries (Adobe RGB weights), and with Rec. 709 weights for
  comparison.

The TIFFs are taken to be Adobe RGB (1998), encoded with 2.2 (the profile
FlexColor embedded in the user's series).

Names: ref-tonmoyen<m>.tif, ref-contraste<±n>.tif, ref-luminosité<±n>.tif,
ref-saturation<n>.tif (the user's series of 2026-12-09). Read only; the
files and the results stay outside the repository (CLAUDE.md, rule 2).

Usage: measure_flexcolor_settings.py FOLDER [--stride N]
Needs numpy and tifffile.
"""
import argparse
import os

import numpy as np
import tifffile


def load(folder, name, stride):
    image = tifffile.memmap(os.path.join(folder, name), mode="r")
    scale = 65535.0 if image.dtype.itemsize == 2 else 255.0
    pixels = np.asarray(image[::stride, ::stride, :3]).astype(np.float64) / scale
    return pixels.reshape(-1, 3)


def rms(values):
    return float(np.sqrt(np.mean(values ** 2)))


def x1_contrast(v, amount):
    s = 0.6 * amount / 100
    return v - s * np.sin(2 * np.pi * v) / (2 * np.pi)


def srgb_encode(v):
    v = np.clip(v, 0, 1)
    return np.where(v <= 0.0031308, v * 12.92, 1.055 * np.power(v, 1 / 2.4) - 0.055)


def srgb_decode(v):
    v = np.clip(v, 0, 1)
    return np.where(v <= 0.04045, v / 12.92, np.power((v + 0.055) / 1.055, 2.4))


def x1_contrast_in_srgb(x, amount):
    """X1 Scan's Contrast on sRGB-encoded values, for values encoded with 2.2."""
    return srgb_decode(x1_contrast(srgb_encode(x ** 2.2), amount)) ** (1 / 2.2)


def best(model, x, y, grid):
    errors = [rms(model(x, g) - y) for g in grid]
    index = int(np.argmin(errors))
    return grid[index], errors[index]


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("folder")
    parser.add_argument("--stride", type=int, default=4, help="read every Nth row and column")
    args = parser.parse_args()
    names = sorted(n for n in os.listdir(args.folder) if n.lower().endswith((".tif", ".tiff")))
    ref = load(args.folder, "ref-neutre.tif", args.stride)
    grey = (ref.max(axis=1) - ref.min(axis=1)) < 0.03
    print(f"{args.folder}: {ref.shape[0]} pixels read, {int(grey.sum())} near-neutral")
    for name in names:
        if name == "ref-neutre.tif":
            continue
        out = load(args.folder, name, args.stride)
        x, y = ref[grey].mean(axis=1), out[grey].mean(axis=1)
        inside = (x > 0.01) & (x < 0.99) & (y > 0.005) & (y < 0.995)
        x, y = x[inside], y[inside]
        if np.array_equal(out, ref):
            print(f"{name}: identical to the neutral TIFF")
        elif "tonmoyen" in name:
            middle = (x > 0.25) & (x < 0.75)
            p = float(np.median(np.log(y[middle]) / np.log(x[middle])))
            print(f"{name}: exponent {p:.4f} (1/p = {1 / p:.4f}), X1 Scan Midtones {100 * np.log2(1 / p):+.1f}, "
                  f"rms of x^p {rms(x ** p - y):.4f}")
        elif "contraste" in name:
            amount, error = best(x1_contrast_in_srgb, x, y, np.arange(-200, 201, 1.0))
            same_shape, shape_error = best(x1_contrast, x, y, np.arange(-200, 201, 1.0))
            middle = np.abs(x - 0.5) < 0.04
            slope = np.polyfit(x[middle], y[middle], 1)[0]
            print(f"{name}: X1 Scan Contrast {amount:+.0f} on sRGB values (rms {error:.4f}); "
                  f"the same S on the TIFF's values {same_shape:+.0f} (rms {shape_error:.4f}); slope at 0.5 {slope:.3f}")
        elif "luminosit" in name:
            a, c = np.polyfit(x, y, 1)
            ev, error = best(lambda v, e: np.clip(v ** 2.2 * 2 ** e, 0, 1) ** (1 / 2.2), x, y, np.arange(-3, 3.001, 0.01))
            gx, gy = ref[grey].mean(axis=1), out[grey].mean(axis=1)
            top = gx > 0.95
            top_text = f"output {np.median(gy[top]):.3f} (max {gy[top].max():.3f}) where input > 0.95" if top.any() else "no input above 0.95"
            print(f"{name}: y = {a:.4f} x {c:+.4f} (input black {-c / a:.4f}, white {(1 - c) / a:.4f}, rms {rms(a * x + c - y):.4f}); "
                  f"{top_text}; as X1 Scan Exposure {ev:+.2f} EV (rms {error:.4f})")
        elif "saturation" in name:
            ok = np.all((ref > 0.01) & (ref < 0.99) & (out > 0.005) & (out < 0.995), axis=1)
            lin_x, lin_y = ref[ok] ** 2.2, out[ok] ** 2.2
            for label, weights in (("Adobe RGB grey", np.array([0.2974, 0.6273, 0.0753])),
                                   ("Rec. 709 grey", np.array([0.2126, 0.7152, 0.0722]))):
                grey_x = (lin_x * weights).sum(axis=1)
                cx, cy = lin_x - grey_x[:, None], lin_y - grey_x[:, None]
                factor = float((cx * cy).sum() / (cx * cx).sum())
                predicted = np.clip(grey_x[:, None] + factor * cx, 0, 1) ** (1 / 2.2)
                grey_change = float(np.mean((lin_y * weights).sum(axis=1) - grey_x))
                print(f"{name}: {label}: chroma factor {factor:.3f} (≈ Saturation {100 * (factor - 1):+.0f}), "
                      f"rms {rms(predicted - out[ok]):.4f}, grey change {grey_change:+.4f}")
        else:
            print(f"{name}: not a known setting name, skipped")


if __name__ == "__main__":
    main()
