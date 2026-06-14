#!/usr/bin/env python3
"""Generate the tiny white UI texture set for Quiz Online (tinted at runtime via
GUI node color). Pure stdlib PNG writer + 4x supersampled anti-aliasing.

Run:  python assets/gen_assets.py
Outputs RGBA PNGs into the same folder.
"""
import struct, zlib, math, os

OUT = os.path.dirname(os.path.abspath(__file__))


def write_png(path, w, h, pixels):
    """pixels: list of (r,g,b,a) ints 0..255, length w*h, row-major top->bottom."""
    raw = bytearray()
    for y in range(h):
        raw.append(0)  # filter type 0
        for x in range(w):
            r, g, b, a = pixels[y * w + x]
            raw += bytes((r, g, b, a))

    def chunk(typ, data):
        c = struct.pack(">I", len(data)) + typ + data
        return c + struct.pack(">I", zlib.crc32(typ + data) & 0xFFFFFFFF)

    sig = b"\x89PNG\r\n\x1a\n"
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)  # 8-bit RGBA
    idat = zlib.compress(bytes(raw), 9)
    with open(path, "wb") as f:
        f.write(sig + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b""))
    print("wrote", os.path.relpath(path, OUT), f"({w}x{h})")


SS = 4  # supersampling factor


def render(w, h, fn):
    """fn(x,y)->alpha 0..1 sampled at SS subpixels; color is white."""
    out = []
    for y in range(h):
        for x in range(w):
            acc = 0.0
            for sy in range(SS):
                for sx in range(SS):
                    px = x + (sx + 0.5) / SS
                    py = y + (sy + 0.5) / SS
                    acc += fn(px, py)
            a = acc / (SS * SS)
            ai = max(0, min(255, int(round(a * 255))))
            out.append((255, 255, 255, ai))
    return out


def rounded_rect(w, h, r):
    def fn(x, y):
        # signed distance to a rounded rectangle, AA over ~1px
        cx = min(max(x, r), w - r)
        cy = min(max(y, r), h - r)
        dx = x - cx
        dy = y - cy
        d = math.hypot(dx, dy)
        # inside straight region -> d small; corner -> distance to corner center
        return max(0.0, min(1.0, (r - d) + 0.5))
    return render(w, h, fn)


def circle(w, h, rad):
    cx, cy = w / 2.0, h / 2.0
    def fn(x, y):
        d = math.hypot(x - cx, y - cy)
        return max(0.0, min(1.0, (rad - d) + 0.5))
    return render(w, h, fn)


def ring(w, h, rad, thick):
    cx, cy = w / 2.0, h / 2.0
    inner = rad - thick
    def fn(x, y):
        d = math.hypot(x - cx, y - cy)
        outer_a = max(0.0, min(1.0, (rad - d) + 0.5))
        inner_a = max(0.0, min(1.0, (d - inner) + 0.5))
        return min(outer_a, inner_a)
    return render(w, h, fn)


def glow(w, h):
    cx, cy = w / 2.0, h / 2.0
    rad = w / 2.0
    def fn(x, y):
        d = math.hypot(x - cx, y - cy) / rad
        a = max(0.0, 1.0 - d)
        return a * a  # soft falloff
    return render(w, h, fn)


def solid(w, h):
    return [(255, 255, 255, 255) for _ in range(w * h)]


if __name__ == "__main__":
    write_png(os.path.join(OUT, "pixel.png"), 8, 8, solid(8, 8))
    write_png(os.path.join(OUT, "card.png"), 64, 64, rounded_rect(64, 64, 28))
    write_png(os.path.join(OUT, "circle.png"), 64, 64, circle(64, 64, 31))
    write_png(os.path.join(OUT, "ring.png"), 64, 64, ring(64, 64, 31, 6))
    write_png(os.path.join(OUT, "glow.png"), 128, 128, glow(128, 128))
    print("done.")
