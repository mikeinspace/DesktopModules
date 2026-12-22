"""Build the Desktop Pixel fonts used by the Classic, Workbench and Pocket themes.

The letters below are original drawings. Each row is one pixel tall: seven rows
sit on the baseline and any further rows descend below it. One pixel is a tenth
of the font size, so sizes 10, 15, 20, 30 and 40 land on whole display pixels.

    python3 PixelFont.py Resources
"""
import struct
import sys
from pathlib import Path

PIXEL = 100
ART = """
A .##.|#..#|#..#|####|#..#|#..#|#..#
B ###.|#..#|#..#|###.|#..#|#..#|###.
C .##.|#..#|#...|#...|#...|#..#|.##.
D ###.|#..#|#..#|#..#|#..#|#..#|###.
E ####|#...|#...|###.|#...|#...|####
F ####|#...|#...|###.|#...|#...|#...
G .##.|#..#|#...|#.##|#..#|#..#|.###
H #..#|#..#|#..#|####|#..#|#..#|#..#
I ###|.#.|.#.|.#.|.#.|.#.|###
J ..##|...#|...#|...#|...#|#..#|.##.
K #..#|#..#|#.#.|##..|#.#.|#..#|#..#
L #...|#...|#...|#...|#...|#...|####
M #...#|##.##|#.#.#|#.#.#|#...#|#...#|#...#
N #...#|##..#|##..#|#.#.#|#..##|#..##|#...#
O .###.|#...#|#...#|#...#|#...#|#...#|.###.
P ###.|#..#|#..#|###.|#...|#...|#...
Q .###.|#...#|#...#|#...#|#...#|#..#.|.##.#
R ###.|#..#|#..#|###.|#.#.|#..#|#..#
S .###|#...|#...|.##.|...#|...#|###.
T #####|..#..|..#..|..#..|..#..|..#..|..#..
U #..#|#..#|#..#|#..#|#..#|#..#|.##.
V #...#|#...#|#...#|.#.#.|.#.#.|..#..|..#..
W #...#|#...#|#...#|#.#.#|#.#.#|##.##|#...#
X #...#|#...#|.#.#.|..#..|.#.#.|#...#|#...#
Y #...#|#...#|.#.#.|..#..|..#..|..#..|..#..
Z ####|...#|..#.|..#.|.#..|#...|####
0 .##.|#..#|#..#|#..#|#..#|#..#|.##.
1 ..#.|.##.|..#.|..#.|..#.|..#.|.###
2 .##.|#..#|...#|..#.|.#..|#...|####
3 .##.|#..#|...#|.##.|...#|#..#|.##.
4 ..#.|.##.|#.#.|#.#.|####|..#.|..#.
5 ####|#...|###.|...#|...#|#..#|.##.
6 .##.|#...|#...|###.|#..#|#..#|.##.
7 ####|...#|...#|..#.|..#.|.#..|.#..
8 .##.|#..#|#..#|.##.|#..#|#..#|.##.
9 .##.|#..#|#..#|.###|...#|...#|.##.
a ....|....|.##.|...#|.###|#..#|.###
b #...|#...|###.|#..#|#..#|#..#|###.
c ...|...|.##|#..|#..|#..|.##
d ...#|...#|.###|#..#|#..#|#..#|.###
e ....|....|.##.|#..#|####|#...|.###
f .##|.#.|###|.#.|.#.|.#.|.#.
g ....|....|.###|#..#|#..#|#..#|.###|...#|.##.
h #...|#...|###.|#..#|#..#|#..#|#..#
i #|.|#|#|#|#|#
j .#|..|.#|.#|.#|.#|.#|.#|#.
k #...|#...|#..#|#.#.|##..|#.#.|#..#
l #|#|#|#|#|#|#
m .....|.....|####.|#.#.#|#.#.#|#.#.#|#.#.#
n ....|....|###.|#..#|#..#|#..#|#..#
o ....|....|.##.|#..#|#..#|#..#|.##.
p ....|....|###.|#..#|#..#|#..#|###.|#...|#...
q ....|....|.###|#..#|#..#|#..#|.###|...#|...#
r ...|...|#.#|##.|#..|#..|#..
s ....|....|.###|#...|.##.|...#|###.
t .#.|.#.|###|.#.|.#.|.#.|..#
u ....|....|#..#|#..#|#..#|#..#|.###
v .....|.....|#...#|#...#|.#.#.|.#.#.|..#..
w .....|.....|#...#|#.#.#|#.#.#|#.#.#|.#.#.
x ....|....|#..#|#..#|.##.|#..#|#..#
y ....|....|#..#|#..#|#..#|#..#|.###|...#|.##.
z ....|....|####|..#.|.#..|#...|####
. .|.|.|.|.|.|#
, ..|..|..|..|..|..|.#|#.
: .|.|#|.|.|.|#
; ..|..|.#|..|..|..|.#|#.
! #|#|#|#|#|.|#
? .##.|#..#|...#|..#.|.#..|....|.#..
' #|#|.|.|.|.|.
\u2019 .#|#.|..|..|..|..|..
\u2018 #.|.#|..|..|..|..|..
" #.#|#.#|...|...|...|...|...
\u201c .#.#|#.#.|....|....|....|....|....
\u201d .#.#|#.#.|....|....|....|....|....
- ...|...|...|###|...|...|...
\u2013 ....|....|....|####|....|....|....
\u2014 ......|......|......|######|......|......|......
\u2212 ....|....|....|####|....|....|....
+ .....|..#..|..#..|#####|..#..|..#..|.....
= ....|....|####|....|####|....|....
/ ...#|...#|..#.|..#.|.#..|.#..|#...
\\ #...|#...|.#..|.#..|..#.|..#.|...#
( .#|#.|#.|#.|#.|#.|.#
) #.|.#|.#|.#|.#|.#|#.
[ ##|#.|#.|#.|#.|#.|##
] ##|.#|.#|.#|.#|.#|##
% ##..#|##..#|...#.|..#..|.#...|#..##|#..##
$ ..#..|.####|#.#..|.###.|..#.#|####.|..#..
& .##..|#..#.|#..#.|.##..|#..##|#..#.|.##.#
# .#.#.|.#.#.|#####|.#.#.|#####|.#.#.|.#.#.
* .....|#.#.#|.###.|#####|.###.|#.#.#|.....
@ .###.|#...#|#.###|#.#.#|#.###|#....|.####
_ ....|....|....|....|....|....|....|####
< ...|..#|.#.|#..|.#.|..#|...
> ...|#..|.#.|..#|.#.|#..|...
\u00b0 .#.|#.#|.#.|...|...|...|...
\u00b7 .|.|.|#|.|.|.
\u2022 ..|..|##|##|..|..|..
\u2026 .....|.....|.....|.....|.....|.....|#.#.#
\u00d7 .....|.....|#...#|.#.#.|..#..|.#.#.|#...#
\u00f7 .....|..#..|.....|#####|.....|..#..|.....
"""
# Smearing one pixel sideways would close these up, so bold has its own drawing.
BOLD = """
\u00b0 .##.|#..#|#..#|.##.|....|....|....
M ##...##|###.###|#######|##.#.##|##...##|##...##|##...##
N ##..##|###.##|###.##|######|##.###|##.###|##..##
W ##...##|##...##|##...##|##.#.##|#######|###.###|##...##
m ........|........|#######.|##.##.##|##.##.##|##.##.##|##.##.##
w .......|.......|##...##|##.#.##|##.#.##|#######|.##.##.
% ##...##|##..##.|...##..|..##...|.##....|##..##.|#...##.
\u2026 ........|........|........|........|........|........|##.##.##
"""


