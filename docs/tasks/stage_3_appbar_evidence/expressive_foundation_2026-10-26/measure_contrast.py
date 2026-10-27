"""Measure retained screenshot color pairs; run with Python and Pillow.

Coordinates refer to unchanged physical pixels in the cropped static captures.
Full-opacity glyph pixels are compared with the actual adjacent surface. This
does not measure display calibration, physical-device output or disabled text.
"""

from collections import Counter
from pathlib import Path

from PIL import Image


def luminance(rgb):
    components = [channel / 255 for channel in rgb]
    linear = [value / 12.92 if value <= 0.04045 else
              ((value + 0.055) / 1.055) ** 2.4 for value in components]
    return sum(value * weight for value, weight in
               zip(linear, (0.2126, 0.7152, 0.0722)))


def ratio(first, second):
    high, low = sorted((luminance(first), luminance(second)), reverse=True)
    return (high + 0.05) / (low + 0.05)


root = Path(__file__).parent
regions = {"Lead": (100, 200, 250, 255), "Save": (900, 200, 1040, 255),
           "Static size": (0, 510, 230, 570)}
for mode in ("light", "dark"):
    image = Image.open(root / f"dark-mode-static-{mode}.png").convert("RGB")
    for label, rectangle in regions.items():
        counts = Counter(image.crop(rectangle).getdata())
        (surface, surface_count), (foreground, ink_count) = counts.most_common(2)
        print(mode, label, "surface", surface, surface_count, "ink", foreground,
              ink_count, "contrast", round(ratio(surface, foreground), 3))

# Native content-color pairs identified in the hosted contact sheet. These
# values are sampled full-opacity pixels, not taken from production resolvers.
for label, foreground, surface in (
    ("plain icon light", (73, 69, 79), (254, 247, 255)),
    ("plain icon dark", (202, 196, 208), (20, 18, 24)),
    ("filled light", (255, 255, 255), (103, 80, 164)),
    ("filled dark", (56, 30, 114), (208, 188, 255)),
    ("tonal light", (74, 68, 88), (232, 222, 248)),
    ("tonal dark", (232, 222, 248), (74, 68, 88)),
    ("tonal dark pressed", (232, 222, 248), (82, 76, 95)),
):
    print(label, "contrast", round(ratio(foreground, surface), 3))
