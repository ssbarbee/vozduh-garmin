#!/usr/bin/env python3
"""Draw the app icon: three wind lines in mint and two particles in level colors on a dark disc.

Python standard library only (zlib, struct). Writes the launcher icon the app ships and the
500x500 sRGB icon the Connect IQ Store asks for:

    python3 -I scripts/make-icon.py

Shapes are in unit coordinates (0..1, y down) and anti-aliased by distance to their edges, so
every size comes from the same drawing.
"""

import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTPUTS = [
    (os.path.join(ROOT, "pulse-eco", "resources", "drawables", "launcher_icon.png"), 70),
    (os.path.join(ROOT, "store", "icon-500.png"), 500),
]

DISC = (0x14, 0x14, 0x14)
MINT = (0x00, 0xFF, 0xAA)  # level "Good" and the app's color (BRAND_COLOR)
YELLOW = (0xFF, 0xFF, 0x55)  # level "Moderate"
ORANGE = (0xFF, 0xAA, 0x00)  # level "Bad"

STROKE = 0.035  # half the line width


def arc(cx, cy, r, start, end, steps=32):
    """Points along a circle from angle start to end (degrees, y down: 90 is straight down)."""
    return [
        (
            cx + r * math.cos(math.radians(start + (end - start) * i / steps)),
            cy + r * math.sin(math.radians(start + (end - start) * i / steps)),
        )
        for i in range(steps + 1)
    ]


# Top line curls up and back over itself, the middle one runs straight, the bottom one curls down.
LINES = [
    [(0.20, 0.38)] + arc(0.60, 0.29, 0.09, 90, -150),
    [(0.14, 0.52), (0.78, 0.52)],
    [(0.24, 0.66)] + arc(0.56, 0.75, 0.09, -90, 150),
]
DOTS = [((0.82, 0.40), 0.036, YELLOW), ((0.80, 0.64), 0.030, ORANGE)]


def segment_distance(px, py, a, b):
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    length = dx * dx + dy * dy
    t = 0.0 if length == 0 else max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / length))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def coverage(distance_outside, pixel):
    """How much of a pixel a shape covers, from the signed distance to its edge (in units)."""
    return max(0.0, min(1.0, 0.5 - distance_outside / pixel))


def render(size):
    pixel = 1.0 / size
    rows = []
    for j in range(size):
        y = (j + 0.5) * pixel
        row = bytearray()
        for i in range(size):
            x = (i + 0.5) * pixel
            r = g = b = a = 0.0
            layers = [(coverage(math.hypot(x - 0.5, y - 0.5) - 0.48, pixel), DISC)]
            for line in LINES:
                d = min(segment_distance(x, y, line[k], line[k + 1]) for k in range(len(line) - 1))
                layers.append((coverage(d - STROKE, pixel), MINT))
            for (cx, cy), radius, color in DOTS:
                layers.append((coverage(math.hypot(x - cx, y - cy) - radius, pixel), color))
            for alpha, color in layers:  # "over" compositing, premultiplied
                if alpha <= 0:
                    continue
                r = color[0] / 255 * alpha + r * (1 - alpha)
                g = color[1] / 255 * alpha + g * (1 - alpha)
                b = color[2] / 255 * alpha + b * (1 - alpha)
                a = alpha + a * (1 - alpha)
            if a > 0:
                r, g, b = r / a, g / a, b / a
            row += bytes(round(v * 255) for v in (r, g, b, a))
        rows.append(bytes(row))
    return rows


def png(rows, size):
    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    raw = b"".join(b"\x00" + row for row in rows)
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
        + chunk(b"sRGB", b"\x00")
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )


def main():
    for path, size in OUTPUTS:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(png(render(size), size))
        print(f"{os.path.relpath(path, ROOT)}: {size}x{size}")


if __name__ == "__main__":
    main()
