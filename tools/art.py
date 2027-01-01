"""Draws the addon's textures into SpicyNinjaAlerts/Media/Art (32-bit TGA, power-of-two sizes).

    python3 tools/art.py

Needs Pillow and numpy. Everything is drawn here from shapes and noise (no outside images), so the
art is ours to share under the addon's licence. The DENIED stamp's letters use Bebas Neue (OFL),
which ships with the addon.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "SpicyNinjaAlerts", "Media", "Art")
FONTS = os.path.join(ROOT, "SpicyNinjaAlerts", "Media", "Fonts")
random.seed(7)
np.random.seed(7)


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name + ".tga"), compression=None)
    print("wrote", name)


def supersample(size, draw_fn, factor=4):
    big = Image.new("RGBA", (size[0] * factor, size[1] * factor), (0, 0, 0, 0))
    draw_fn(big, factor)
    return big.resize(size, Image.LANCZOS)


# --- the icon: a chilli in a ninja mask -------------------------------------------------------
def icon():
    def draw(im, k):
        d = ImageDraw.Draw(im)
        s = 64 * k
        # chilli body: a curved pod, as a fat polygon along a bent spine
        pts_l, pts_r = [], []
        for i in range(41):
            t = i / 40
            x = s * (0.30 + 0.40 * t + 0.10 * math.sin(t * math.pi))
            y = s * (0.22 + 0.62 * t ** 1.15)
            w = s * 0.17 * (1 - t ** 1.6) + s * 0.012
            ang = math.atan2(s * 0.62, s * 0.40)
            nx, ny = math.cos(ang + math.pi / 2), math.sin(ang + math.pi / 2)
            pts_l.append((x - nx * w, y - ny * w))
            pts_r.append((x + nx * w, y + ny * w))
        body = pts_l + pts_r[::-1]
        d.polygon(body, fill=(196, 28, 20, 255))
        # a lighter ridge for shape
        ridge = [(p[0] * 0.55 + q[0] * 0.45, p[1] * 0.55 + q[1] * 0.45) for p, q in zip(pts_l[2:30], pts_r[2:30])]
        d.line(ridge, fill=(236, 84, 52, 255), width=int(2.2 * k))
        # stem
        d.line([(s * 0.36, s * 0.20), (s * 0.30, s * 0.10), (s * 0.40, s * 0.04)], fill=(46, 122, 38, 255), width=int(4 * k), joint="curve")
        d.ellipse([s * 0.24, s * 0.15, s * 0.46, s * 0.27], fill=(58, 140, 44, 255))
        # the mask: a black band across the pod's top, with two angry eye slits
        band = [(s * 0.14, s * 0.30), (s * 0.60, s * 0.25), (s * 0.66, s * 0.40), (s * 0.18, s * 0.46)]
        d.polygon(band, fill=(18, 16, 20, 255))
        d.polygon([(s * 0.24, s * 0.36), (s * 0.36, s * 0.34), (s * 0.35, s * 0.39), (s * 0.26, s * 0.40)], fill=(250, 246, 235, 255))
        d.polygon([(s * 0.42, s * 0.33), (s * 0.54, s * 0.31), (s * 0.53, s * 0.36), (s * 0.43, s * 0.37)], fill=(250, 246, 235, 255))
        d.ellipse([s * 0.29, s * 0.355, s * 0.33, s * 0.395], fill=(18, 16, 20, 255))
        d.ellipse([s * 0.47, s * 0.325, s * 0.51, s * 0.365], fill=(18, 16, 20, 255))
        # headband tails flying out the back
        d.polygon([(s * 0.62, s * 0.29), (s * 0.90, s * 0.18), (s * 0.84, s * 0.27), (s * 0.66, s * 0.36)], fill=(18, 16, 20, 255))
        d.polygon([(s * 0.64, s * 0.33), (s * 0.94, s * 0.34), (s * 0.86, s * 0.40), (s * 0.66, s * 0.39)], fill=(18, 16, 20, 255))
    img = supersample((64, 64), draw)
    # a thin dark outline so it reads on any background
    a = np.array(img)
    alpha = Image.fromarray(a[:, :, 3]).filter(ImageFilter.MaxFilter(3))
    out = Image.new("RGBA", img.size, (8, 6, 6, 0))
    out.putalpha(alpha)
    out.alpha_composite(img)
    save(out, "Icon")
    return out


def shuriken():
    def draw(im, k):
        d = ImageDraw.Draw(im)
        s = 128 * k
        c = s / 2
        pts = []
        for i in range(8):
            ang = i * math.pi / 4 - math.pi / 2
            r = s * 0.48 if i % 2 == 0 else s * 0.19
            # the blades curl a little: the inner points lag behind
            off = 0 if i % 2 == 0 else 0.18
            pts.append((c + r * math.cos(ang + off), c + r * math.sin(ang + off)))
        d.polygon(pts, fill=(168, 172, 182, 255))
        # a bevel: each blade's leading half lighter
        for i in range(0, 8, 2):
            tip = pts[i]
            inner = pts[(i + 1) % 8]
            d.polygon([(c, c), tip, inner], fill=(214, 218, 226, 255))
        d.ellipse([c - s * 0.075, c - s * 0.075, c + s * 0.075, c + s * 0.075], fill=(0, 0, 0, 0))
        d.ellipse([c - s * 0.11, c - s * 0.11, c + s * 0.11, c + s * 0.11], outline=(90, 94, 104, 255), width=int(2 * k))
    save(supersample((128, 128), draw), "Shuriken")


def soft_round(name, size, power=1.8, gain=1.0):
    y, x = np.mgrid[0:size, 0:size]
    r = np.sqrt((x - size / 2 + 0.5) ** 2 + (y - size / 2 + 0.5) ** 2) / (size / 2)
    a = np.clip(1 - r, 0, 1) ** power * gain
    img = np.zeros((size, size, 4), np.uint8)
    img[:, :, :3] = 255
    img[:, :, 3] = np.clip(a * 255, 0, 255).astype(np.uint8)
    save(Image.fromarray(img, "RGBA"), name)


def smoke():
    size = 128
    y, x = np.mgrid[0:size, 0:size]
    acc = np.zeros((size, size))
    for _ in range(14):
        cx, cy = np.random.uniform(0.3, 0.7, 2) * size
        rad = np.random.uniform(0.14, 0.26) * size
        acc += np.clip(1 - np.sqrt((x - cx) ** 2 + (y - cy) ** 2) / rad, 0, 1) ** 1.5
    noise = np.array(Image.fromarray((np.random.rand(32, 32) * 255).astype(np.uint8)).resize((size, size), Image.BICUBIC)) / 255
    a = np.clip(acc * 0.55 * (0.6 + 0.6 * noise), 0, 1)
    edge = np.clip(1 - np.sqrt((x - size / 2) ** 2 + (y - size / 2) ** 2) / (size / 2), 0, 1) ** 0.6
    a *= edge
    img = np.zeros((size, size, 4), np.uint8)
    img[:, :, :3] = 255
    img[:, :, 3] = (a * 255).astype(np.uint8)
    save(Image.fromarray(img, "RGBA").filter(ImageFilter.GaussianBlur(1.2)), "Smoke")


# --- an ink brush stroke (the callout's banner) ----------------------------------------------
def brush():
    """An ink brush stroke: pressed and round at the left, split into dry bristles at the right."""
    W, H, k = 512, 128, 2
    w, h = W * k, H * k
    acc = np.zeros((h, w))
    bristles = 46
    for b in range(bristles):
        o = (b / (bristles - 1)) * 2 - 1 + np.random.normal(0, 0.03)
        ink = np.random.uniform(0.7, 1.0)
        dry_at = np.random.uniform(0.70, 1.0) - 0.18 * abs(o) ** 2
        start = 0.02 + 0.05 * abs(o) ** 1.5 + np.random.uniform(0, 0.02)
        r = np.random.uniform(2.2, 3.6) * k
        wob = np.random.uniform(0, 6.28)
        for t in np.linspace(start, dry_at, 420):
            press = math.sin(min(1, t / 0.18) * math.pi / 2)
            half = (0.33 * press + 0.06) * h * (1 - 0.40 * t)
            px = (0.02 + 0.96 * t) * w
            py = h / 2 + o * half + math.sin(t * 5 + wob) * 1.5 * k - t * 10 * k
            if np.random.rand() < 0.01 + 0.9 * max(0, t - dry_at + 0.12) ** 1.2:
                continue
            x0, x1, y0, y1 = int(px - r), int(px + r), int(py - r * 0.7), int(py + r * 0.7)
            if y0 < 0 or y1 >= h or x1 >= w:
                continue
            acc[y0:y1, x0:x1] = np.maximum(acc[y0:y1, x0:x1], ink)
    img = Image.fromarray((acc * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0 * k)).resize((W, H), Image.LANCZOS)
    a = np.array(img).astype(float) / 255
    grain = np.array(Image.fromarray((np.random.rand(32, 128) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)) / 255
    a = np.clip((a - 0.18) * 1.7, 0, 1) * (0.82 + 0.18 * grain)
    out = np.zeros((H, W, 4), np.uint8)
    out[:, :, :3] = 255  # white: tinted in game (ink black, chilli red...)
    out[:, :, 3] = (a * 255).astype(np.uint8)
    save(Image.fromarray(out, "RGBA"), "Brush")


def slash():
    W, H = 512, 32
    y, x = np.mgrid[0:H, 0:W]
    t = x / W
    core = np.exp(-((y - H / 2) / (1.2 + 5 * np.sin(t * math.pi))) ** 2)
    a = core * np.clip(np.sin(t * math.pi) * 1.4, 0, 1) * (t ** 0.6)
    img = np.zeros((H, W, 4), np.uint8)
    img[:, :, :3] = 255
    img[:, :, 3] = np.clip(a * 255, 0, 255).astype(np.uint8)
    save(Image.fromarray(img, "RGBA"), "Slash")


def enso():
    def draw(im, k):
        s = 256 * k
        d = ImageDraw.Draw(im)
        c = s / 2
        for i in range(420):
            t = i / 420
            ang = -math.pi * 0.35 + t * math.pi * 1.86
            r = s * 0.40 + math.sin(t * 9) * s * 0.006
            w = s * (0.028 + 0.05 * math.sin(t * math.pi) ** 0.8) * (1 - 0.6 * t)
            x, y = c + r * math.cos(ang), c + r * math.sin(ang)
            if random.random() < 0.15 * t:
                continue
            d.ellipse([x - w, y - w, x + w, y + w], fill=(255, 255, 255, 255))
    save(supersample((256, 256), draw, factor=2), "Enso")


# --- the DENIED stamp --------------------------------------------------------------------------
def stamp():
    W, H = 512, 256
    k = 2
    im = Image.new("L", (W * k, H * k), 0)
    d = ImageDraw.Draw(im)
    m = 18 * k
    d.rounded_rectangle([m, m, W * k - m, H * k - m], radius=22 * k, outline=255, width=14 * k)
    d.rounded_rectangle([m + 24 * k, m + 24 * k, W * k - m - 24 * k, H * k - m - 24 * k], radius=12 * k, outline=255, width=5 * k)
    font = ImageFont.truetype(os.path.join(FONTS, "BebasNeue.ttf"), 168 * k)
    text = "DENIED"
    bbox = d.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    d.text(((W * k - tw) / 2 - bbox[0], (H * k - th) / 2 - bbox[1] + 4 * k), text, font=font, fill=255)
    im = im.resize((W, H), Image.LANCZOS)
    a = np.array(im).astype(float) / 255
    # ink wear: blotchy noise takes bits out, like a rubber stamp on rough paper
    noise = np.array(Image.fromarray((np.random.rand(64, 128) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)).astype(float) / 255
    speck = np.random.rand(H, W)
    a = a * np.clip(0.55 + noise * 0.9, 0, 1)
    a[speck < 0.05] *= 0.2
    out = np.zeros((H, W, 4), np.uint8)
    out[:, :, 0], out[:, :, 1], out[:, :, 2] = 255, 255, 255  # white: tinted red in game
    out[:, :, 3] = np.clip(a * 255, 0, 255).astype(np.uint8)
    save(Image.fromarray(out, "RGBA"), "Stamp")


if __name__ == "__main__":
    icon()
    shuriken()
    soft_round("Glow", 128)
    smoke()
    brush()
    slash()
    enso()
    stamp()
