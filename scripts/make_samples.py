#!/usr/bin/env python3
"""Draws simple stand-in fish photos for the Test Tank debug screen.

They aren't realistic, they're just enough to exercise masking, keypoints,
fitting, and coloring in the simulator. Swap in real photos named
sample_<anything>.jpg or .png in PolyCatch/SampleFish whenever you like.
"""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "PolyCatch", "SampleFish")
W, H = 1200, 800

SPECIES = {
    # profile(t) -> (top, bottom) in fork lengths, colors, fins
    "bass": dict(depth=(0.175, 0.15), back=(70, 95, 45), side=(120, 140, 70), belly=(225, 220, 190),
                 stripe=(40, 50, 30), dorsal=[(0.33, 0.72, 0.08)], tail=0.13, hand=True, angle=-0.05),
    "pike": dict(depth=(0.085, 0.08), back=(55, 75, 45), side=(100, 125, 70), belly=(230, 228, 205),
                 spots=(225, 220, 170), dorsal=[(0.73, 0.87, 0.07)], tail=0.10, hand=False, angle=0.04),
    "walleye": dict(depth=(0.12, 0.095), back=(120, 105, 55), side=(185, 160, 80), belly=(235, 230, 210),
                    stripe=(90, 75, 40), dorsal=[(0.3, 0.5, 0.08), (0.55, 0.72, 0.07)], tail=0.11, hand=True, angle=0.08),
    "trout": dict(depth=(0.135, 0.115), back=(80, 100, 85), side=(175, 180, 170), belly=(240, 238, 230),
                  band=(205, 110, 120), dorsal=[(0.4, 0.55, 0.08)], tail=0.11, hand=False, angle=-0.1),
}


def body_half(t, top, bottom):
    if t <= 0 or t > 0.94:
        return 0, 0
    s = math.sin(math.pi * min(t / 0.94, 1) * 0.92 + 0.06) ** 0.75
    taper = 1 - 0.55 * max(0, (t - 0.6) / 0.34) ** 1.3
    return top * s * taper, bottom * s * taper


def board():
    img = Image.new("RGB", (W, H), (150, 108, 70))
    d = ImageDraw.Draw(img)
    rnd = random.Random(3)
    for y in range(0, H, 6):
        shade = rnd.randint(-8, 8)
        d.line([(0, y), (W, y + rnd.randint(-3, 3))], fill=(150 + shade, 108 + shade, 70 + shade), width=6)
    return img.filter(ImageFilter.GaussianBlur(1.2))


def draw_fish(name, spec):
    img = board()
    d = ImageDraw.Draw(img)
    L = 860
    ang = spec["angle"]
    nose = (W / 2 - math.cos(ang) * L * 0.52, H / 2 - math.sin(ang) * L * 0.52)
    ax = (math.cos(ang), math.sin(ang))
    up = (math.sin(ang), -math.cos(ang))

    def P(t, h):
        return (nose[0] + ax[0] * t * L + up[0] * h * L, nose[1] + ax[1] * t * L + up[1] * h * L)

    top, bottom = spec["depth"]
    ts = [i / 80 * 0.94 for i in range(81)]
    upper = [P(t, body_half(t, top, bottom)[0]) for t in ts]
    lower = [P(t, -body_half(t, top, bottom)[1]) for t in ts]

    # Fins first so the body overlaps their bases.
    fin = tuple(int(c * 0.8) for c in spec["back"])
    for (a, b, h) in spec["dorsal"]:
        pts = [P(a, body_half(a, top, bottom)[0] - 0.01), P(a + 0.03, body_half(a, top, bottom)[0] + h),
               P(b, body_half(b, top, bottom)[0] + h * 0.5), P(b, body_half(b, top, bottom)[0] - 0.01)]
        d.polygon(pts, fill=fin)
    a, b = 0.66, 0.8
    d.polygon([P(a, -body_half(a, top, bottom)[1] + 0.01), P(a + 0.04, -body_half(a, top, bottom)[1] - 0.06),
               P(b, -body_half(b, top, bottom)[1] - 0.03), P(b, -body_half(b, top, bottom)[1] + 0.01)], fill=fin)
    lobe = spec["tail"]
    pt, pb = body_half(0.93, top, bottom)
    d.polygon([P(0.9, pt * 0.9), P(1.06, lobe), P(1.0, 0), P(1.06, -lobe), P(0.9, -pb * 0.9)], fill=fin)

    # Body with a back to belly gradient.
    d.polygon(upper + lower[::-1], fill=spec["side"])
    for i in range(len(ts) - 1):
        t0, t1 = ts[i], ts[i + 1]
        h0, h1 = body_half(t0, top, bottom)[0], body_half(t1, top, bottom)[0]
        d.polygon([P(t0, h0), P(t1, h1), P(t1, h1 * 0.45), P(t0, h0 * 0.45)], fill=spec["back"])
        b0, b1 = body_half(t0, top, bottom)[1], body_half(t1, top, bottom)[1]
        d.polygon([P(t0, -b0), P(t1, -b1), P(t1, -b1 * 0.35), P(t0, -b0 * 0.35)], fill=spec["belly"])
    if "stripe" in spec:
        for i in range(6, len(ts) - 6, 2):
            t0, t1 = ts[i], ts[i + 2]
            d.polygon([P(t0, 0.02), P(t1, 0.02), P(t1, -0.005), P(t0, -0.005)], fill=spec["stripe"])
    if "band" in spec:
        for i in range(4, len(ts) - 4):
            t0, t1 = ts[i], ts[i + 1]
            d.polygon([P(t0, 0.015), P(t1, 0.015), P(t1, -0.02), P(t0, -0.02)], fill=spec["band"])
    if "spots" in spec:
        rnd = random.Random(7)
        for _ in range(60):
            t = rnd.uniform(0.15, 0.85)
            h = rnd.uniform(-0.3, 0.7) * body_half(t, top, bottom)[0]
            x, y = P(t, h)
            d.ellipse([x - 7, y - 4, x + 7, y + 4], fill=spec["spots"])
    ex, ey = P(0.075, 0.25 * top)
    d.ellipse([ex - 13, ey - 13, ex + 13, ey + 13], fill=(240, 200, 60))
    d.ellipse([ex - 7, ey - 7, ex + 7, ey + 7], fill=(15, 15, 15))

    if spec["hand"]:
        skin = (222, 168, 140)
        cx, cy = P(0.3, -body_half(0.3, top, bottom)[1] * 0.5)
        d.ellipse([cx - 80, cy - 40, cx + 80, cy + 130], fill=skin)
        for k in range(4):
            fx = cx - 70 + k * 42
            d.rounded_rectangle([fx, cy - 90, fx + 34, cy + 20], radius=16, fill=skin)
        d.rounded_rectangle([cx + 60, cy - 10, cx + 150, cy + 30], radius=18, fill=skin)

    img = img.filter(ImageFilter.GaussianBlur(0.8))
    img.save(os.path.join(OUT, f"sample_{name}.jpg"), quality=88)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, spec in SPECIES.items():
        draw_fish(name, spec)
    print("wrote", sorted(os.listdir(OUT)))
