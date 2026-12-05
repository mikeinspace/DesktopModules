from pathlib import Path
import struct
import sys

sizes = {
    b"icp4": "16x16",
    b"icp5": "32x32",
    b"ic07": "128x128",
    b"ic08": "256x256",
    b"ic09": "512x512",
    b"ic11": "16x16@2x",
    b"ic12": "32x32@2x",
    b"ic13": "128x128@2x",
    b"ic14": "256x256@2x",
    b"ic10": "512x512@2x",
}
iconset, destination = map(Path, sys.argv[1:])
parts = []
for entry, size in sizes.items():
    png = (iconset / f"icon_{size}.png").read_bytes()
    parts.append(struct.pack(">4sI", entry, 8 + len(png)) + png)
body = b"".join(parts)
destination.write_bytes(struct.pack(">4sI", b"icns", 8 + len(body)) + body)
