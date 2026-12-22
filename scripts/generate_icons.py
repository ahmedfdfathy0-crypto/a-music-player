"""Generate Android launcher icons from assets/brand/a_icon_source.png.

Pure Python (only stdlib): decodes the RGBA PNG, crops to the logo,
re-centers it on a square canvas and writes every mipmap density.
Run from the repository root:  python3 scripts/generate_icons.py
"""
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets/brand/a_icon_source.png"
RES = ROOT / "android/app/src/main/res"

LEGACY = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
FOREGROUND = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}


def read_png(path):
    data = path.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n", "not a PNG"
    pos, width, height, color_type, bit_depth = 8, 0, 0, 0, 0
    idat = []
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        kind = data[pos + 4:pos + 8]
        chunk = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if kind == b"IHDR":
            width, height, bit_depth, color_type = struct.unpack(">IIBB", chunk[:10])
        elif kind == b"IDAT":
            idat.append(chunk)
        elif kind == b"IEND":
            break
    if bit_depth != 8 or color_type != 6:
        raise SystemExit("expected 8-bit RGBA PNG, got depth %d type %d" % (bit_depth, color_type))
    raw = zlib.decompress(b"".join(idat))
    stride = width * 4
    pixels = bytearray(width * height * 4)
    prev = bytearray(stride)
    offset = 0
    for y in range(height):
        filt = raw[offset]
        offset += 1
        line = bytearray(raw[offset:offset + stride])
        offset += stride
        if filt == 1:
            for i in range(4, stride):
                line[i] = (line[i] + line[i - 4]) & 0xFF
        elif filt == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 0xFF
        elif filt == 3:
            for i in range(stride):
                left = line[i - 4] if i >= 4 else 0
                line[i] = (line[i] + ((left + prev[i]) >> 1)) & 0xFF
        elif filt == 4:
            for i in range(stride):
                a = line[i - 4] if i >= 4 else 0
                b = prev[i]
                c = prev[i - 4] if i >= 4 else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pred = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
                line[i] = (line[i] + pred) & 0xFF
        pixels[y * stride:(y + 1) * stride] = line
        prev = line
    return width, height, pixels


def write_png(path, width, height, pixels):
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)
        raw += pixels[y * stride:(y + 1) * stride]
    def chunk(kind, payload):
        return struct.pack(">I", len(payload)) + kind + payload + struct.pack(">I", zlib.crc32(kind + payload) & 0xFFFFFFFF)
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))


def logo_mask(width, height, pixels):
    """Bounding box of the red logo and a red-only (transparent) copy."""
    minx, miny, maxx, maxy = width, height, -1, -1
    for y in range(height):
        row = y * width * 4
        for x in range(width):
            r, g, b, a = pixels[row + x * 4:row + x * 4 + 4]
            if a > 8 and max(r, g, b) > 30:
                if x < minx: minx = x
                if x > maxx: maxx = x
                if y < miny: miny = y
                if y > maxy: maxy = y
    return minx, miny, maxx, maxy


