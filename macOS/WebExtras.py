#!/usr/bin/env python3
"""Copies what the web app's Bitcoin Whitepaper, Stack Reader, Rare Pepe, Sahur, Bhagavad Gita, Art Gallery, Zen Garden, Fish Tank,
Fortune Cookie and fidget cards need from Resources into web/.
Run it after changing any of those. Needs Pillow and Poppler (pdftoppm)."""
import json, pathlib, shutil, subprocess, tempfile
from PIL import Image

MAC = pathlib.Path(__file__).parent / "Resources"
WEB = MAC.parent.parent / "web"
EXTRAS = WEB / "extras"
# The part of each page the Mac card shows, in points. These match WhitePaper.swift.
LEFT, WIDTH, ABOVE, BELOW = 104, 404, 68, 14
PAGE_PIXELS = 1200
ART_HEIGHT = 420


def fresh(name):
    folder = EXTRAS / name
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    return folder


def module(name, note, value):
    text = json.dumps(value, ensure_ascii=False, separators=(",", ":"))
    (WEB / "js" / name).write_text(f"// {note} Written by macOS/WebExtras.py.\nexport default {text};\n", encoding="utf-8")


def paper():
    words = json.loads((MAC / "WhitePaper/paper.json").read_text())
    module("paperdata.js", "The Bitcoin whitepaper's text, the same as macOS/Resources/WhitePaper/paper.json.", words)
    folder = fresh("paper")
    scale = PAGE_PIXELS / WIDTH
    with tempfile.TemporaryDirectory() as scratch:
        subprocess.run(["pdftoppm", "-gray", "-r", str(72 * scale), MAC / "WhitePaper/bitcoin.pdf", f"{scratch}/p"], check=True)
        for number, (file, end) in enumerate(zip(sorted(pathlib.Path(scratch).glob("p-*.pgm")), words["ends"]), 1):
            box = [round(side * scale) for side in (LEFT, ABOVE, LEFT + WIDTH, end + BELOW)]
            # Sixteen grays look the same for black text and take a third of the room.
            page = Image.open(file).crop(box).point(lambda value: round(value / 17) * 17)
            page.convert("RGB").save(folder / f"{number}.webp", lossless=True, method=6)


def stacks():
    folder = fresh("stacks")
    for file in sorted(MAC.glob("*.stack")):
        shutil.copyfile(file, folder / file.name)


def scenes():
    folder = fresh("scenes")
    for file in sorted((MAC / "Scenes").glob("*.webp")):
        # The web app no longer has the Fidget Spinner.
        if not file.name.startswith("Spinner"):
            shutil.copyfile(file, folder / file.name)


def pepes():
    catalog = json.loads((MAC / "RarePepe/catalog.json").read_text())
    folder, bundled = fresh("pepe"), []
    for card in catalog:
        art = next((MAC / "RarePepe" / (card["name"] + kind) for kind in (".jpg", ".png")
                    if (MAC / "RarePepe" / (card["name"] + kind)).exists()), None)
        if not art:
            continue
        bundled.append(card["name"])
        picture = Image.open(art).convert("RGBA")
        plain = Image.new("RGBA", picture.size, "white")
        plain.alpha_composite(picture)
        plain.convert("RGB").resize((round(picture.width * ART_HEIGHT / picture.height), ART_HEIGHT), Image.LANCZOS).save(
            folder / (card["name"] + ".webp"), quality=82, method=6)
    # Each card's name, series, number, kind of picture and, when known, artist.
    rows = [[card["name"], card["series"], card["number"], card["artworkURL"].rsplit(".", 1)[1], *([card["artist"]] if card.get("artist") else [])]
            for card in catalog]
    module("pepedata.js", "The Rare Pepe catalog, the same as macOS/Resources/RarePepe/catalog.json.", {"cards": rows, "bundled": bundled})


def sahur():
    shutil.copyfile(MAC / "Sahur.wav", WEB / "sound/knock.wav")
    shutil.copyfile(MAC / "SahurNight.wav", fresh("night") / "SahurNight.wav")
    scene = Image.open(MAC / "Sahur.png").convert("RGB")
    # The card is about twice as wide as it is high. The rest of the scene is out of view.
    wide = round(scene.height * 2.1)
    left = (scene.width - wide) // 2
    scene.crop((left, 0, left + wide, scene.height)).resize((1260, 600), Image.LANCZOS).save(WEB / "img/sahur.webp", quality=80, method=6)


def gita():
    module("gitadata.js", "The Bhagavad Gita card's chapters, the same as macOS/Resources/Gita/gita.json.", json.loads((MAC / "Gita/gita.json").read_text()))
    folder = fresh("gita")
    for file in sorted((MAC / "Gita").glob("*.jpg")):
        picture = Image.open(file).convert("RGB")
        if file.stem.startswith("tall"):
            # For the list of chapters.
            picture = picture.resize((200, round(200 * picture.height / picture.width)), Image.LANCZOS)
        picture.save(folder / f"{file.stem}.webp", quality=80, method=6)


def art():
    catalog = json.loads((MAC / "Art/art.json").read_text())
    folder = fresh("art")
    for artist in catalog["artists"]:
        for number, work in enumerate(artist["works"]):
            picture = Image.open(MAC / "Art" / (work["file"] + ".jpg")).convert("RGB")
            picture.save(folder / (work["file"] + ".webp"), quality=80, method=6)
            if number == 0:
                # The first work stands for the artist on a small tile.
                tile = picture.resize((360, round(picture.height * 360 / picture.width)), Image.LANCZOS)
                tile.save(folder / (artist["id"] + ".webp"), quality=80, method=6)
    rows = [{"id": artist["id"], "name": artist["name"], "short": artist["short"],
             "works": [[work["file"], work["title"], work["year"], *([work["down"]] if "down" in work else [])] for work in artist["works"]]} for artist in catalog["artists"]]
    module("artdata.js", "Art Gallery's artists and works, the same as macOS/Resources/Art/art.json.", rows)


if __name__ == "__main__":
    paper()
    stacks()
    scenes()
    pepes()
    sahur()
    gita()
    art()
