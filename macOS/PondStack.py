#!/usr/bin/env python3
"""Writes Resources/PondNotes.stack, the sample that Stack Reader opens first.

The drawings, notes and scripts are original. The file follows the HyperCard 2 stack
layout, so the sample goes through the same reader as any other stack. Needs Pillow:

    python3 PondStack.py Resources
"""
import math
import struct
import sys
from pathlib import Path

from PIL import Image, ImageDraw

W, H = 512, 342
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
NEW_YORK, GENEVA = 2, 3
FRAME = (24, 72, 272, 268)


# Drawings

def dither(gray):
    source, result = gray.load(), Image.new("1", (W, H), 1)
    target = result.load()
    for y in range(H):
        for x in range(W):
            target[x, y] = 1 if source[x, y] > (BAYER[y % 4][x % 4] + 0.5) * 16 else 0
    return result


def fade(draw, box, top, bottom):
    left, first, right, last = box
    for y in range(first, last):
        draw.line((left, y, right, y), fill=int(top + (bottom - top) * (y - first) / (last - first)))


def reed(draw, x, y, height, lean):
    draw.line([(x, y), (x + lean * 0.3, y - height * 0.5), (x + lean, y - height)], fill=20, width=3)
    draw.ellipse((x + lean - 5, y - height - 16, x + lean + 5, y - height + 16), fill=40)
    draw.line([(x, y), (x - lean - 14, y - height * 0.7)], fill=70, width=3)


