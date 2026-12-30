#!/usr/bin/env python3
"""Draws the portraits for Historical Figures, US Presidents and Canadian PMs into web/extras/people.
Usage: PeoplePictures.py <folder of originals> [id ...]. Each original is named after its id in PeoplePictures.json, such as us-lincoln.jpg.
PeoplePictures.json has each one's file on Wikimedia Commons, its license, and the crop: the center and height as shares of the picture.
Prefer public-domain or CC0 pictures. A CC BY or CC BY-SA one needs `credit`, which its card shows. Needs NumPy and Pillow."""
import json, pathlib, sys
import numpy as np
from PIL import Image, ImageFilter, ImageOps

HERE = pathlib.Path(__file__).parent
OUT = HERE.parent / "web/extras/people"
SIZES = {"us": (400, 496), "pm": (360, 440), "hf": (480, 560)}
INK = (24, 58, 43)
PAPER = (230, 238, 219)
STAMPS = ["#7a1f2b", "#24507a", "#6b3d14", "#3b3f63", "#17604f", "#8a2a14", "#7a1f4f", "#4a2f80", "#1c5a78"]


def rgb(text):
    return np.array([int(text[i:i + 2], 16) for i in (1, 3, 5)], float)


def cropped(picture, across, down, share, size):
    aspect = size[0] / size[1]
    high = min(share * picture.height, picture.width / aspect)
    wide = high * aspect
    x = max(0, min(picture.width - wide, across * picture.width - wide / 2))
    y = max(0, min(picture.height - high, down * picture.height - high / 2))
    return picture.crop((int(x), int(y), int(x + wide), int(y + high)))


def gray(picture, size, cut=1):
    return np.asarray(ImageOps.autocontrast(picture.convert("L").resize(size, Image.LANCZOS), cutoff=cut), float) / 255


def engraved(picture, size, scale=3):
    """Two sets of wavy lines, thicker where the picture is darker, as on a banknote."""
    light = gray(picture, size, 2)
    soft = np.asarray(Image.fromarray((light * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(14)), float) / 255
    light = np.clip(light + (light - soft) * .7, 0, 1) ** .8
    big = (size[0] * scale, size[1] * scale)
    light = np.asarray(Image.fromarray((light * 255).astype("uint8")).resize(big, Image.BICUBIC), float) / 255
    y, x = np.mgrid[0:big[1], 0:big[0]] / scale

    def lines(angle, gap, sway, length):
        along, over = x * np.cos(angle) + y * np.sin(angle), y * np.cos(angle) - x * np.sin(angle)
        return np.abs(((over + sway * np.sin(along * 2 * np.pi / length) + (light - .5) * 5) / gap) % 1 - .5) * 2

    dark = 1 - light
    ink = (lines(.18, 6.2, 1.6, 90) < np.clip(dark * 1.12, 0, .93)) | (lines(-.85, 6.2, 1.2, 110) < np.clip((dark - .48) * 1.25, 0, .75))
    share = np.asarray(Image.fromarray((ink * 255).astype("uint8")).resize(size, Image.LANCZOS), float)[..., None] / 255
    return Image.fromarray((np.array(PAPER) * (1 - share) + np.array(INK) * share).astype("uint8"))


def toned(picture, size, stops):
    light = gray(picture, size)
    places = np.linspace(0, 1, len(stops))
    return Image.fromarray(np.stack([np.interp(light, places, [stop[i] for stop in stops]) for i in range(3)], -1).clip(0, 255).astype("uint8"))


def main():
    folder, wanted = pathlib.Path(sys.argv[1]), set(sys.argv[2:])
    table = json.loads((HERE / "PeoplePictures.json").read_text(encoding="utf-8"))
    people = json.loads((HERE / "Resources/People.json").read_text(encoding="utf-8"))
    colors = {"hf-" + person["id"]: person["color"] for person in people["figures"]}
    stamps = {"pm-" + person["id"]: STAMPS[i % len(STAMPS)] for i, person in enumerate(people["ministers"])}
    OUT.mkdir(parents=True, exist_ok=True)
    for id_, entry in table.items():
        if wanted and id_ not in wanted:
            continue
        size = SIZES[id_[:2]]
        picture = cropped(Image.open(next(folder.glob(id_ + ".*"))).convert("RGB"), *entry["crop"], size)
        if id_.startswith("us"):
            engraved(picture, size).save(OUT / f"{id_}.webp", quality=42, method=6)
        elif id_.startswith("pm"):
            tint = rgb(stamps[id_])
            toned(picture, size, [tint * .45, tint + (247 - tint) * .35, (247, 240, 224)]).save(OUT / f"{id_}.webp", quality=78, method=6)
        else:
            toned(picture, size, [rgb(colors[id_]) * .8, (255, 236, 208)]).save(OUT / f"{id_}.webp", quality=74, method=6)


if __name__ == "__main__":
    main()
