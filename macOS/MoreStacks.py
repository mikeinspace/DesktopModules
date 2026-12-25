#!/usr/bin/env python3
"""Writes the samples that Stack Reader lists after Pond Notes: BlockByBlock.stack, LowTide.stack
and WinterSky.stack.

The drawings, words and scripts are original. PondStack.py writes the file format. The few words
inside the drawings need a bold serif font. The bundled files used Source Serif 4 Bold, which has
an open license. Needs Pillow:

    python3 MoreStacks.py Resources SourceSerif4-Bold.ttf
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

from PondStack import H, NEW_YORK, W, assemble, background, bitmap, card, dither, fade, framed, go, page as plate, part

FONT = sys.argv[2] if len(sys.argv) > 2 else "SourceSerif4-Bold.ttf"


# Drawings


def font(size):
    return ImageFont.truetype(FONT, size)


def new(top=255, bottom=None, box=(0, 0, W, H)):
    g = Image.new("L", (W, H), 255)
    d = ImageDraw.Draw(g)
    left, first, right, last = box
    fade(d, (left, first, right - 1, last), top, top if bottom is None else bottom)
    return g, d


def write(d, xy, s, size, fill=0, anchor="mm"):
    d.text(xy, s, font=font(size), fill=fill, anchor=anchor)


# Pages: a name, a picture, fields and buttons. A field holds its box, words, size, whether it is bold,
# its alignment and its look. A button holds its name, box, the card it leads to and its look.
# Buttons without a look are places in the picture.


def page(name, art, fields=(), buttons=(), titled=None):
    return dict(name=name, art=art, fields=list(fields), buttons=list(buttons), title=titled)


ART = (24, 72, 272, 268)  # beside notes
WIDE = (24, 72, 488, 262)  # above words


# Block by Block: Bitcoin in six cards
def coin(d, x, y, r):
    d.ellipse((x - r + 5, y - r + 7, x + r + 5, y + r + 7), fill=30)
    d.ellipse((x - r, y - r, x + r, y + r), fill=0)
    d.ellipse((x - r + 3, y - r + 3, x + r - 3, y + r - 3), fill=235)
    for i in range(48):
        a = i / 48 * 2 * math.pi
        d.line(
            (x + math.cos(a) * (r - 4), y + math.sin(a) * (r - 4), x + math.cos(a) * (r - 9), y + math.sin(a) * (r - 9)), fill=0, width=2
        )
    d.ellipse((x - r + 12, y - r + 12, x + r - 12, y + r - 12), fill=185, outline=0, width=2)
    # The sign, drawn from strokes.
    s = r / 70
    X = lambda v: x + v * s
    Y = lambda v: y + v * s
    w = max(3, round(11 * s))
    d.rectangle((X(-22), Y(-34), X(-11), Y(34)), fill=0)
    for t, b, e in ((-34, 1, 18), (-3, 34, 24)):
        d.rounded_rectangle((X(-22), Y(t), X(e), Y(b)), radius=(Y(b) - Y(t)) / 2.1, outline=0, width=w)
    d.rectangle((X(-30), Y(-34), X(-11), Y(-24)), fill=0)
    d.rectangle((X(-30), Y(24), X(-11), Y(34)), fill=0)
    for v in (-12, 5):
        d.rectangle((X(v), Y(-45), X(v + 7), Y(-32)), fill=0)
        d.rectangle((X(v), Y(32), X(v + 7), Y(45)), fill=0)


def cube(d, x, y, s, label="", face=215):
    k = s * 0.32
    d.polygon([(x, y), (x + k, y - k), (x + s + k, y - k), (x + s, y)], fill=250, outline=0)
    d.polygon([(x + s, y), (x + s + k, y - k), (x + s + k, y + s - k), (x + s, y + s)], fill=60, outline=0)
    d.rectangle((x, y, x + s, y + s), fill=face, outline=0, width=3)
    if label:
        write(d, (x + s / 2, y + s * 0.36), label, int(s * 0.30))
    for i in range(3):
        d.line((x + s * 0.18, y + s * (0.66 + i * 0.1), x + s * (0.82 - i * 0.12), y + s * (0.66 + i * 0.1)), fill=0, width=2)


def link(d, x, y, n=2):
    for i in range(n):
        d.rounded_rectangle((x + i * 17, y - 7, x + i * 17 + 24, y + 7), 7, outline=0, width=5)


def coin_and_blocks():
    g, d = new(70, 235)
    random.seed(21)
    for i in range(7):
        for j in range(3):
            cube(d, -30 + i * 84 + (j % 2) * 36, 238 + j * 44, 52, face=(225, 190, 150)[j])
    coin(d, 408, 112, 82)
    return dither(g)


def first():
    g, d = new(235, 170, ART)
    d.polygon([(44, 118), (170, 92), (206, 236), (80, 262)], fill=30)
    d.polygon([(40, 112), (166, 86), (202, 230), (76, 256)], fill=255, outline=0)
    t = Image.new("L", (130, 148), 255)
    q = ImageDraw.Draw(t)
    write(q, (65, 14), "THE DAILY", 17)
    q.line((4, 27, 126, 27), fill=0, width=2)
    for i, w in enumerate((118, 100, 112)):
        q.rectangle((6, 34 + i * 11, 6 + w, 40 + i * 11), fill=0)
    q.rectangle((6, 72, 60, 112), fill=120, outline=0)
    for i in range(6):
        q.line((68, 74 + i * 8, 122 - (i % 3) * 8, 74 + i * 8), fill=0, width=2)
    for i in range(3):
        q.line((6, 122 + i * 8, 122 - (i % 2) * 20, 122 + i * 8), fill=0, width=2)
    r = t.rotate(11.7, expand=True, fillcolor=0, resample=Image.BICUBIC)
    m = Image.new("L", t.size, 255).rotate(11.7, expand=True)
    g.paste(r, (42, 86), m)
    d = ImageDraw.Draw(g)
    cube(d, 178, 178, 66, "0", face=240)
    return framed(g, ART)


def chain(broken=False):
    g, d = new(250, 205, WIDE)
    d.rectangle((26, 226, 486, 260), fill=120)
    xs = (52, 202, 352)
    for i, x in enumerate(xs):
        y = 134
        if broken and i == 1:
            t, q = new(255)
            m = Image.new("L", (W, H), 0)
            mq = ImageDraw.Draw(m)
            cube(q, x, y, 84, "2", face=255)
            k = 27
            mq.polygon([(x, y), (x + k, y - k), (x + 84 + k, y - k), (x + 84 + k, y + 84 - k), (x + 84, y + 84), (x, y + 84)], fill=255)
            c = (x + 42, y + 40)
            t = t.rotate(-13, center=c, translate=(0, 5), resample=Image.BICUBIC, fillcolor=255)
            m = m.rotate(-13, center=c, translate=(0, 5))
            g.paste(t, (0, 0), m)
            d = ImageDraw.Draw(g)
        else:
            cube(d, x, y, 84, str(i + 1), face=235)
        if i < 2 and not broken:
            link(d, x + 108, 176, 2)
    if broken:
        for x, y, a in ((166, 206, 20), (178, 152, -30), (322, 212, 10), (326, 150, 40)):
            t = Image.new("L", (40, 40), 0)
            q = ImageDraw.Draw(t)
            q.arc((8, 13, 32, 27), 30, 300, fill=255, width=5)
            g.paste(0, (x - 20, y - 20), t.rotate(a))
        d = ImageDraw.Draw(g)
        for cx in (168, 336):
            for a in range(0, 360, 45):
                d.line(
                    (
                        cx + math.cos(math.radians(a)) * 14,
                        110 + math.sin(math.radians(a)) * 10,
                        cx + math.cos(math.radians(a)) * 24,
                        110 + math.sin(math.radians(a)) * 18,
                    ),
                    fill=0,
                    width=3,
                )
    return framed(g, WIDE)


def miners():
    g, d = new(120, 200, WIDE)
    random.seed(3)
    for r in range(3):
        for c in range(7):
            x, y = 40 + c * 64, 84 + r * 50
            d.rectangle((x, y, x + 56, y + 42), fill=25, outline=0, width=2)
            d.ellipse((x + 6, y + 7, x + 34, y + 35), fill=200, outline=255, width=2)
            a = random.random() * 2
            for k in range(3):
                b = a + k * 2.094
                d.polygon(
                    [
                        (x + 20, y + 21),
                        (x + 20 + 13 * math.cos(b), y + 21 + 13 * math.sin(b)),
                        (x + 20 + 12 * math.cos(b + 0.7), y + 21 + 12 * math.sin(b + 0.7)),
                    ],
                    fill=40,
                )
            for k in range(4):
                d.rectangle((x + 41, y + 8 + k * 7, x + 49, y + 11 + k * 7), fill=255 if random.random() < 0.6 else 90)
    d.rectangle((24, 238, 487, 261), fill=60)
    # The one that guessed right.
    x, y = 40 + 4 * 64, 84 + 50
    for a in range(0, 360, 30):
        d.line(
            (
                x + 28 + math.cos(math.radians(a)) * 36,
                y + 21 + math.sin(math.radians(a)) * 30,
                x + 28 + math.cos(math.radians(a)) * 52,
                y + 21 + math.sin(math.radians(a)) * 44,
            ),
            fill=255,
            width=4,
        )
    d.rectangle((x - 3, y - 3, x + 59, y + 45), fill=255, outline=0, width=3)
    write(d, (x + 28, y + 20), "Yes!", 21)
    return framed(g, WIDE)


def halving():
    g, d = new(255, 225, WIDE)
    data = [("2009", "50", 50), ("2012", "25", 25), ("2016", "12.5", 12.5), ("2020", "6.25", 6.25), ("2024", "3.125", 3.125)]
    for i, (year, n, v) in enumerate(data):
        x = 50 + i * 86
        h = max(5, v * 2.35)
        y = 236 - h
        d.rectangle((x + 5, y - 5, x + 63, 236), fill=0)
        fade(d, (x, int(y), x + 58, 236), 90 + i * 20, 180)
        d.rectangle((x, y, x + 58, 236), outline=0, width=2)
        if i:
            tw = d.textlength(n, font=font(20))
            d.rectangle((x + 29 - tw / 2 - 4, y - 34, x + 29 + tw / 2 + 4, y - 10), fill=255)
            write(d, (x + 29, y - 22), n, 20)
        else:
            d.rectangle((x + 10, y + 8, x + 48, y + 34), fill=255)
            write(d, (x + 29, y + 20), n, 20)
        d.rectangle((x + 2, 240, x + 56, 258), fill=255)
        write(d, (x + 29, 248), year, 15)
    d.line((36, 237, 476, 237), fill=0, width=3)
    return framed(g, WIDE)


def pizza():
    g, d = new(200, 120, ART)
    for x in range(30, 272, 40):
        d.line((x, 74, x, 266), fill=100, width=1)
    for cx, cy, r, cut in ((112, 146, 62, True), (190, 204, 58, False)):
        d.ellipse((cx - r + 5, cy - r * 0.9 + 8, cx + r + 5, cy + r * 0.9 + 8), fill=0)
        d.ellipse((cx - r, cy - r * 0.9, cx + r, cy + r * 0.9), fill=150, outline=0, width=2)
        d.ellipse((cx - r + 9, cy - (r - 9) * 0.9, cx + r - 9, cy + (r - 9) * 0.9), fill=240, outline=60)
        random.seed(cx)
        for i in range(11):
            a = i * 2.4
            q = 10 + (i * 7) % (r - 24)
            x, y = cx + math.cos(a) * q, cy + math.sin(a) * q * 0.9
            d.ellipse((x - 7, y - 6, x + 7, y + 6), fill=70, outline=0)
        for i in range(4):
            a = math.radians(i * 45 + 10)
            d.line(
                (
                    cx - math.cos(a) * (r - 6),
                    cy - math.sin(a) * (r - 6) * 0.9,
                    cx + math.cos(a) * (r - 6),
                    cy + math.sin(a) * (r - 6) * 0.9,
                ),
                fill=0,
                width=1,
            )
        if cut:
            d.polygon([(cx, cy), (cx - r - 3, cy - 24), (cx - r - 3, cy + 22)], fill=165)
            d.line([(cx - r + 2, cy - 21), (cx, cy), (cx - r + 2, cy + 19)], fill=0, width=2)
    return framed(g, ART)


NEXT, HOME, BACK = (404, 288, 488, 324), (310, 288, 394, 324), (24, 284, 150, 322)


def notes(words):
    return ((286, 72, 494, 268), words, 17, False, "left", "lines")


def under(words, right=300):
    return ((24, 272, right, 330), words, 16, False, "left", "")


def nextbar():
    return [("Start", HOME, "Cover", "key"), ("Next", NEXT, "+1", "key")]


BLOCK_BY_BLOCK = dict(
    name="Block by Block",
    file="BlockByBlock",
    pages=[
        page(
            "Cover",
            coin_and_blocks,
            [((28, 56, 300, 168), "Block by Block\nBitcoin in six cards", 30, True, "center", "box")],
            [("Begin", (108, 184, 216, 222), "+1", "key")],
        ),
        page(
            "First block",
            first,
            [notes("3 January 2009.\nSatoshi Nakamoto\nmakes block zero\nand hides that day’s\nheadline inside,\nabout a bank bailout.")],
            nextbar(),
            "The first block",
        ),
        page(
            "Chain",
            lambda: chain(),
            [under("Each block carries the fingerprint\nof the one before it.", 290)],
            [("Change 2", (300, 288, 394, 324), "Broken", "key"), ("Next", NEXT, "Miners", "key")],
            "The chain",
        ),
        page(
            "Broken",
            lambda: chain(True),
            [under("Change one, and nothing after it\nfits. Everyone can see.", 290)],
            [("Put it back", (290, 288, 394, 324), "Chain", "key"), ("Next", NEXT, "Miners", "key")],
            "The broken chain",
        ),
        page(
            "Miners",
            miners,
            [under("Machines race to guess a number.\nOne wins about every ten minutes.", 305)],
            [("Start", (314, 288, 394, 324), "Cover", "key"), ("Next", NEXT, "+1", "key")],
            "The miners",
        ),
        page(
            "Halving",
            halving,
            [under("New bitcoin per block, halved every\nfour years. The cap is 21 million.", 305)],
            [("Start", (314, 288, 394, 324), "Cover", "key"), ("Next", NEXT, "+1", "key")],
            "The halving",
        ),
        page(
            "Pizza",
            pizza,
            [notes("22 May 2010.\nLaszlo Hanyecz pays\n10,000 bitcoin\nfor two pizzas.\nIt is remembered as\nBitcoin Pizza Day.")],
            [("Start", NEXT, "Cover", "key")],
            "Two pizzas",
        ),
    ],
)


# Low Tide: a place to explore, where every way on is a click in the picture
def stars(d, n, box, seed=1):
    random.seed(seed)
    for _ in range(n):
        x, y = random.randrange(box[0], box[2]), random.randrange(box[1], box[3])
        d.rectangle((x, y, x + random.randrange(2), y + random.randrange(2)), fill=255)


def tower(d, x, base, h, w, lit=False):
    top = base - h
    d.polygon([(x - w, base), (x - w * 0.62, top), (x + w * 0.62, top), (x + w, base)], fill=240, outline=0)
    for i in (1, 3):
        a, b = i / 5, (i + 1) / 5
        f = lambda t: w - (w * 0.38) * t
        d.polygon([(x - f(a), base - h * a), (x - f(b), base - h * b), (x + f(b), base - h * b), (x + f(a), base - h * a)], fill=40)
    d.rectangle((x - w * 0.85, top - 5, x + w * 0.85, top), fill=0)
    d.rectangle((x - w * 0.45, top - 30, x + w * 0.45, top - 5), fill=255 if lit else 90, outline=0, width=3)
    d.line((x, top - 30, x, top - 5), fill=0, width=2)
    d.polygon([(x - w * 0.6, top - 30), (x, top - 50), (x + w * 0.6, top - 30)], fill=0)
    d.line((x, top - 50, x, top - 60), fill=0, width=2)


def sea(d, y0, y1, a, b, seed=2):
    fade(d, (0, y0, W, y1), a, b)
    random.seed(seed)
    for _ in range(80):
        y = random.randrange(y0 + 4, y1)
        x = random.randrange(W)
        n = 4 + (y - y0) // 6
        d.line((x, y, x + n, y), fill=min(255, a + 70))


def shore():
    g, d = new(35, 150)
    stars(d, 90, (0, 0, W, 130), 5)
    d.ellipse((60, 34, 104, 78), fill=255)
    d.ellipse((74, 28, 114, 70), fill=48)
    sea(d, 176, 262, 90, 60)
    d.polygon([(250, 214), (286, 180), (330, 164), (420, 162), (470, 184), (512, 192), (512, 262), (230, 262)], fill=30)
    tower(d, 372, 170, 96, 27)
    d.rectangle((402, 142, 446, 172), fill=215, outline=0)
    d.polygon([(396, 142), (424, 122), (452, 142)], fill=10)
    d.rectangle((418, 152, 428, 172), fill=0)
    d.polygon([(0, 244), (120, 232), (260, 240), (400, 228), (512, 240), (512, 342), (0, 342)], fill=195)
    d.polygon([(424, 172), (432, 172), (390, 206), (400, 230), (330, 342), (214, 342), (352, 232), (356, 208)], fill=250)
    random.seed(8)
    for _ in range(46):
        x, y = random.randrange(W), random.randrange(256, 338)
        r = random.randrange(2, 6)
        d.ellipse((x - r, y - r // 2, x + r, y + r // 2), fill=110)
    d.polygon([(34, 268), (190, 258), (172, 304), (62, 312)], fill=0)
    d.polygon([(44, 272), (180, 263), (174, 274), (54, 284)], fill=150)
    for x in (80, 116, 150):
        d.line((x, 269, x + 5, 281), fill=0, width=5)
    d.line((58, 262, 206, 296), fill=0, width=4)
    d.ellipse((196, 288, 222, 302), fill=0)
    return dither(g)


def pot(d, x, y, s=1.0):
    d.polygon([(x - 20 * s, y - 34 * s), (x + 20 * s, y - 34 * s), (x + 15 * s, y), (x - 15 * s, y)], fill=130, outline=0)
    d.rectangle((x - 23 * s, y - 42 * s, x + 23 * s, y - 33 * s), fill=170, outline=0, width=2)
    for i in range(-3, 4):
        d.line([(x, y - 42 * s), (x + i * 5 * s, y - 58 * s), (x + i * 9 * s, y - 70 * s + abs(i) * 5)], fill=0, width=3)


def steps(show=None):
    g, d = new(120, 90)
    for r in range(13):
        for c in range(-1, 10):
            x, y = c * 60 + (r % 2) * 30, r * 20
            random.seed(r * 31 + c)
            d.rectangle((x, y, x + 58, y + 18), fill=random.randrange(150, 200))
    d.rectangle((166, 26, 346, 262), fill=235, outline=0, width=3)
    d.rectangle((182, 44, 330, 262), fill=45, outline=0, width=3)
    for x in range(207, 330, 25):
        d.line((x, 46, x, 262), fill=0, width=3)
    for y in (84, 204):
        d.rectangle((184, y, 292, y + 12), fill=0)
        [d.ellipse((x, y + 3, x + 5, y + 8), fill=200) for x in (194, 232, 270)]
    d.ellipse((294, 142, 318, 166), fill=200, outline=0, width=2)
    d.ellipse((302, 148, 310, 156), fill=0)
    d.rectangle((304, 154, 308, 163), fill=0)
    d.rectangle((60, 60, 128, 130), fill=20, outline=0, width=4)
    d.line((94, 60, 94, 130), fill=235, width=4)
    d.line((60, 95, 128, 95), fill=235, width=4)
    d.line((404, 60, 404, 90), fill=0, width=4)
    d.rounded_rectangle((388, 88, 420, 128), 5, fill=255, outline=0, width=4)
    d.rectangle((0, 262, W, 292), fill=225)
    d.line((0, 262, W, 262), fill=0, width=3)
    d.rectangle((0, 292, W, H), fill=165)
    d.line((0, 292, W, 292), fill=0, width=3)
    for i, x in enumerate((60, 126, 420)):
        if show == i:  # Tipped aside.
            im = Image.new("L", (W, H), 255)
            m = Image.new("L", (W, H), 0)
            pot(ImageDraw.Draw(im), x, 286, 0.95)
            mm = ImageDraw.Draw(m)
            mm.polygon([(x - 23, 244), (x + 23, 244), (x + 15, 288), (x - 15, 288)], fill=255)
            for k in range(-3, 4):
                mm.line([(x, 246), (x + k * 5, 230), (x + k * 9, 219 + abs(k) * 5)], fill=255, width=3)
            shift = 0 if i == 1 else 4
            im = im.rotate(-74, center=(x, 286), translate=(shift, 2))
            m = m.rotate(-74, center=(x, 286), translate=(shift, 2))
            g.paste(im, (0, 0), m)
            d = ImageDraw.Draw(g)
        else:
            pot(d, x, 286, 0.95)
    if show == 0:
        x, y = 40, 312
        for s in (-1, 1):
            for k in range(3):
                d.line(
                    [(x + s * 14, y + k * 4), (x + s * (26 + k * 2), y - 6 + k * 6), (x + s * (30 + k * 2), y + 8 + k * 5)], fill=0, width=3
                )
            d.line([(x + s * 14, y - 5), (x + s * 26, y - 18)], fill=0, width=4)
            d.ellipse((x + s * 27 - 8, y - 32, x + s * 27 + 8, y - 16), fill=0)
            d.polygon([(x + s * 27, y - 22), (x + s * 27 - 5, y - 34), (x + s * 27 + 5, y - 34)], fill=165)
        d.ellipse((x - 20, y - 11, x + 20, y + 13), fill=60, outline=0, width=2)
        for s in (-6, 6):
            d.line((x + s, y - 10, x + s, y - 17), fill=0, width=2)
            d.ellipse((x + s - 3, y - 21, x + s + 3, y - 15), fill=0)
    if show == 2:
        x, y = 392, 314
        d.ellipse((x - 12, y - 11, x + 12, y + 11), outline=0, width=6)
        d.ellipse((x - 10, y - 9, x + 10, y + 9), outline=255, width=2)
        d.rectangle((x + 10, y - 3, x + 54, y + 3), fill=0)
        d.rectangle((x + 38, y, x + 43, y + 12), fill=0)
        d.rectangle((x + 48, y, x + 53, y + 15), fill=0)
        for a in range(200, 341, 28):
            d.line(
                (
                    x + math.cos(math.radians(a)) * 18,
                    y + math.sin(math.radians(a)) * 16,
                    x + math.cos(math.radians(a)) * 27,
                    y + math.sin(math.radians(a)) * 24,
                ),
                fill=255,
                width=3,
            )
    return dither(g)


def hall():
    g, d = new(110, 170)
    fade(d, (0, 230, W, H), 200, 130)
    d.polygon([(0, 0), (0, 262), (60, 230), (60, 0)], fill=90)
    d.polygon([(W, 0), (W, 262), (452, 230), (452, 0)], fill=70)
    d.ellipse((92, 40, 164, 112), fill=20, outline=0, width=6)
    d.ellipse((104, 52, 152, 100), fill=60)
    d.line((128, 40, 128, 112), fill=230, width=4)
    d.line((92, 76, 164, 76), fill=230, width=4)
    d.rectangle((342, 0, 352, 262), fill=20)
    for i in range(11):
        a = i * 0.48
        y = 262 - i * 26
        x = 347 + math.cos(a) * 84
        w = abs(math.cos(a))
        d.polygon(
            [(347, y), (x, y + 6 * math.sin(a) - 4), (x, y + 6 * math.sin(a) + 10), (347, y + 11)],
            fill=int(225 - 60 * math.sin(a)),
            outline=0,
        )
        d.line((x, y - 2, x, y - 34), fill=0, width=3)
        if i:
            d.line((px, py - 34, x, y - 34), fill=0, width=4)
        px, py = x, y
    d.polygon([(70, 214), (232, 214), (254, 240), (52, 240)], fill=210, outline=0)
    d.rectangle((52, 240, 254, 252), fill=60, outline=0)
    for x in (62, 238):
        d.rectangle((x, 252, x + 9, 316), fill=20)
    d.polygon([(112, 222), (152, 218), (192, 222), (202, 235), (152, 231), (102, 235)], fill=255, outline=0)
    d.line((152, 218, 152, 231), fill=0, width=2)
    for i in range(3):
        d.line((116 - i * 2, 224 + i * 3, 146, 221 + i * 3), fill=0)
        d.line((158, 221 + i * 3, 188 + i * 2, 224 + i * 3), fill=0)
    d.rectangle((212, 180, 230, 222), fill=245, outline=0, width=2)
    d.polygon([(221, 150), (228, 168), (221, 178), (214, 168)], fill=255, outline=0)
    return dither(g)


def logbook():
    g, d = new(95, 60)
    d.polygon([(22, 30), (256, 44), (490, 30), (498, 316), (256, 332), (14, 316)], fill=0)
    d.polygon([(30, 34), (256, 48), (256, 322), (24, 308)], fill=255)
    d.polygon([(482, 34), (256, 48), (256, 322), (488, 308)], fill=255)
    fade(d, (242, 52, 256, 320), 235, 200)
    fade(d, (257, 52, 266, 320), 200, 235)
    d.line((256, 48, 256, 322), fill=0, width=2)
    tower(d, 372, 226, 116, 30, True)
    for a in (-24, -8, 8, 24):
        for s in (-1, 1):
            d.line((372 + s * 34, 90 + a * 0.3, 372 + s * 84, 90 + a * 1.3), fill=0, width=2)
    d.line((310, 227, 438, 227), fill=0, width=2)
    return dither(g)


def lamp(lit=False):
    g, d = new(20, 80)
    stars(d, 110, (0, 0, W, 170), 12)
    sea(d, 196, 262, 70, 40, 3)
    if lit:
        b = Image.new("L", (W, H), 0)
        q = ImageDraw.Draw(b)
        q.polygon([(256, 150), (0, 40), (0, 214)], fill=255)
        q.polygon([(256, 150), (512, 40), (512, 214)], fill=255)
        g.paste(250, (0, 0), b)
        d = ImageDraw.Draw(g)
        for x, y, s in ((58, 194, 1),):
            d.polygon([(x - 26, y), (x + 26, y), (x + 18, y + 11), (x - 18, y + 11)], fill=0)
            d.line((x, y, x, y - 34), fill=0, width=3)
            d.polygon([(x + 3, y - 32), (x + 22, y - 5), (x + 3, y - 5)], fill=120, outline=0)
            d.polygon([(x - 3, y - 28), (x - 17, y - 5), (x - 3, y - 5)], fill=200, outline=0)
    for x in (0, 104, 398, 502):
        d.rectangle((x, 0, x + 10, 262), fill=0)
        d.line((x + 3, 0, x + 3, 262), fill=170)
    d.rectangle((0, 0, W, 16), fill=0)
    d.rectangle((0, 254, W, H), fill=130 if lit else 70)
    d.line((0, 254, W, 254), fill=0, width=5)
    d.line((0, 258, W, 258), fill=220)
    d.polygon([(196, 300), (214, 236), (298, 236), (316, 300)], fill=50, outline=0)
    d.rectangle((184, 300, 328, 316), fill=20)
    d.rectangle((202, 226, 310, 238), fill=200, outline=0, width=2)
    glow = 255 if lit else 150
    d.ellipse((192, 72, 320, 228), fill=glow, outline=0, width=4)
    for i in range(1, 6):
        k = i * 12
        d.ellipse((192 + k, 72 + k * 1.2, 320 - k, 228 - k * 1.2), outline=0 if not lit else 120, width=2)
    d.rectangle((250, 146, 262, 226), fill=0 if not lit else 90)
    if lit:
        d.polygon([(256, 108), (274, 142), (256, 162), (238, 142)], fill=0)
        d.polygon([(256, 118), (268, 142), (256, 156), (244, 142)], fill=255)
    else:
        d.line((256, 146, 260, 134), fill=0, width=3)
    d.polygon([(206, 72), (256, 44), (306, 72)], fill=60, outline=0)
    d.rectangle((200, 68, 312, 78), fill=200, outline=0, width=2)
    return dither(g)


def say(words, box=(16, 296, 496, 334)):
    return (box, words, 17, False, "left", "box")


LOW_TIDE = dict(
    name="Low Tide",
    file="LowTide",
    pages=[
        page(
            "Shore",
            lambda: shore(),
            [
                ((20, 96, 236, 176), "Low Tide\nA place to explore", 28, True, "center", "box"),
                say("The lamp is out. Click the path, the boat or the tower.", (16, 304, 496, 334)),
            ],
            [
                ("The path", (320, 172, 440, 300), "Door", ""),
                ("The boat", (30, 254, 224, 302), "Boat", ""),
                ("The tower", (330, 14, 454, 171), "Door", ""),
            ],
        ),
        page(
            "Boat",
            lambda: shore(),
            [say("Dry inside. Painted on the seat: “The key lives with the plants. Mind the crab.”", (20, 96, 280, 172))],
            [("The path", (320, 172, 440, 280), "Door", ""), ("The tower", (330, 14, 454, 171), "Door", "")],
        ),
        page(
            "Door",
            lambda: steps(),
            [say("Locked. There are three plant pots on the step.", (16, 304, 496, 334))],
            [
                ("First pot", (36, 212, 92, 290), "Crab", ""),
                ("Second pot", (100, 212, 154, 290), "Nothing", ""),
                ("Third pot", (394, 212, 448, 290), "Key", ""),
                ("Door", (182, 44, 330, 262), "Locked", ""),
            ],
        ),
        page(
            "Locked",
            lambda: steps(),
            [say("It won’t move. Try the pots.", (16, 304, 496, 334))],
            [
                ("First pot", (36, 212, 92, 290), "Crab", ""),
                ("Second pot", (100, 212, 154, 290), "Nothing", ""),
                ("Third pot", (394, 212, 448, 290), "Key", ""),
            ],
        ),
        page(
            "Nothing",
            lambda: steps(1),
            [say("Only a dry patch of stone.", (206, 304, 496, 334))],
            [("First pot", (36, 212, 92, 290), "Crab", ""), ("Third pot", (394, 212, 448, 290), "Key", "")],
        ),
        page(
            "Crab",
            lambda: steps(0),
            [say("A crab. It was asleep.", (206, 304, 496, 334))],
            [("Second pot", (100, 212, 154, 290), "Nothing", ""), ("Third pot", (394, 212, 448, 290), "Key", "")],
        ),
        page(
            "Key",
            lambda: steps(2),
            [say("A key! Click the door to use it.", (16, 304, 340, 334))],
            [("Door", (182, 44, 330, 262), "Hall", "")],
        ),
        page(
            "Hall",
            hall,
            [say("Stairs go up. A book lies open on the table.", (16, 304, 496, 334))],
            [("Logbook", (60, 150, 254, 256), "Logbook", ""), ("Stairs", (262, 0, 452, 280), "Lamp", "")],
        ),
        page(
            "Logbook",
            logbook,
            [
                (
                    (38, 62, 244, 300),
                    "14 October\nFog all day.\nOne boat home.\n\n15 October\nGone for matches.\nIf I am late, please\nlight the lamp.",
                    18,
                    False,
                    "left",
                    "",
                )
            ],
            [("Close", (330, 256, 414, 292), "Hall", "key")],
        ),
        page(
            "Lamp",
            lambda: lamp(),
            [say("Cold glass, and one match left. Click the lamp.", (16, 304, 496, 334))],
            [("The lamp", (192, 44, 320, 300), "Lit", "")],
        ),
        page(
            "Lit",
            lambda: lamp(True),
            [say("It catches. Far out, a sail turns for home.", (16, 304, 380, 334))],
            [("Again", (396, 300, 492, 336), "Shore", "key")],
        ),
    ],
)

# Winter Sky: a chart to click

# Right ascension in hours, declination in degrees and magnitude, to chart accuracy.
STARS = {
    "Betelgeuse": (5.92, 7.4, 0.5),
    "Bellatrix": (5.42, 6.35, 1.6),
    "Alnitak": (5.68, -1.94, 1.8),
    "Alnilam": (5.60, -1.2, 1.7),
    "Mintaka": (5.53, -0.3, 2.2),
    "Saiph": (5.80, -9.67, 2.1),
    "Rigel": (5.24, -8.2, 0.1),
    "Meissa": (5.585, 9.93, 3.4),
    "Aldebaran": (4.60, 16.5, 0.9),
    "Elnath": (5.44, 28.6, 1.7),
    "zTau": (5.63, 21.1, 3),
    "gTau": (4.33, 15.63, 3.6),
    "eTau": (4.48, 19.18, 3.5),
    "dTau": (4.38, 17.54, 3.8),
    "lTau": (4.01, 12.49, 3.4),
    "Pleiades": (3.79, 24.1, 2.9),
    "Castor": (7.577, 31.9, 1.6),
    "Pollux": (7.755, 28.0, 1.1),
    "Alhena": (6.63, 16.4, 1.9),
    "eGem": (6.732, 25.13, 3),
    "mGem": (6.383, 22.51, 2.9),
    "nGem": (6.248, 22.5, 3.3),
    "dGem": (7.335, 21.98, 3.5),
    "zGem": (7.068, 20.57, 3.8),
    "xGem": (6.755, 12.9, 3.4),
    "tGem": (7.185, 30.25, 4.4),
    "Sirius": (6.752, -16.7, -1.5),
    "Mirzam": (6.378, -17.96, 2),
    "Adhara": (6.977, -28.97, 1.5),
    "Wezen": (7.14, -26.39, 1.8),
    "Aludra": (7.40, -29.3, 2.4),
    "o2CMa": (7.05, -23.83, 3),
    "Furud": (6.338, -30.06, 3),
    "Procyon": (7.655, 5.2, 0.4),
}
LINES = {
    "Orion": "Betelgeuse-Bellatrix Betelgeuse-Alnitak Bellatrix-Mintaka Mintaka-Alnilam Alnilam-Alnitak Alnitak-Saiph Mintaka-Rigel Rigel-Saiph Betelgeuse-Meissa Meissa-Bellatrix",
    "Taurus": "zTau-Aldebaran Aldebaran-gTau gTau-dTau dTau-eTau eTau-Elnath gTau-lTau",
    "Gemini": "Castor-tGem tGem-eGem eGem-mGem mGem-nGem Castor-Pollux Pollux-dGem dGem-zGem zGem-Alhena dGem-xGem",
    "Great Dog": "Sirius-Mirzam Sirius-o2CMa o2CMa-Wezen Wezen-Aludra Wezen-Adhara Adhara-Furud",
}


def star(d, x, y, m, k=1.0):
    r = max(1, (3.9 - m) * 1.05 * k)
    d.ellipse((x - r, y - r, x + r, y + r), fill=255)
    if m < 1.2:
        for a in (0, 90, 180, 270):
            d.line((x, y, x + math.cos(math.radians(a)) * r * 2.3, y + math.sin(math.radians(a)) * r * 2.3), fill=255, width=1)


def sky(view, names, labels=(), seed=4, box=(0, 0, W, H), k=1.0, n=200):
    ra0, dec0, scale = view
    g, d = new(12, 40, box)
    stars(d, n, box, seed)
    cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2

    def at(s):
        ra, dec, _ = STARS[s]
        return cx - (ra - ra0) * 15 * math.cos(math.radians(dec0)) * scale, cy - (dec - dec0) * scale

    for c in names:
        for pair in LINES[c].split():
            a, b = map(at, pair.split("-"))
            d.line((*a, *b), fill=125, width=2)
    for s in STARS:
        x, y = at(s)
        if box[0] < x < box[2] and box[1] < y < box[3] and s != "Pleiades":
            star(d, x, y, STARS[s][2], k)
    x, y = at("Pleiades")
    if box[0] + 6 < x < box[2] - 12 and box[1] + 6 < y < box[3] - 6:
        for dx, dy in ((0, 0), (6, -2), (9, 4), (3, 6), (-3, -5), (13, 1)):
            d.ellipse((x + dx * k - 1.6 * k, y + dy * k - 1.6 * k, x + dx * k + 1.6 * k, y + dy * k + 1.6 * k), fill=255)
    im = dither(g)
    d = ImageDraw.Draw(im)
    for s, text, dx, dy, size in labels:
        x, y = at(s) if s in STARS else s
        w = font(size).getlength(text)
        d.rectangle((x + dx - w / 2 - 3, y + dy - size * 0.62, x + dx + w / 2 + 3, y + dy + size * 0.62), fill=0)
        # Drawn smoothly first, because letters drawn in one bit are spaced unevenly.
        words = Image.new("L", (W, H), 0)
        ImageDraw.Draw(words).text((x + dx, y + dy), text, font=font(size), fill=255, anchor="mm")
        im.paste(1, (0, 0), words.point(lambda v: 255 if v > 110 else 0).convert("1"))
    if box != (0, 0, W, H):
        d.rectangle((box[0], box[1], box[2] - 1, box[3] - 1), outline=0, width=2)
    return im


CHART_VIEW = (5.85, 3.5, 4.55)


def chart():
    return sky(
        CHART_VIEW,
        LINES,
        [
            ("Alnilam", "Orion", -58, 6, 17),
            ("Aldebaran", "Taurus", -12, 22, 17),
            ("Pollux", "Gemini", -50, 0, 17),
            ("Adhara", "Great  Dog", 52, -26, 17),
            ("Pleiades", "Pleiades", 0, 20, 13),
            ("Sirius", "Sirius", -36, 0, 13),
            ("Procyon", "Procyon", 0, 16, 13),
        ],
    )


def spot(names, pad=16):
    ra0, dec0, sc = CHART_VIEW
    pts = [(256 - (STARS[s][0] - ra0) * 15 * math.cos(math.radians(dec0)) * sc, 171 - (STARS[s][1] - dec0) * sc) for s in names]
    x, y = zip(*pts)
    return tuple(int(v) for v in (max(0, min(x) - pad), max(0, min(y) - pad), min(W, max(x) + pad), min(H, max(y) + pad)))


def names_of(c):
    return {s for p in LINES[c].split() for s in p.split("-")}


def night_and_cabin():
    g, d = new(12, 120)
    stars(d, 260, (0, 0, W, 260), 9)
    for pair in LINES["Orion"].split():
        a, b = [(400 - (STARS[s][0] - 5.6) * 15 * 9, 104 - (STARS[s][1]) * 9) for s in pair.split("-")]
        d.line((*a, *b), fill=130, width=2)
    for s in names_of("Orion"):
        star(d, 400 - (STARS[s][0] - 5.6) * 135, 104 - STARS[s][1] * 9, STARS[s][2], 1.5)
    d.polygon([(0, 282), (90, 250), (190, 274), (300, 240), (420, 268), (512, 246), (512, 342), (0, 342)], fill=225)
    for x, y, h in ((30, 290, 74), (66, 300, 54), (452, 288, 84), (490, 296, 60), (408, 300, 44)):
        for i in range(3):
            d.polygon(
                [
                    (x - h * 0.3 + i * h * 0.05, y - i * h * 0.26),
                    (x, y - h * 0.5 - i * h * 0.25),
                    (x + h * 0.3 - i * h * 0.05, y - i * h * 0.26),
                ],
                fill=20,
            )
    d.rectangle((196, 262, 250, 296), fill=40)
    d.polygon([(188, 264), (223, 238), (258, 264)], fill=250, outline=0)
    d.rectangle((216, 272, 230, 286), fill=255)
    return dither(g)


BOX = (24, 72, 300, 268)


def zoom(c, view, labels):
    return lambda: sky(view, [c], labels, 6, BOX, 1.5, 70)


def about(words):
    return ((312, 72, 494, 268), words, 17, False, "left", "lines")


TO_CHART = [("Chart", BACK, "Chart", "key")]
WINTER_SKY = dict(
    name="Winter Sky",
    file="WinterSky",
    pages=[
        page(
            "Cover",
            night_and_cabin,
            [((36, 52, 270, 156), "Winter Sky\na chart to click", 30, True, "center", "box")],
            [("Look up", (94, 172, 212, 210), "Chart", "key")],
        ),
        page(
            "Chart",
            chart,
            [],
            [
                ("Orion", spot(names_of("Orion")), "Orion", ""),
                ("Taurus", spot(names_of("Taurus") - {"zTau"} | {"Pleiades"}), "Taurus", ""),
                ("Gemini", spot(names_of("Gemini")), "Gemini", ""),
                ("Great Dog", spot(names_of("Great Dog")), "Great Dog", ""),
            ],
        ),
        page(
            "Orion",
            zoom(
                "Orion",
                (5.58, 0.3, 8.0),
                [("Betelgeuse", "Betelgeuse", -52, 0, 13), ("Rigel", "Rigel", 34, 0, 13), ("Alnitak", "The belt", -42, 4, 13)],
            ),
            [about("The hunter.\nFind three stars in\na row: that’s the\nbelt. Betelgeuse\nglows red, Rigel\nblue-white.")],
            TO_CHART,
            "Orion",
        ),
        page(
            "Taurus",
            zoom("Taurus", (4.72, 20.6, 8.6), [("Aldebaran", "Aldebaran", -16, 20, 13), ("Pleiades", "Pleiades", -6, 22, 13)]),
            [about("The bull.\nAldebaran is the\neye. Nearby are the\nPleiades, a cluster.\nMost people can\ncount six stars.")],
            TO_CHART,
            "Taurus",
        ),
        page(
            "Gemini",
            zoom("Gemini", (6.98, 22.6, 7.8), [("Castor", "Castor", 6, -16, 13), ("Pollux", "Pollux", -27, 15, 13)]),
            [about("The twins.\nCastor and Pollux\nare the two heads.\nThe Geminids fall\nfrom here each\nDecember.")],
            TO_CHART,
            "Gemini",
        ),
        page(
            "Great Dog",
            zoom("Great Dog", (6.86, -23.2, 9.4), [("Sirius", "Sirius", -38, 0, 13), ("Adhara", "Adhara", 6, 18, 13)]),
            [about("Orion’s dog.\nSirius is the\nbrightest star at\nnight. Its light\ntakes about nine\nyears to arrive.")],
            TO_CHART,
            "The great dog",
        ),
    ],
)


# The stacks


def field(number, box, words, size, face, align, look):
    style = 4 if look == "box" else 0
    height = 31 if look == "lines" else round(size * 1.3)
    return part(
        number, box, "", field=True, style=style, size=size, face=face, align=align, font=NEW_YORK, height=height, lines=look == "lines"
    ), (-number, words)


def fields(item):
    """Every field of a page as (box, words, size, face, align, look), with a cover's two lines apart."""
    if item["title"]:
        yield (20, 8, 492, 54), item["title"], 30, 1, 0, ""
    for box, words, size, bold, align, look in item["fields"]:
        if align != "center":
            yield box, words, size, int(bold), 0, look
            continue
        left, top, right, bottom = box
        middle = (top + bottom) // 2
        first, second = words.split("\n")
        yield box, "", size, 0, 0, "box"
        yield (left + 4, middle - 40, right - 6, middle + 6), first, size, 1, 1, ""
        yield (left + 4, middle + 4, right - 6, middle + 34), second, 18, 0, 1, ""


