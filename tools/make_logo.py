"""Draws the Spicy Ninja Alerts logo and the addon's icon from code (needs Pillow).

    python3 tools/make_logo.py

Writes:
  docs/logo.png                       1024px square logo (CurseForge, GitHub)
  docs/logo-400.png                   400px, for sites with small upload limits
  SpicyNinjaAlerts/Media/Art/Icon.tga 64px in-game icon (the masked chilli and its shuriken, no tile)

The same tile and chilli as Spicy Kill Streaks' logo (tools/make_art.py there), wearing a ninja mask
with its headband tails flying, a puff of smoke behind and a gold shuriken where SKS has its skull.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent


def bezier(p0, p1, p2, p3, n=80):
    pts = []
    for i in range(n + 1):
        t = i / n
        a, b, c, d = (1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3
        pts.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return pts


def odd(n):
    n = max(3, int(round(n)))
    return n if n % 2 else n + 1


def draw_chilli(S):
    """Chilli on a transparent S x S canvas. Designed on a 512 grid, scaled by k."""
    k = S / 512
    P = lambda *pts: [(x * k, y * k) for x, y in pts]  # noqa: E731
    B = lambda a, b, c, d, n=80: bezier(*P(a, b, c, d), n)  # noqa: E731

    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    def layer(points, fill, blur=0):
        lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        ImageDraw.Draw(lay).polygon(points, fill=fill)
        if blur:
            lay = lay.filter(ImageFilter.GaussianBlur(blur * k))
        return lay

    body = B((350, 150), (470, 260), (360, 470), (95, 445)) + B((95, 445), (300, 400), (330, 260), (245, 175)) + B((245, 175), (275, 130), (320, 125), (350, 150), 20)

    outline = layer(body, (40, 6, 6, 255)).filter(ImageFilter.MaxFilter(odd(17 * k)))
    img.alpha_composite(outline)
    img.alpha_composite(layer(body, (214, 32, 28, 255)))
    shade = B((392, 250), (400, 380), (300, 450), (110, 440)) + B((110, 440), (290, 415), (360, 330), (392, 250), 30)
    img.alpha_composite(layer(shade, (150, 14, 16, 200), blur=6))
    gloss = B((300, 190), (360, 220), (360, 300), (318, 340), 30) + B((318, 340), (335, 290), (330, 230), (300, 190), 30)
    img.alpha_composite(layer(gloss, (255, 190, 170, 210), blur=4))

    calyx = P((225, 165), (260, 120), (300, 108), (345, 118), (372, 150), (340, 160), (300, 150), (262, 172))
    img.alpha_composite(layer(calyx, (16, 40, 10, 255)).filter(ImageFilter.MaxFilter(odd(13 * k))))
    d = ImageDraw.Draw(img)
    d.polygon(calyx, fill=(70, 160, 40, 255))
    stem = B((300, 112), (295, 70), (320, 40), (365, 35), 40)
    for w, col in ((30 * k, (16, 40, 10, 255)), (18 * k, (90, 175, 50, 255))):
        d.line(stem, fill=col, width=int(w), joint="curve")
        for p in (stem[0], stem[-1]):
            d.ellipse((p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2), fill=col)
    return img



def layer_poly(S, points, fill, blur=0):
    lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(lay).polygon(points, fill=fill)
    if blur:
        lay = lay.filter(ImageFilter.GaussianBlur(blur))
    return lay


def draw_mask(S, chilli):
    """The ninja mask on the chilli (512 grid): a band across the pod's top, eye slits, two tails."""
    k = S / 512
    P = lambda *pts: [(x * k, y * k) for x, y in pts]  # noqa: E731
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ink, edge = (26, 22, 28, 255), (8, 6, 8, 255)
    # the tails, flying out to the left from the knot behind the pod
    tail1 = bezier(*P((262, 212), (200, 170), (140, 190), (70, 150)), 40) + bezier(*P((70, 150), (120, 205), (185, 205), (255, 240)), 40)
    tail2 = bezier(*P((258, 236), (190, 240), (140, 280), (62, 262)), 40) + bezier(*P((62, 262), (130, 300), (200, 285), (256, 256)), 40)
    tails = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    td = ImageDraw.Draw(tails)
    for t in (tail1, tail2):
        td.polygon(t, fill=ink)
    img.alpha_composite(tails.filter(ImageFilter.MaxFilter(odd(13 * k))).point(lambda v: v) if False else tails)
    # the band: a wide strip across the pod, kept to the chilli's shape plus a little overhang
    band = P((228, 196), (440, 214), (432, 290), (222, 268))
    lay = layer_poly(S, band, ink)
    body_a = chilli.getchannel("A")
    band_a = Image.composite(lay.getchannel("A"), Image.new("L", (S, S), 0), body_a)
    band_img = Image.new("RGBA", (S, S), ink)
    band_img.putalpha(band_a)
    outline = Image.new("RGBA", (S, S), edge)
    outline.putalpha(band_a.filter(ImageFilter.MaxFilter(odd(11 * k))))
    # the knot where the tails leave the band
    knot = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(knot).ellipse(P((238, 206), (284, 252))[0] + P((284, 252))[0], fill=ink)
    tails_out = Image.new("RGBA", (S, S), edge)
    tails_out.putalpha(Image.alpha_composite(tails, knot).getchannel("A").filter(ImageFilter.MaxFilter(odd(11 * k))))
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.alpha_composite(tails_out)
    out.alpha_composite(tails)
    out.alpha_composite(knot)
    out.alpha_composite(outline)
    out.alpha_composite(band_img)
    # a soft sheen along the band's top
    sheen = layer_poly(S, P((300, 214), (420, 226), (418, 236), (300, 226)), (255, 255, 255, 40), blur=3 * k)
    sheen.putalpha(Image.composite(sheen.getchannel("A"), Image.new("L", (S, S), 0), band_a))
    out.alpha_composite(sheen)
    # the eyes: angry slits, the pupils looking out to the side
    d = ImageDraw.Draw(out)
    white = (250, 244, 232, 255)
    # (the top edges slope down toward the middle: a scowl)
    d.polygon(P((290, 228), (346, 242), (340, 258), (298, 256)), fill=white)
    d.polygon(P((360, 244), (412, 234), (404, 260), (364, 262)), fill=white)
    # pupils to the side: a sideways look at your loot
    d.ellipse(P((318, 240), (338, 258))[0] + P((338, 258))[0], fill=edge)
    d.ellipse(P((386, 240), (404, 258))[0] + P((404, 258))[0], fill=edge)
    return out


