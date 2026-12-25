"""Draws the Mac icon's tile edge to edge, because iPhones round the corners themselves. Needs Pillow and NumPy."""
import pathlib

import numpy as np
from PIL import Image, ImageDraw

SIZE, OVER = 1024, 4
SCALE = SIZE / 814  # The Mac icon's tile is 814 pixels wide and starts at 105.

top, bottom = np.array([0.32, 0.26, 0.65]), np.array([0.13, 0.12, 0.30])
y, x = np.mgrid[0:SIZE, 0:SIZE] / (SIZE - 1)
turn = np.radians(60)
along = (x - 0.5) * np.cos(turn) + (y - 0.5) * np.sin(turn)
along = np.clip(along / (np.cos(turn) + np.sin(turn)) + 0.5, 0, 1)[..., None]
icon = Image.fromarray(np.uint8(np.round((top + (bottom - top) * along) * 255)), "RGB")


def rounded(left, low, width, height, radius, color, opacity):
    mask = Image.new("L", (SIZE * OVER, SIZE * OVER))
    box = [(left - 105) * SCALE, (919 - low - height) * SCALE, (left - 105 + width) * SCALE, (919 - low) * SCALE]
    ImageDraw.Draw(mask).rounded_rectangle([v * OVER for v in box], radius * SCALE * OVER, fill=round(opacity * 255))
    icon.paste(Image.new("RGB", icon.size, tuple(round(c * 255) for c in color)), mask=mask.resize(icon.size, Image.LANCZOS))


for left, low, opacity in [(258, 533, 0.87), (533, 533, 0.29), (258, 258, 0.29), (533, 258, 0.60)]:
    rounded(left, low, 233, 233, 52, (0.82, 0.81, 1), opacity)
rounded(313, 675, 55, 23, 8, (0.27, 0.21, 0.56), 1)
rounded(310, 605, 127, 81, 15, (0.27, 0.21, 0.56), 1)
rounded(594, 361, 108, 10, 5, (1, 1, 1), 0.5)
rounded(594, 331, 74, 10, 5, (1, 1, 1), 0.5)
icon.save(pathlib.Path(__file__).parent / "Assets.xcassets/AppIcon.appiconset/AppIcon.png")