def premultiplied_resize(width, height, pixels, box, target, canvas, margin, opaque_bg, key_black=False):
    """Crop `box`, fit inside `canvas` with `margin`, area-average to target."""
    x0, y0, x1, y1 = box
    cw, ch = x1 - x0 + 1, y1 - y0 + 1
    side = min(canvas - 2 * margin, canvas - 2 * margin)
    scale = min(side / cw, side / ch)
    draw_w, draw_h = max(1, int(round(cw * scale))), max(1, int(round(ch * scale)))
    off_x = (canvas - draw_w) // 2
    off_y = (canvas - draw_h) // 2
    # Build the canvas at source resolution of the target grid directly:
    # sample each target pixel from the corresponding source region (area average).
    out = bytearray(target * target * 4)
    for ty in range(target):
        for tx in range(target):
            # target pixel -> canvas coords (canvas scaled to target)
            cx0 = tx * canvas / target
            cx1 = (tx + 1) * canvas / target
            cy0 = ty * canvas / target
            cy1 = (ty + 1) * canvas / target
            sx0 = (cx0 - off_x) / scale + x0
            sx1 = (cx1 - off_x) / scale + x0
            sy0 = (cy0 - off_y) / scale + y0
            sy1 = (cy1 - off_y) / scale + y0
            r = g = b = a = 0.0
            area = 0.0
            for sy in range(max(y0, int(sy0)), min(y1 + 1, int(sy1) + 1)):
                wsy = min(sy + 1, sy1) - max(sy, sy0)
                if wsy <= 0: continue
                for sx in range(max(x0, int(sx0)), min(x1 + 1, int(sx1) + 1)):
                    wsx = min(sx + 1, sx1) - max(sx, sx0)
                    if wsx <= 0: continue
                    w = wsy * wsx
                    i = (sy * width + sx) * 4
                    pr, pg, pb, pa = pixels[i], pixels[i + 1], pixels[i + 2], pixels[i + 3]
                    if key_black:
                        # Red mark on black: treat brightness as coverage so the
                        # adaptive foreground has a transparent background.
                        alpha = max(pr, pg, pb) / 255.0
                    else:
                        alpha = pa / 255.0
                        pr, pg, pb = pr * alpha, pg * alpha, pb * alpha
                    r += pr * w
                    g += pg * w
                    b += pb * w
                    a += alpha * w
                    area += w
            if area > 0:
                r, g, b, a = r / area, g / area, b / area, a / area
            else:
                a = 0.0
            if opaque_bg:
                a = 1.0
            o = (ty * target + tx) * 4
            if a > 0:
                out[o] = min(255, int(r / a))
                out[o + 1] = min(255, int(g / a))
                out[o + 2] = min(255, int(b / a))
            out[o + 3] = min(255, int(a * 255))
    return out


def add_glow(pixels, size, color=(225, 6, 0), strength=0.20, radius=0.62):
    """Soft crimson halo behind the mark: premium depth on black."""
    cx = cy = (size - 1) / 2.0
    maxd = size * radius
    for y in range(size):
        for x in range(size):
            dx, dy = x - cx, y - cy
            d = (dx * dx + dy * dy) ** 0.5 / maxd
            if d >= 1.0:
                continue
            g = (1.0 - d) ** 2.4 * strength
            i = (y * size + x) * 4
            pixels[i] = min(255, int(pixels[i] + color[0] * g))
            pixels[i + 1] = min(255, int(pixels[i + 1] + color[1] * g))
            pixels[i + 2] = min(255, int(pixels[i + 2] + color[2] * g))


def main():
    width, height, pixels = read_png(SOURCE)
    box = logo_mask(width, height, pixels)
    print("source %dx%d, logo bbox %s" % (width, height, (box,)))
    for density, size in LEGACY.items():
        px = premultiplied_resize(width, height, pixels, box, size, size, max(2, size // 12), True)
        add_glow(px, size)
        write_png(RES / ("mipmap-" + density) / "ic_launcher.png", size, size, px)
    for density, size in FOREGROUND.items():
        # Adaptive foreground: the logo sits inside the 66% safe zone.
        px = premultiplied_resize(width, height, pixels, box, size, size, size // 5, False, key_black=True)
        write_png(RES / ("drawable-" + density) / "ic_launcher_foreground.png", size, size, px)
    big = premultiplied_resize(width, height, pixels, box, 1024, 1024, 112, True)
    add_glow(big, 1024, strength=0.24)
    write_png(ROOT / "assets/brand/a_launcher.png", 1024, 1024, big)
    fg = premultiplied_resize(width, height, pixels, box, 1024, 1024, 210, False, key_black=True)
    write_png(ROOT / "assets/brand/a_launcher_foreground.png", 1024, 1024, fg)
    splash = premultiplied_resize(width, height, pixels, box, 512, 512, 34, False, key_black=True)
    add_glow(splash, 512, strength=0.26)
    write_png(RES / "drawable-nodpi" / "splash_a.png", 512, 512, splash)
    print("icons written")


if __name__ == "__main__":
    sys.exit(main())