def script(target):
    return "on mouseUp\n  visual effect dissolve\n  go to next card\nend mouseUp" if target == "+1" else go(target)


def stack(sample):
    pictures, numbers, cards = [bitmap(5001, plate())], {}, []
    for index, item in enumerate(sample["pages"]):
        image, box = item["art"](), (0, 0, W, H)
        if item["title"]:
            # The rest of a titled page is the background's.
            box = ImageOps.invert(image.convert("L")).getbbox()
        key = (image.tobytes(), box)
        if key not in numbers:
            numbers[key] = 5002 + len(numbers)
            pictures.append(bitmap(numbers[key], image, box))
        parts, texts = [], []
        for entry in fields(item):
            made, words = field(len(parts) + 1, *entry)
            parts.append(made)
            texts.append(words)
        for name, place, target, look in item["buttons"]:
            parts.append(
                part(
                    len(parts) + 1,
                    place,
                    name,
                    script(target),
                    style=3 if look else 0,
                    font=NEW_YORK,
                    size=17,
                    face=1,
                    align=1,
                    shows_name=bool(look),
                )
            )
        cards.append(card(4001 + index, numbers[key], 3002 if item["title"] else 3001, parts, texts, item["name"]))
    backgrounds = [background(3001, 3002, 3002, 0, [], "Picture"), background(3002, 3001, 3001, 5001, [], "Page")]
    return assemble(sample["name"], backgrounds, cards, pictures)


if __name__ == "__main__":
    for sample in (BLOCK_BY_BLOCK, LOW_TIDE, WINTER_SKY):
        target = Path(sys.argv[1]) / f"{sample['file']}.stack"
        target.write_bytes(stack(sample))
        print(target, target.stat().st_size)