def parse(text):
    return {line.split(" ", 1)[0].encode().decode("unicode_escape") if line.startswith("\\u") else line[0]:
            line.split(" ", 1)[1].split("|") for line in text.strip().splitlines()}


def bolden(rows):
    return ["".join("#" if "#" in pair else "." for pair in zip(row + ".", "." + row)) for row in rows]


def outlines(rows):
    """Trace filled pixels clockwise into closed contours, merging straight runs."""
    on = {(x, 6 - y) for y, row in enumerate(rows) for x, cell in enumerate(row) if cell == "#"}
    edges = {}
    for x, y in on:
        for neighbor, start, end in (((x - 1, y), (x, y), (x, y + 1)), ((x, y + 1), (x, y + 1), (x + 1, y + 1)),
                                     ((x + 1, y), (x + 1, y + 1), (x + 1, y)), ((x, y - 1), (x + 1, y), (x, y))):
            if neighbor not in on:
                edges.setdefault(start, []).append(end)
    contours = []
    while edges:
        start = min(edges)
        loop, point, heading = [], start, None
        while True:
            choices = edges[point]
            # Pixels touching at a corner stay separate shapes: always turn right.
            def turn(end):
                step = (end[0] - point[0], end[1] - point[1])
                return 0 if heading is None else -(heading[1] * step[0] - heading[0] * step[1])
            end = min(choices, key=turn)
            choices.remove(end)
            if not choices:
                del edges[point]
            step = (end[0] - point[0], end[1] - point[1])
            if step != heading:
                loop.append(point)
            heading, point = step, end
            if point == start:
                break
        first = (loop[1][0] - loop[0][0], loop[1][1] - loop[0][1])
        if first[0] * heading[1] == first[1] * heading[0]:
            loop.pop(0)
        contours.append([(x * PIXEL, y * PIXEL) for x, y in loop])
    return contours


def glyph(rows):
    contours = outlines(rows)
    if not contours:
        return b"", (0, 0, 0, 0), 0, 0
    points = [point for contour in contours for point in contour]
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    box = (min(xs), min(ys), max(xs), max(ys))
    data = struct.pack(">hhhhh", len(contours), *box)
    last = -1
    for contour in contours:
        last += len(contour)
        data += struct.pack(">H", last)
    data += struct.pack(">H", 0) + b"\x01" * len(points)
    for axis in (0, 1):
        previous = 0
        for point in points:
            data += struct.pack(">h", point[axis] - previous)
            previous = point[axis]
    return data + b"\0" * (-len(data) % 4), box, len(points), len(contours)


