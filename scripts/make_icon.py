#!/usr/bin/env python3
"""Draws the Poly Catch app icon: a chubby low poly fish with big shiny eyes.

The same shape lives in PolyCatch/UI/Mascot.swift, so the icon and the in-app
mascot match. Run from the repo root: python3 scripts/make_icon.py
"""
import math
import random
from PIL import Image, ImageDraw, ImageFilter

S = 1024
SS = 3  # supersample
W = S * SS

# Shared mascot geometry, unit box, fish facing left.
CENTER = (0.50, 0.53)
BODY = [(0.15, 0.53), (0.20, 0.38), (0.33, 0.27), (0.50, 0.24), (0.65, 0.29), (0.75, 0.40),
        (0.77, 0.53), (0.75, 0.66), (0.65, 0.76), (0.50, 0.81), (0.33, 0.78), (0.20, 0.68)]
TAIL = [[(0.73, 0.53), (0.91, 0.33), (0.86, 0.53)], [(0.73, 0.53), (0.86, 0.53), (0.91, 0.73)]]
FIN = [(0.40, 0.27), (0.50, 0.11), (0.60, 0.26)]
SIDE_FIN = [(0.46, 0.62), (0.58, 0.60), (0.53, 0.72)]
EYE = (0.32, 0.46, 0.095)
PUPIL = (0.305, 0.47, 0.058)
SHINE = (0.283, 0.438, 0.022)
SHINE2 = (0.33, 0.495, 0.010)
BLUSH = (0.37, 0.62, 0.055, 0.032)

TOP = [(255, 170, 80), (255, 150, 60), (255, 186, 102), (250, 140, 56), (255, 160, 72), (255, 196, 120)]
BOTTOM = [(255, 214, 160), (255, 200, 140), (255, 225, 178), (252, 206, 150), (255, 218, 168), (250, 196, 136)]


def P(p):
    return (p[0] * W, p[1] * W)


def background(draw):
    top, bottom = (120, 214, 226), (64, 132, 196)
    for y in range(W):
        t = y / W
        c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        draw.line([(0, y), (W, y)], fill=c)
    # Soft low poly facets.
    rnd = random.Random(7)
    cell = W // 8
    for r in range(9):
        for c in range(9):
            x, y = c * cell - (r % 2) * cell // 2, r * cell
            tri = [(x, y), (x + cell, y), (x + cell // 2, y + cell)]
            a = rnd.randint(0, 22)
            draw.polygon(tri, fill=(255, 255, 255, a))


def main():
    base = Image.new("RGB", (W, W))
    background(ImageDraw.Draw(base, "RGBA"))
    img = base.convert("RGBA")
    bg = ImageDraw.Draw(img, "RGBA")

    # Bubbles
    for (x, y, r) in [(0.82, 0.18, 0.035), (0.88, 0.10, 0.022), (0.77, 0.08, 0.015)]:
        bg.ellipse([(x - r) * W, (y - r) * W, (x + r) * W, (y + r) * W], outline=(255, 255, 255, 170), width=int(0.008 * W))

    # Soft shadow under the fish
    shadow = Image.new("RGBA", (W, W))
    sd = ImageDraw.Draw(shadow, "RGBA")
    sd.ellipse([0.26 * W, 0.84 * W, 0.78 * W, 0.92 * W], fill=(20, 60, 110, 55))
    shadow = shadow.filter(ImageFilter.GaussianBlur(W * 0.02))
    img.alpha_composite(shadow)

    d = ImageDraw.Draw(img, "RGBA")
    d.polygon([P(p) for p in FIN], fill=(242, 120, 48))
    for i, tri in enumerate(TAIL):
        d.polygon([P(p) for p in tri], fill=[(246, 128, 52), (255, 168, 76)][i])

    n = len(BODY)
    for i in range(n):
        a, b = BODY[i], BODY[(i + 1) % n]
        below = (a[1] + b[1]) / 2 > CENTER[1] + 0.02
        palette = BOTTOM if below else TOP
        d.polygon([P(CENTER), P(a), P(b)], fill=palette[i % len(palette)])
    d.polygon([P(p) for p in SIDE_FIN], fill=(250, 150, 66))

    bx, by, brx, bry = BLUSH
    blush = Image.new("RGBA", (W, W))
    bd = ImageDraw.Draw(blush, "RGBA")
    bd.ellipse([(bx - brx) * W, (by - bry) * W, (bx + brx) * W, (by + bry) * W], fill=(255, 110, 130, 150))
    blush = blush.filter(ImageFilter.GaussianBlur(W * 0.006))
    img.alpha_composite(blush)

    d = ImageDraw.Draw(img, "RGBA")
    for (x, y, r), color in [(EYE, (255, 255, 252)), (PUPIL, (24, 26, 36)), (SHINE, (255, 255, 255)), (SHINE2, (255, 255, 255))]:
        d.ellipse([(x - r) * W, (y - r) * W, (x + r) * W, (y + r) * W], fill=color)

    # Little smile
    d.arc([0.17 * W, 0.55 * W, 0.24 * W, 0.61 * W], start=20, end=160, fill=(120, 50, 30), width=int(0.008 * W))

    out = img.resize((S, S), Image.LANCZOS).convert("RGB")
    out.save("PolyCatch/Assets.xcassets/AppIcon.appiconset/icon.png")


if __name__ == "__main__":
    main()
