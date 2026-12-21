"""Generate Rand1000's textures (32-bit TGA, power-of-two sizes) into Rand1000/Media.

Run: C:/Python312/python -I tools/make_media.py
Everything is drawn 4x larger and scaled down for smooth edges. White shapes are tinted in game with
SetVertexColor; the coin is drawn in colour.
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Rand1000", "Media")
SS = 4  # supersampling


def canvas(size):
    return Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))


def save(img, name, size):
    img = img.resize((size, size), Image.LANCZOS)
    img.save(os.path.join(OUT, name + ".tga"))
    print("wrote", name + ".tga")


def ring_solid(size=256):
    img = canvas(size)
    d = ImageDraw.Draw(img)
    s = size * SS
    w = 5 * SS
    d.ellipse([w, w, s - w, s - w], outline=(255, 255, 255, 255), width=w)
    save(img, "ring", size)


def ring_bold(size=64):
    """Thick ring with a faint fill, for small round buttons (about 24px on screen)."""
    img = canvas(size)
    d = ImageDraw.Draw(img)
    s = size * SS
    w = 7 * SS
    pad = 2 * SS
    d.ellipse([pad, pad, s - pad, s - pad], fill=(255, 255, 255, 40), outline=(255, 255, 255, 255), width=w)
    save(img, "ringbold", size)


def help_button(size=64):
    """The header help button: the bold ring with a '?' drawn in, centred on its ink, not its text box."""
    from PIL import ImageFont
    img = canvas(size)
    d = ImageDraw.Draw(img)
    s = size * SS
    w = 7 * SS
    pad = 2 * SS
    d.ellipse([pad, pad, s - pad, s - pad], fill=(255, 255, 255, 40), outline=(255, 255, 255, 255), width=w)
    font = ImageFont.truetype(os.path.join(OUT, "Fonts", "Cinzel-Bold.ttf"), int(s * 0.56))
    l, t, r, b = d.textbbox((0, 0), "?", font=font)
    d.text((s / 2 - (l + r) / 2, s / 2 - (t + b) / 2), "?", font=font, fill=(255, 255, 255, 255))
    save(img, "helpbutton", size)


def ring_dash(size=256):
    """Segmented ring with longer marks every 6th segment: looks good spinning."""
    img = canvas(size)
    d = ImageDraw.Draw(img)
    s = size * SS
    c = s / 2
    count = 60
    for i in range(count):
        a = 2 * math.pi * i / count
        long_mark = i % 5 == 0
        r1 = c - 6 * SS
        r2 = c - (26 if long_mark else 16) * SS
        width = (5 if long_mark else 3) * SS
        x1, y1 = c + r1 * math.cos(a), c + r1 * math.sin(a)
        x2, y2 = c + r2 * math.cos(a), c + r2 * math.sin(a)
        alpha = 255 if long_mark else 150
        d.line([x1, y1, x2, y2], fill=(255, 255, 255, alpha), width=width)
    save(img, "ringdash", size)


def glow(size=256):
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    px = img.load()
    c = (size - 1) / 2
    for y in range(size):
        for x in range(size):
            r = math.hypot(x - c, y - c) / c
            a = max(0.0, 1.0 - r)
            a = a ** 2.2
            px[x, y] = (255, 255, 255, int(255 * a))
    img.save(os.path.join(OUT, "glow.tga"))
    print("wrote glow.tga")


def rounded_mask(s, radius):
    m = Image.new("L", (s, s), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, s - 1, s - 1], radius=radius, fill=255)
    return m


def dice(size=128):
    """White die face (five) with transparent pips."""
    s = size * SS
    pad = 8 * SS
    body = Image.new("L", (s, s), 0)
    ImageDraw.Draw(body).rounded_rectangle([pad, pad, s - pad, s - pad], radius=22 * SS, fill=255)
    pips = ImageDraw.Draw(body)
    r = 10 * SS
    q1, q3, mid = s * 0.32, s * 0.68, s * 0.5
    for (x, y) in [(q1, q1), (q3, q1), (mid, mid), (q1, q3), (q3, q3)]:
        pips.ellipse([x - r, y - r, x + r, y + r], fill=0)
    img = Image.new("RGBA", (s, s), (255, 255, 255, 0))
    img.putalpha(body)
    save(img, "dice", size)


def crown(size=64):
    img = canvas(size)
    d = ImageDraw.Draw(img)
    s = size * SS
    pts = [
        (0.10, 0.78), (0.10, 0.34), (0.32, 0.55), (0.50, 0.22), (0.68, 0.55), (0.90, 0.34), (0.90, 0.78),
    ]
    d.polygon([(x * s, y * s) for x, y in pts], fill=(255, 255, 255, 255))
    d.rectangle([0.10 * s, 0.80 * s, 0.90 * s, 0.88 * s], fill=(255, 255, 255, 255))
    for x, y in [(0.10, 0.30), (0.50, 0.17), (0.90, 0.30)]:
        r = 0.06 * s
        d.ellipse([x * s - r, y * s - r, x * s + r, y * s + r], fill=(255, 255, 255, 255))
    save(img, "crown", size)


def star(size=64):
    img = canvas(size)
    d = ImageDraw.Draw(img)
    s = size * SS
    c = s / 2
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        r = (0.46 if i % 2 == 0 else 0.20) * s
        pts.append((c + r * math.cos(a), c + r * math.sin(a) + 0.03 * s))
    d.polygon(pts, fill=(255, 255, 255, 255))
    save(img, "star", size)


def coin(size=64):
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    # radial gold gradient
    grad = Image.new("RGBA", (s, s))
    gp = grad.load()
    c = s / 2
    for y in range(s):
        for x in range(s):
            t = min(1.0, math.hypot(x - c * 0.8, y - c * 0.7) / (s * 0.75))
            r = int(255 * (1 - 0.30 * t))
            g = int(222 * (1 - 0.40 * t))
            b = int(120 * (1 - 0.70 * t))
            gp[x, y] = (r, g, b, 255)
    mask = Image.new("L", (s, s), 0)
    pad = 4 * SS
    ImageDraw.Draw(mask).ellipse([pad, pad, s - pad, s - pad], fill=255)
    img.paste(grad, (0, 0), mask)
    d = ImageDraw.Draw(img)
    inner = 13 * SS
    d.ellipse([inner, inner, s - inner, s - inner], outline=(150, 100, 30, 200), width=3 * SS)
    save(img, "coin", size)


def check(size=32):
    img = canvas(size)
    d = ImageDraw.Draw(img)
    s = size * SS
    d.line([(0.18 * s, 0.52 * s), (0.42 * s, 0.76 * s), (0.84 * s, 0.26 * s)], fill=(255, 255, 255, 255),
           width=int(0.14 * s), joint="curve")
    save(img, "check", size)


def sync(size=32):
    img = canvas(size)
    d = ImageDraw.Draw(img)
    s = size * SS
    w = int(0.11 * s)
    d.arc([0.15 * s, 0.15 * s, 0.85 * s, 0.85 * s], start=200, end=340, fill=(255, 255, 255, 255), width=w)
    d.arc([0.15 * s, 0.15 * s, 0.85 * s, 0.85 * s], start=20, end=160, fill=(255, 255, 255, 255), width=w)
    d.polygon([(0.80 * s, 0.22 * s), (0.95 * s, 0.45 * s), (0.66 * s, 0.45 * s)], fill=(255, 255, 255, 255))
    d.polygon([(0.20 * s, 0.78 * s), (0.05 * s, 0.55 * s), (0.34 * s, 0.55 * s)], fill=(255, 255, 255, 255))
    save(img, "sync", size)


# ---------------------------------------------------------------------------
# AAA pass: one icon finish, wordmark, emblem, frame dressing
# ---------------------------------------------------------------------------
FONTS = os.path.join(OUT, "Fonts")


def finish(mask, size, rim=1.4, shade=(1.0, 0.74)):
    """Every icon gets the same finish: a soft top-to-bottom shade (reads as metal once tinted) and a thin
    dark rim so it stays crisp on any background. mask is a supersampled 'L' image."""
    s = mask.size[0]
    r = max(1, int(rim * SS * s / (size * SS)))
    rim_mask = mask.filter(ImageFilter.MaxFilter(r * 2 + 1)).filter(ImageFilter.GaussianBlur(r * 0.6))
    out = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    dark = Image.new("RGBA", (s, s), (0, 0, 0, 255))
    out.paste(dark, (0, 0), rim_mask.point(lambda v: int(v * 0.55)))
    grad = Image.new("L", (1, s))
    for y in range(s):
        t = y / (s - 1)
        grad.putpixel((0, y), int(255 * (shade[0] + (shade[1] - shade[0]) * t)))
    grad = grad.resize((s, s))
    face = Image.merge("RGBA", (grad, grad, grad, Image.new("L", (s, s), 255)))
    out.paste(face, (0, 0), mask)
    return out


def icon(name, size, draw_fn):
    s = size * SS
    mask = Image.new("L", (s, s), 0)
    draw_fn(ImageDraw.Draw(mask), s)
    save(finish(mask, size), name, size)


def icons():
    def dice_fn(d, s):
        pad = 0.10 * s
        d.rounded_rectangle([pad, pad, s - pad, s - pad], radius=0.18 * s, fill=255)
        r = 0.075 * s
        q1, q3, mid = s * 0.32, s * 0.68, s * 0.5
        for (x, y) in [(q1, q1), (q3, q1), (mid, mid), (q1, q3), (q3, q3)]:
            d.ellipse([x - r, y - r, x + r, y + r], fill=0)

    def crown_fn(d, s):
        pts = [(0.12, 0.76), (0.12, 0.36), (0.32, 0.54), (0.50, 0.24), (0.68, 0.54), (0.88, 0.36), (0.88, 0.76)]
        d.polygon([(x * s, y * s) for x, y in pts], fill=255)
        d.rounded_rectangle([0.12 * s, 0.79 * s, 0.88 * s, 0.88 * s], radius=0.03 * s, fill=255)
        for x, y in [(0.12, 0.31), (0.50, 0.19), (0.88, 0.31)]:
            r = 0.06 * s
            d.ellipse([x * s - r, y * s - r, x * s + r, y * s + r], fill=255)

    def star_fn(d, s):
        c = s / 2
        pts = []
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5
            r = (0.44 if i % 2 == 0 else 0.20) * s
            pts.append((c + r * math.cos(a), c + r * math.sin(a) + 0.03 * s))
        d.polygon(pts, fill=255)

    def check_fn(d, s):
        d.line([(0.20 * s, 0.52 * s), (0.42 * s, 0.74 * s), (0.82 * s, 0.28 * s)], fill=255,
               width=int(0.15 * s), joint="curve")
        for x, y in [(0.20, 0.52), (0.82, 0.28)]:
            r = 0.075 * s
            d.ellipse([x * s - r, y * s - r, x * s + r, y * s + r], fill=255)

    def sync_fn(d, s):
        w = int(0.12 * s)
        box = [0.17 * s, 0.17 * s, 0.83 * s, 0.83 * s]
        d.arc(box, start=205, end=335, fill=255, width=w)
        d.arc(box, start=25, end=155, fill=255, width=w)
        d.polygon([(0.79 * s, 0.20 * s), (0.94 * s, 0.44 * s), (0.64 * s, 0.44 * s)], fill=255)
        d.polygon([(0.21 * s, 0.80 * s), (0.06 * s, 0.56 * s), (0.36 * s, 0.56 * s)], fill=255)

    def clock_fn(d, s):
        w = int(0.12 * s)
        d.ellipse([0.12 * s, 0.12 * s, 0.88 * s, 0.88 * s], outline=255, width=w)
        d.line([(0.5 * s, 0.5 * s), (0.5 * s, 0.28 * s)], fill=255, width=int(0.10 * s))
        d.line([(0.5 * s, 0.5 * s), (0.66 * s, 0.6 * s)], fill=255, width=int(0.10 * s))
        r = 0.065 * s
        d.ellipse([0.5 * s - r, 0.5 * s - r, 0.5 * s + r, 0.5 * s + r], fill=255)

    icon("dice", 128, dice_fn)
    icon("crown", 64, crown_fn)
    icon("star", 64, star_fn)
    icon("check", 32, check_fn)
    icon("sync", 32, sync_fn)
    icon("clock", 32, clock_fn)


def gold_fill(s, top=(255, 236, 170), mid=(245, 196, 82), bottom=(133, 92, 24)):
    g = Image.new("RGBA", (1, s))
    for y in range(s):
        t = y / (s - 1)
        if t < 0.5:
            u = t / 0.5
            c = [int(top[i] + (mid[i] - top[i]) * u) for i in range(3)]
        else:
            u = (t - 0.5) / 0.5
            c = [int(mid[i] + (bottom[i] - mid[i]) * u) for i in range(3)]
        g.putpixel((0, y), (c[0], c[1], c[2], 255))
    return g


def gold_layer(mask, glow_rgb=(245, 180, 60)):
    """Mask -> bevelled gold: gradient face, dark outline, bright top edge, soft outer glow."""
    w, h = mask.size
    face = gold_fill(h).resize((w, h))
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    glow = mask.filter(ImageFilter.GaussianBlur(10 * SS))
    out.paste(Image.new("RGBA", (w, h), glow_rgb + (255,)), (0, 0), glow.point(lambda v: int(v * 0.55)))
    outline = mask.filter(ImageFilter.MaxFilter(2 * SS + 1))
    out.paste(Image.new("RGBA", (w, h), (28, 16, 4, 255)), (0, 0), outline)
    out.paste(face, (0, 0), mask)
    # bevel: the mask shifted down, subtracted, gives the top edges
    shifted = Image.new("L", (w, h), 0)
    shifted.paste(mask, (0, int(1.5 * SS)))
    edge = Image.eval(Image.composite(Image.new("L", (w, h), 0), mask, shifted), lambda v: v)
    edge = edge.filter(ImageFilter.GaussianBlur(0.6 * SS))
    out.paste(Image.new("RGBA", (w, h), (255, 250, 225, 255)), (0, 0), edge.point(lambda v: int(v * 0.85)))
    return out


def wordmark():
    """'RAND 1K' in Cinzel Bold, gold with a bevel and glow. 512x128, shown at about 240x60."""
    from PIL import ImageFont
    W, H = 512 * SS, 128 * SS
    font = ImageFont.truetype(os.path.join(FONTS, "Cinzel-Bold.ttf"), 86 * SS)
    small = ImageFont.truetype(os.path.join(FONTS, "Cinzel-Bold.ttf"), 86 * SS)
    text = ["R", "A", "N", "D", " ", "1", "K"]
    track = 6 * SS
    widths = [font.getlength(ch) for ch in text]
    total = sum(widths) + track * (len(text) - 1)
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    x = (W - total) / 2
    for ch, w in zip(text, widths):
        f = small if ch in "1K" else font
        d.text((x, H * 0.52), ch, font=f, fill=255, anchor="lm")
        x += w + track
    img = gold_layer(mask)
    img = img.resize((512, 128), Image.LANCZOS)
    img.save(os.path.join(OUT, "wordmark.tga"))
    print("wrote wordmark.tga")


def emblem(size=128):
    """Header and card emblem: a gold die showing the one pip that loses, inside a thin ring."""
    s = size * SS
    mask = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(mask)
    pad = 0.20 * s
    d.rounded_rectangle([pad, pad, s - pad, s - pad], radius=0.12 * s, fill=255)
    ring = Image.new("L", (s, s), 0)
    ImageDraw.Draw(ring).ellipse([0.05 * s, 0.05 * s, 0.95 * s, 0.95 * s], outline=255, width=int(0.035 * s))
    mask = Image.composite(Image.new("L", (s, s), 255), mask, ring)
    img = gold_layer(mask, glow_rgb=(245, 170, 50))
    # the single pip: a deep red jewel
    d2 = ImageDraw.Draw(img)
    r = 0.085 * s
    c = s / 2
    d2.ellipse([c - r - 2 * SS, c - r - 2 * SS, c + r + 2 * SS, c + r + 2 * SS], fill=(40, 6, 6, 255))
    d2.ellipse([c - r, c - r, c + r, c + r], fill=(200, 30, 30, 255))
    hr = r * 0.4
    d2.ellipse([c - r * 0.45 - hr, c - r * 0.45 - hr, c - r * 0.45 + hr, c - r * 0.45 + hr], fill=(255, 150, 150, 200))
    save(img, "emblem", size)


def corner(size=64):
    """Top-left frame ornament (white, tinted gold in game): an L bracket with a diamond and a dot."""
    s = size * SS
    m = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(m)
    w = int(0.05 * s)
    o = int(0.06 * s)
    d.line([(o, 0.80 * s), (o, o), (0.80 * s, o)], fill=255, width=w, joint="curve")
    d.line([(o + 0.12 * s, 0.45 * s), (o + 0.12 * s, o + 0.12 * s), (0.45 * s, o + 0.12 * s)], fill=150, width=int(w * 0.6))
    cx, cy, r = o + 0.12 * s, o + 0.12 * s, 0.075 * s
    d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=255)
    for x, y in [(0.80 * s, o), (o, 0.80 * s)]:
        rr = 0.035 * s
        d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=255)
    img = Image.new("RGBA", (s, s), (255, 255, 255, 0))
    img.putalpha(m)
    save(img, "corner", size)


def grain(size=128):
    """Tileable film grain: white and black specks at very low alpha."""
    import random
    rnd = random.Random(7)
    img = Image.new("RGBA", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            v = rnd.random()
            if v < 0.5:
                px[x, y] = (0, 0, 0, int(rnd.random() * 60))
            else:
                px[x, y] = (255, 255, 255, int(rnd.random() * 34))
    img.save(os.path.join(OUT, "grain.tga"))
    print("wrote grain.tga")


def sweep(size=128):
    """A soft vertical band of light, moved across banners for a shine."""
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    px = img.load()
    for x in range(size):
        t = abs(x - (size - 1) / 2) / ((size - 1) / 2)
        a = int(255 * max(0.0, 1 - t) ** 2.4)
        for y in range(size):
            px[x, y] = (255, 255, 255, a)
    img.save(os.path.join(OUT, "sweep.tga"))
    print("wrote sweep.tga")


def main():
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:]
    if only:  # e.g. python tools/make_media.py ring_bold
        for name in only:
            globals()[name]()
        return 0
    ring_solid()
    ring_bold()
    ring_dash()
    glow()
    dice()
    crown()
    star()
    coin()
    check()
    sync()
    icons()  # the finished icon set replaces the plain dice/crown/star/check/sync above
    wordmark()
    emblem()
    corner()
    grain()
    sweep()
    if os.path.isdir(ART):
        user_art()  # the user's logo and die replace the code-drawn wordmark and emblem
    return 0



# ---------------------------------------------------------------------------
# The user's art. Logo: Rand1000/Media/R1k-Logos/R1k (LOGO = "Condor" bold or "Pandion" script).
# Die: Rand1000/Media/Death-Dice. Run: python -I tools/make_media.py user_art
# ---------------------------------------------------------------------------
ART = os.path.join(OUT, "Death-Dice")
ART_LOGO = os.path.join(OUT, "R1k-Logos", "R1k")
LOGO = "Condor"


def defringe(img, cut=90, erode=1):
    """Drop faint halo pixels and shave the alpha edge, so no coloured speckles remain."""
    r, g, b, a = img.split()
    a = a.point(lambda v: 0 if v < cut else v)
    if erode:
        a = a.filter(ImageFilter.MinFilter(erode * 2 + 1))
        a = a.filter(ImageFilter.GaussianBlur(0.7))
    return Image.merge("RGBA", (r, g, b, a))


def user_art():
    # Logo: crop to the art, scale to 512 wide, pad to 512x256. The game crops the padding with SetTexCoord.
    logo = defringe(Image.open(os.path.join(ART_LOGO, "R1k-%s.png" % LOGO)).convert("RGBA"), cut=24, erode=0)
    logo = logo.crop(logo.getbbox())
    h = round(logo.height * 512 / logo.width)
    canvas = Image.new("RGBA", (512, 256), (0, 0, 0, 0))
    canvas.paste(logo.resize((512, h), Image.LANCZOS), (0, 0))
    canvas.save(os.path.join(OUT, "wordmark.tga"))
    print("wrote wordmark.tga (from R1k-%s.png): art is 512x%d, texcoord bottom %.4f" % (LOGO, h, h / 256))
    die = defringe(Image.open(os.path.join(ART, "Death-Die.png")).convert("RGBA"), cut=24, erode=0)
    die.resize((128, 128), Image.LANCZOS).save(os.path.join(OUT, "emblem.tga"))
    print("wrote emblem.tga (from Death-Die.png)")
    Image.open(os.path.join(ART, "Death-Die-64.png")).convert("RGBA").save(os.path.join(OUT, "icon.tga"))
    print("wrote icon.tga (from Death-Die-64.png)")


if __name__ == "__main__":
    sys.exit(main())