def cover():
    gray = Image.new("L", (W, H), 255)
    draw = ImageDraw.Draw(gray)
    fade(draw, (0, 0, W, 190), 250, 170)
    draw.ellipse((350, 34, 420, 104), fill=255)
    draw.polygon([(0, 190), (0, 150), (80, 118), (170, 150), (260, 126), (380, 156), (470, 130), (512, 146), (512, 190)], fill=110)
    fade(draw, (0, 190, W, H), 215, 60)
    for i in range(9):
        y, half = 200 + i * 14, 34 + i * 7
        draw.line((385 - half, y, 385 + half, y), fill=250, width=4)
    for x, height, lean in [(24, 190, 14), (52, 150, -8), (78, 214, 10), (108, 130, 18), (470, 170, -14), (494, 206, 8), (446, 120, -10)]:
        reed(draw, x, H, height, lean)
    for x, y, r in [(210, 268, 34), (290, 300, 44), (180, 316, 30)]:
        draw.ellipse((x - r, y - r // 3, x + r, y + r // 3), fill=35)
        draw.polygon([(x, y), (x + r, y - 6), (x + r, y + 6)], fill=130)
    return dither(gray)


def page():
    image = Image.new("1", (W, H), 1)
    draw = ImageDraw.Draw(image)
    draw.rectangle((0, 0, W - 1, H - 1), outline=0, width=2)
    draw.line((24, 56, 488, 56), fill=0, width=3)
    draw.line((24, 61, 488, 61), fill=0)
    return image


def reeds():
    gray = Image.new("L", (W, H), 255)
    draw = ImageDraw.Draw(gray)
    fade(draw, (300, 72, 490, 320), 245, 120)
    for x, height, lean in [(330, 190, 12), (362, 140, -8), (400, 205, 14), (436, 150, 10), (466, 180, -12)]:
        reed(draw, x, 320, height, lean)
    return framed(gray, (300, 72, 491, 321))


def framed(gray, box):
    image = dither(gray)
    left, top, right, bottom = box
    ImageDraw.Draw(image).rectangle((left, top, right - 1, bottom - 1), outline=0, width=2)
    return image


def newt():
    gray = Image.new("L", (W, H), 255)
    draw = ImageDraw.Draw(gray)
    fade(draw, FRAME, 225, 150)
    spine = [(66 + i * 1.55, 170 + math.sin(i / 15) * 22) for i in range(112)]
    for i, (x, y) in enumerate(spine):
        r = 17 * min(1, (i + 4) / 26) * (1 if i < 72 else max(0.12, 1 - (i - 72) / 42))
        if i > 66:
            draw.polygon([(x, y - r - 7), (x + 5, y - r - 1), (x - 5, y - r - 1)], fill=60)
        draw.ellipse((x - r, y - r, x + r, y + r), fill=70)
    for x, y in spine[4:80:9]:
        draw.ellipse((x - 3, y - 9, x + 3, y - 3), fill=5)
    draw.ellipse((46, 152, 88, 186), fill=70)
    draw.ellipse((58, 158, 68, 168), fill=255)
    draw.ellipse((61, 161, 66, 166), fill=0)
    for hip, knee, foot in [((104, 190), (92, 220), (74, 226)), ((112, 178), (128, 146), (116, 132)),
                            ((168, 156), (180, 192), (166, 212)), ((178, 152), (200, 128), (218, 126))]:
        draw.line([hip, knee, foot], fill=50, width=9)
        for toe in (-7, 0, 7):
            draw.line([foot, (foot[0] - 8, foot[1] + toe)], fill=30, width=3)
    for x in (40, 232, 252):
        draw.line([(x, 268), (x + 8, 210), (x - 4, 160)], fill=95, width=6)
    return framed(gray, FRAME)


def heron():
    gray = Image.new("L", (W, H), 255)
    draw = ImageDraw.Draw(gray)
    fade(draw, (24, 72, 272, 214), 250, 190)
    fade(draw, (24, 214, 272, 268), 190, 110)
    draw.line([(146, 190), (140, 256)], fill=20, width=4)
    draw.line([(160, 190), (166, 256)], fill=20, width=4)
    draw.polygon([(92, 178), (120, 146), (172, 140), (190, 164), (170, 192), (130, 196)], fill=105)
    draw.polygon([(74, 192), (112, 158), (160, 166), (132, 190)], fill=40)
    neck = [(176, 158), (194, 140), (184, 118), (170, 106), (176, 92)]
    draw.line(neck, fill=60, width=19, joint="curve")
    draw.line(neck, fill=225, width=15, joint="curve")
    draw.line([(184, 160), (203, 140), (192, 114), (180, 104), (185, 96)], fill=20, width=2)
    draw.ellipse((164, 80, 196, 102), fill=235, outline=20)
    draw.polygon([(192, 86), (248, 96), (192, 98)], fill=60)
    draw.line([(184, 84), (160, 84), (136, 94)], fill=0, width=4)
    draw.ellipse((184, 86, 190, 92), fill=0)
    for x, height in [(40, 120), (54, 90), (250, 80)]:
        draw.line([(x, 268), (x + 6, 268 - height)], fill=60, width=4)
    for r in (26, 42):
        draw.arc((154 - r, 254 - r // 4, 154 + r, 254 + r // 4), 0, 360, fill=255, width=2)
    return framed(gray, FRAME)


def skater():
    gray = Image.new("L", (W, H), 255)
    draw = ImageDraw.Draw(gray)
    fade(draw, FRAME, 240, 150)
    for x, y in [(74, 132), (226, 124), (62, 214), (236, 220)]:
        for r in (24, 15):
            draw.ellipse((x - r, y - r * 0.45, x + r, y + r * 0.45), outline=70, width=3)
    for limb in [[(140, 170), (108, 152), (74, 132)], [(160, 170), (192, 148), (226, 124)],
                 [(140, 184), (104, 184), (62, 214)], [(160, 184), (196, 186), (236, 220)],
                 [(142, 148), (116, 128), (104, 98)], [(156, 148), (182, 128), (194, 98)]]:
        draw.line(limb, fill=10, width=5, joint="curve")
    for feeler in [[(144, 124), (140, 108), (132, 98)], [(154, 124), (158, 108), (166, 98)]]:
        draw.line(feeler, fill=10, width=2)
    draw.ellipse((136, 130, 162, 222), fill=45)
    draw.ellipse((143, 144, 149, 210), fill=170)
    draw.ellipse((134, 120, 164, 144), fill=20)
    draw.ellipse((132, 122, 140, 130), fill=0)
    draw.ellipse((158, 122, 166, 130), fill=0)
    return framed(gray, FRAME)


# The stack

def even(data):
    return data + b"\0" * (len(data) % 2)


def text(value):
    return value.replace("\n", "\r").encode("mac_roman") + b"\0"


def block(kind, number, body):
    body += b"\0" * (-len(body) % 32 + 16)
    return struct.pack(">I4sii", len(body) + 16, kind, number, 0) + body


def pack(rows):
    """Packs rows of bytes with the plainer half of the instructions."""
    out = bytearray()
    for y, row in enumerate(rows):
        if y > 0 and row == rows[y - 1]:
            out.append(0x85)
        elif y > 1 and row == rows[y - 2]:
            out.append(0x86)
        elif y > 2 and row == rows[y - 3]:
            out.append(0x87)
        elif len(set(row)) == 1:
            out += {0: b"\x81", 255: b"\x82"}.get(row[0], bytes([0x83, row[0]]))
        else:
            mixed, x = bytearray(), 0
            while x < len(row):
                zeros = 0
                while zeros < 15 and x + zeros < len(row) and row[x + zeros] == 0:
                    zeros += 1
                x += zeros
                count = 0
                while count < 7 and x + count < len(row) and row[x + count] != 0:
                    count += 1
                mixed.append(count << 4 | zeros)
                mixed += row[x:x + count]
                x += count
            out += mixed if len(mixed) <= len(row) else b"\x80" + row
    return bytes(out)


def bitmap(number, image, box=(0, 0, W, H)):
    left, top, right, bottom = box
    start, end = left // 32 * 32, (right + 31) // 32 * 32
    pixels = image.load()
    rows = []
    for y in range(top, bottom):
        bits = [left <= x < right and x < W and pixels[x, y] == 0 for x in range(start, end)]
        rows.append(bytes(sum(bits[i + k] << (7 - k) for k in range(8)) for i in range(0, len(bits), 8)))
    data = pack(rows)
    bounds = struct.pack(">4h", top, left, bottom, right)
    header = struct.pack(">4h4h", 0, 0, 1, 0, 0, 0, H, W) + bounds + bounds + struct.pack(">iiII", 0, 0, 0, len(data))
    return block(b"BMAP", number, header + data)


def part(number, box, name="", script="", field=False, style=0, font=GENEVA, size=12, face=0, align=0, height=16, lines=False, wide=False,
         shows_name=True):
    left, top, right, bottom = box
    # Fields share nothing and buttons show their names.
    flags = 0x00 if not field else 0x01
    more = (0x40 if lines else 0) | (0x20 if wide else 0) if field else 0x80 if shows_name else 0
    body = struct.pack(">hBB4hBBHhhhHBBH", number, 2 if field else 1, flags, top, left, bottom, right, more, style, 0, 0,
                       align, font, size, face, 0, height)
    body = even(body + text(name) + b"\0" + text(script))
    return struct.pack(">H", len(body) + 2) + body


def contents(items):
    out = b""
    for number, value in items:
        data = b"\0" + text(value)[:-1]
        out += even(struct.pack(">hH", number, len(data)) + data)
    return out


def background(number, following, previous, picture, parts, name):
    head = struct.pack(">iHhhhiihhhhhhh", picture, 0, 0, 0, 0, following, previous, len(parts), 0, 0, 0, 0, 0, 0)
    return block(b"BKGD", number, head + b"".join(parts) + text(name) + text(""))


def card(number, picture, home, parts, items, name):
    head = struct.pack(">iHhiiiihhhhhhh", picture, 0, 0, 0, 0, 2001, home, len(parts), 0, 0, 0, len(items), 0, 0)
    return block(b"CARD", number, head + b"".join(parts) + contents(items) + text(name) + text(""))


def assemble(name, backgrounds, cards, pictures):
    """Puts the blocks in order. Backgrounds count from 3001 and cards from 4001."""
    count = len(cards)
    entries = b"".join(struct.pack(">iHh", 4001 + i, 0, 0) for i in range(count))
    page_list = block(b"LIST", 2000, struct.pack(">IIIH5hIi", 1, 2048, count, 8, 2, 0, 0, 0, 0, count, 0) + struct.pack(">iH", 2001, count))
    page_block = block(b"PAGE", 2001, struct.pack(">ii", 2000, 0) + entries)
    fonts = block(b"FTBL", 1001, struct.pack(">Ii", 2, 0) + b"".join(even(struct.pack(">h", i) + text(n)) for i, n in [(NEW_YORK, "New York"), (GENEVA, "Geneva")]))
    rest = [page_list, page_block, *backgrounds, *cards, *pictures, fonts]
    tail = block(b"TAIL", -1, b"\x0fnu \x8ar det slut\x85")

    script = f"-- {name}, a sample for Stack Reader."
    head = bytearray(0x800)
    total = len(head) + sum(map(len, rest)) + len(tail)
    struct.pack_into(">I4sii", head, 0, len(head), b"STAK", -1, 0)
    struct.pack_into(">III", head, 16, 10, total, len(head))
    struct.pack_into(">iiiii", head, 36, len(backgrounds), 3001, count, 4001, 2000)
    struct.pack_into(">HH", head, 72, 5, 0x1000)
    struct.pack_into(">i", head, 0x1b0, 1001)
    struct.pack_into(">HH", head, 0x1b8, H, W)
    head[0x600:0x600 + len(script) + 1] = text(script)
    return bytes(head) + b"".join(rest) + tail


def go(name):
    return f'on mouseUp\n  visual effect dissolve\n  go to card "{name}"\nend mouseUp'


def stack():
    title = part(1, (20, 8, 492, 54), "Title", field=True, font=NEW_YORK, size=30, face=1, height=38)
    notes = part(2, (284, 72, 492, 230), "Notes", field=True, font=NEW_YORK, size=19, height=30, lines=True)
    back = part(3, (24, 284, 150, 322), "Contents", go("Contents"), style=3, font=NEW_YORK, size=18, face=1, align=1)
    backgrounds = [background(3001, 3002, 3003, 5001, [], "Cover"),
                   background(3002, 3003, 3001, 5002, [title], "Contents"),
                   background(3003, 3001, 3002, 5002, [title, notes, back], "Creature")]
    creatures = [("Newt", "Smooth newt", "Seen most in May.\nHides under the\nflat stone by day.\nTail like a ribbon.\nCount: 4"),
                 ("Heron", "Grey heron", "Stands so still you\nmiss it. Comes at\nfirst light, leaves\nif the gate bangs.\nCount: 1"),
                 ("Skater", "Pond skater", "Walks on the water\nand never sinks in.\nSix legs, though it\nonly rows with two.\nCount: too many")]
    label = part(1, (124, 66, 340, 174), "Label", field=True, style=2, font=NEW_YORK, size=30, face=1, align=1, height=48)
    begin = part(2, (190, 196, 274, 234), "Open", "on mouseUp\n  visual effect iris open\n  go to next card\nend mouseUp",
                 style=3, font=NEW_YORK, size=18, face=1, align=1)
    cards = [card(4001, 0, 3001, [label, begin], [(-1, "Pond Notes\na field stack")], "Cover"),
             card(4002, 5003, 3002,
                  [part(1 + i, (28, 84 + i * 78, 272, 142 + i * 78), long, go(short), style=3, font=NEW_YORK, size=24, face=1, align=1)
                   for i, (short, long, _) in enumerate(creatures)], [(1, "Who lives here")], "Contents")]
    for i, (short, long, words) in enumerate(creatures):
        # The add-on this asks for was never written. It shows what a stack with a missing one looks like.
        parts = [part(1, (170, 284, 274, 322), "Splash", 'on mouseUp\n  rippleFX "big", 3\nend mouseUp', style=3, font=NEW_YORK,
                      size=18, face=1, align=1)] if short == "Skater" else []
        cards.append(card(4003 + i, 5004 + i, 3003, parts, [(1, long), (2, words)], short))
    pictures = [bitmap(5001, cover()), bitmap(5002, page()), bitmap(5003, reeds(), (300, 72, 491, 321))]
    pictures += [bitmap(5004 + i, draw(), FRAME) for i, draw in enumerate((newt, heron, skater))]

    return assemble("Pond Notes", backgrounds, cards, pictures)


if __name__ == "__main__":
    target = Path(sys.argv[1]) / "PondNotes.stack"
    target.write_bytes(stack())
    print(target, target.stat().st_size)
