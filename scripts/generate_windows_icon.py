"""Generate windows/runner/resources/app_icon.ico from assets/brand/a_launcher.png.

Reuses the pure-stdlib PNG helpers in generate_icons.py, so no Pillow is needed.
Run from the repository root:  python3 scripts/generate_windows_icon.py
"""
import struct
import zlib
from pathlib import Path

from generate_icons import premultiplied_resize, read_png

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets/brand/a_launcher.png"
TARGET = ROOT / "windows/runner/resources/app_icon.ico"
SIZES = [16, 24, 32, 48, 64, 128, 256]


def png_bytes(size, pixels):
    raw = bytearray()
    stride = size * 4
    for y in range(size):
        raw.append(0)
        raw += pixels[y * stride:(y + 1) * stride]
    def chunk(kind, payload):
        return struct.pack(">I", len(payload)) + kind + payload + struct.pack(">I", zlib.crc32(kind + payload) & 0xFFFFFFFF)
    header = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")


def main():
    width, height, pixels = read_png(SOURCE)
    images = []
    for size in SIZES:
        small = premultiplied_resize(width, height, pixels, (0, 0, width - 1, height - 1), size, size, 0, True)
        images.append((size, png_bytes(size, small)))
    out = bytearray(struct.pack("<HHH", 0, 1, len(images)))
    offset = 6 + 16 * len(images)
    for size, data in images:
        dim = 0 if size >= 256 else size
        out += struct.pack("<BBBBHHII", dim, dim, 0, 0, 1, 32, len(data), offset)
        offset += len(data)
    for _, data in images:
        out += data
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    TARGET.write_bytes(out)
    asset = ROOT / "assets/brand/a_icon.ico"
    asset.parent.mkdir(parents=True, exist_ok=True)
    asset.write_bytes(out)
    print("wrote %s and %s (%d bytes, %d sizes)" % (TARGET, asset, len(out), len(images)))


if __name__ == "__main__":
    main()