def build(style, art):
    bold = style == "Bold"
    empty = ["....."] * 7
    glyphs = [(None, ["#####"] + ["#...#"] * 5 + ["#####"]), (" ", ["..."] * 7), ("\u00a0", ["..."] * 7), ("\u202f", ["..."] * 7)]
    glyphs += sorted(art.items())
    glyphs[1:] = sorted(glyphs[1:], key=lambda item: item[0])
    data, loca, hmtx, boxes, most = b"", [0], b"", [], [0, 0]
    advances = []
    for _, rows in glyphs:
        body, box, points, contours = glyph(rows or empty)
        data += body
        loca.append(len(data))
        advances.append((len(rows[0]) + 1) * PIXEL)
        hmtx += struct.pack(">Hh", advances[-1], box[0])
        boxes.append(box)
        most = [max(most[0], points), max(most[1], contours)]
    bounds = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    codes = [ord(character) for character, _ in glyphs[1:]]
    segments = codes + [0xFFFF]
    count = len(segments)
    power = 1
    while power * 2 <= count:
        power *= 2
    shift = power.bit_length() - 1
    deltas = [(index + 1 - code) & 0xFFFF for index, code in enumerate(codes)] + [1]
    table = struct.pack(">HHHH", count * 2, power * 2, shift, (count - power) * 2)
    table += b"".join(struct.pack(">H", c) for c in segments) + b"\0\0" + b"".join(struct.pack(">H", c) for c in segments)
    table += b"".join(struct.pack(">H", d) for d in deltas) + b"\0\0" * count
    cmap = struct.pack(">HHHHI", 0, 1, 3, 1, 12) + struct.pack(">HHH", 4, len(table) + 6, 0) + table
    names = {1: "Desktop Pixel", 2: style, 3: "Desktop Pixel " + style, 4: "Desktop Pixel " + style,
             5: "Version 1.0", 6: "DesktopPixel-" + style}
    strings, records = b"", b""
    for key, value in names.items():
        encoded = value.encode("utf-16-be")
        records += struct.pack(">HHHHHH", 3, 1, 0x409, key, len(encoded), len(strings))
        strings += encoded
    tables = {
        b"OS/2": struct.pack(">HhHHH10hh10sIIII4sHHHhhhHHIIhhHHH", 4, sum(advances) // len(advances), 700 if bold else 400, 5, 0,
                             650, 600, 0, 75, 650, 600, 0, 350, 50, 300, 0, b"\0" * 10, 1, 0, 0, 0, b"DMOD",
                             0x20 if bold else 0x40, min(codes), max(codes), 800, -200, 100, 900, 200, 1, 0, 500, 700, 0, 32, 1),
        b"cmap": cmap,
        b"glyf": data,
        b"head": struct.pack(">IIIIHHQQhhhhHHhhh", 0x10000, 0x10000, 0, 0x5F0F3CF5, 3, 1000, 3849984000, 3849984000,
                             *bounds, 1 if bold else 0, 10, 2, 1, 0),
        b"hhea": struct.pack(">IhhhHhhhhhhhhhhhH", 0x10000, 900, -200, 0, max(advances), 0, 0, bounds[2], 1, 0, 0,
                             0, 0, 0, 0, 0, len(glyphs)),
        b"hmtx": hmtx,
        b"loca": b"".join(struct.pack(">I", offset) for offset in loca),
        b"maxp": struct.pack(">I14H", 0x10000, len(glyphs), most[0], most[1], 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0),
        b"name": struct.pack(">HHH", 0, len(names), 6 + len(records)) + records + strings,
        b"post": struct.pack(">IIhhIIIII", 0x30000, 0, -100, 50, 0, 0, 0, 0, 0),
    }

    def checksum(block):
        block += b"\0" * (-len(block) % 4)
        return sum(struct.unpack(">%dI" % (len(block) // 4), block)) & 0xFFFFFFFF

    offset = 12 + 16 * len(tables)
    directory, body = b"", b""
    for tag, block in sorted(tables.items()):
        directory += tag + struct.pack(">III", checksum(block), offset + len(body), len(block))
        body += block + b"\0" * (-len(block) % 4)
    font = struct.pack(">IHHHH", 0x10000, len(tables), 128, 3, len(tables) * 16 - 128) + directory + body
    adjust = (0xB1B0AFBA - checksum(font)) & 0xFFFFFFFF
    head = font.index(struct.pack(">I", 0x5F0F3CF5)) - 4
    return font[:head] + struct.pack(">I", adjust) + font[head + 4:]


if __name__ == "__main__":
    regular = parse(ART)
    heavy = {character: bolden(rows) for character, rows in regular.items()} | parse(BOLD)
    folder = Path(sys.argv[1])
    for style, art in (("Regular", regular), ("Bold", heavy)):
        (folder / f"DesktopPixel-{style}.ttf").write_bytes(build(style, art))