def draw_shuriken(S, gold=True):
    """A four-point throwing star, gold with a darker bevel and a glow (512 grid)."""
    k = S / 512
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    c = 256 * k
    pts = []
    for i in range(8):
        a = i * math.pi / 4 - math.pi / 2 + 0.25
        r = (232 if i % 2 == 0 else 74) * k
        off = 0 if i % 2 == 0 else 0.22
        pts.append((c + r * math.cos(a + off), c + r * math.sin(a + off)))
    base = (255, 209, 0, 255) if gold else (190, 196, 206, 255)
    light = (255, 240, 170, 255) if gold else (236, 240, 246, 255)
    dark = (70, 40, 0, 255) if gold else (40, 44, 52, 255)
    glow = layer_poly(S, pts, (255, 190, 40, 150) if gold else (200, 220, 255, 110))
    img.alpha_composite(glow.filter(ImageFilter.MaxFilter(odd(41 * k))).filter(ImageFilter.GaussianBlur(24 * k)))
    img.alpha_composite(layer_poly(S, pts, dark).filter(ImageFilter.MaxFilter(odd(27 * k))))
    img.alpha_composite(layer_poly(S, pts, base))
    d = ImageDraw.Draw(img)
    for i in range(0, 8, 2):
        d.polygon([(c, c), pts[i], pts[(i + 1) % 8]], fill=light)
    hole = 44 * k
    d.ellipse((c - hole - 14 * k, c - hole - 14 * k, c + hole + 14 * k, c + hole + 14 * k), fill=dark)
    d.ellipse((c - hole, c - hole, c + hole, c + hole), fill=(0, 0, 0, 0))
    return img


def draw_smoke(S, seed=3):
    """Puffs of smoke, grey, soft (for the vanishing ninja)."""
    import random
    rnd = random.Random(seed)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for _ in range(26):
        x, y = rnd.uniform(0.05, 0.62) * S, rnd.uniform(0.45, 0.95) * S
        r = rnd.uniform(0.05, 0.12) * S
        g = rnd.randint(120, 175)
        d.ellipse((x - r, y - r, x + r, y + r), fill=(g, g, g + 8, 120))
    return img.filter(ImageFilter.GaussianBlur(S * 0.018))


def draw_logo(S):
    W = S * 2
    tile = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    grad = Image.new("RGBA", (W, W))
    gd = ImageDraw.Draw(grad)
    for y in range(W):
        t = y / W
        gd.line([(0, y), (W, y)], fill=(int(30 - 15 * t), int(24 - 12 * t), int(32 - 15 * t), 255))
    glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((W * 0.20, W * 0.20, W * 0.88, W * 0.88), fill=(255, 70, 30, 110))
    grad.alpha_composite(glow.filter(ImageFilter.GaussianBlur(W * 0.12)))
    mask = Image.new("L", (W, W), 0)
    r = int(W * 0.2)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, W - 1, W - 1), radius=r, fill=255)
    tile.paste(grad, (0, 0), mask)

    cs = int(W * 0.86)
    ox, oy = int(W * 0.07), int(W * 0.10)
    # the smoke, kept inside the tile
    smoke = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    smoke.alpha_composite(draw_smoke(W), (0, 0))
    sm = Image.new("L", (W, W), 0)
    sm.paste(smoke.getchannel("A"), (0, 0), mask)
    smoke.putalpha(sm)
    tile.alpha_composite(smoke)

    chilli = draw_chilli(cs)
    shadow = Image.new("RGBA", (cs, cs), (0, 0, 0, 0))
    shadow.putalpha(chilli.getchannel("A").point(lambda a: int(a * 0.55)))
    shadow = shadow.filter(ImageFilter.GaussianBlur(W * 0.015))
    tile.alpha_composite(shadow, (ox + int(W * 0.015), oy + int(W * 0.025)))
    tile.alpha_composite(chilli, (ox, oy))
    tile.alpha_composite(draw_mask(cs, chilli), (ox, oy))

    border = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    bw = max(2, int(W * 0.012))
    ImageDraw.Draw(border).rounded_rectangle((bw, bw, W - 1 - bw, W - 1 - bw), radius=r - bw, outline=(255, 140, 60, 110), width=bw)
    tile.alpha_composite(border)
    ks = int(W * 0.34)
    tile.alpha_composite(draw_shuriken(ks), (int(W * 0.62), int(W * 0.05)))
    return tile.resize((S, S), Image.LANCZOS)


def draw_icon(S):
    """The in-game icon: the masked chilli and a small shuriken, on nothing."""
    W = 512
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    chilli = draw_chilli(W)
    img.alpha_composite(chilli)
    img.alpha_composite(draw_mask(W, chilli))
    img.alpha_composite(draw_shuriken(int(W * 0.40)), (int(W * 0.58), int(W * 0.0)))
    return img.resize((S, S), Image.LANCZOS)


if __name__ == "__main__":
    (ROOT / "docs").mkdir(exist_ok=True)
    logo = draw_logo(1024)
    logo.save(ROOT / "docs" / "logo.png")
    logo.resize((400, 400), Image.LANCZOS).save(ROOT / "docs" / "logo-400.png")
    draw_icon(64).save(ROOT / "SpicyNinjaAlerts" / "Media" / "Art" / "Icon.tga")
    draw_icon(256).save(ROOT / "docs" / "icon-256.png")
    print("wrote docs/logo.png, docs/logo-400.png, docs/icon-256.png, Media/Art/Icon.tga")
