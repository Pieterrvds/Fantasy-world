"""Tekent de bladeren voor de planten in een atlas van 4 bij 4 tegels. Nodig: numpy en Pillow.
Uitvoeren vanuit de projectmap: python3 tools/make_foliage.py"""
import math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
S = 768  # driemaal te groot tekenen
R = random.Random(4)
def tile():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))
def col(c, v=22):
    k = R.uniform(-v, v)
    return tuple(int(max(0, min(255, x + k + R.uniform(-6, 6)))) for x in c) + (255,)
def leaf(d, x, y, a, l, w, c):
    p = []
    for t in (0, .2, .45, .7, 1): p.append((x + math.cos(a) * l * t - math.sin(a) * w * math.sin(math.pi * t ** .8), y + math.sin(a) * l * t + math.cos(a) * w * math.sin(math.pi * t ** .8)))
    for t in (.7, .45, .2): p.append((x + math.cos(a) * l * t + math.sin(a) * w * math.sin(math.pi * t ** .8), y + math.sin(a) * l * t - math.cos(a) * w * math.sin(math.pi * t ** .8)))
    d.polygon(p, fill=c); d.line([(x, y), (x + math.cos(a) * l * .9, y + math.sin(a) * l * .9)], fill=tuple(int(v * .75) for v in c[:3]) + (255,), width=3)
def pine():
    im = tile(); d = ImageDraw.Draw(im)
    for b in range(15):
        a = -math.pi / 2 + (b - 7) * .16 + R.uniform(-.1, .1); L = S * R.uniform(.55, .86)
        x0, y0 = S / 2, S * .97; x1, y1 = x0 + math.cos(a) * L, y0 + math.sin(a) * L
        d.line([(x0, y0), (x1, y1)], fill=(74, 52, 36, 255), width=7)
        for i in range(120):
            t = R.uniform(.22, 1); x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t; aa = a + R.uniform(-1.1, 1.1); l = R.uniform(40, 92)
            d.line([(x, y), (x + math.cos(aa) * l, y + math.sin(aa) * l)], fill=col((74, 98, 52)), width=4)
    return im
def broad():
    im = tile(); d = ImageDraw.Draw(im)
    for i in range(520):
        r = S * .43 * math.sqrt(R.random()); a = R.uniform(0, 6.3); x, y = S / 2 + math.cos(a) * r, S / 2 + math.sin(a) * r
        leaf(d, x, y, R.uniform(0, 6.3), R.uniform(46, 82), R.uniform(10, 17), col((62 + i * .05, 92 + i * .06, 40), 18))
    return im
def palm():
    im = tile(); d = ImageDraw.Draw(im)
    d.line([(S / 2, S), (S / 2, 20)], fill=(128, 118, 66, 255), width=11)
    for i in range(78):
        t = i / 78; y = S * (.97 - .93 * t); l = S * .47 * math.sin(math.pi * (.12 + .82 * t)) ** .6
        for s in (-1, 1):
            a = -math.pi / 2 + s * (1.15 - .55 * t) + R.uniform(-.07, .07); leaf(d, S / 2, y, a, l * R.uniform(.88, 1.04), 8, col((78, 102, 50), 16))
    return im
def grass():
    im = tile(); d = ImageDraw.Draw(im)
    for i in range(170):
        x = S / 2 + R.gauss(0, S * .13); a = (x - S / 2) / S * 2.2 + R.uniform(-.28, .28); l = S * R.uniform(.35, .92); w = R.uniform(5, 10)
        p = [(x + math.sin(a) * l * t + math.sin(a) * l * .25 * t * t, S - math.cos(a) * l * t * (1 - .12 * t)) for t in (0, .35, .7, 1)]
        d.line(p, fill=col((168, 146, 88), 30), width=int(w), joint="curve")
    return im
def shrub():
    im = tile(); d = ImageDraw.Draw(im)
    for b in range(46):
        a = -math.pi / 2 + R.uniform(-1.25, 1.25); L = S * R.uniform(.4, .86); x1, y1 = S / 2 + math.cos(a) * L * .62, S * .98 + math.sin(a) * L
        d.line([(S / 2, S * .98), (x1, y1)], fill=(104, 90, 72, 255), width=8)
        for i in range(17): leaf(d, x1, y1, R.uniform(0, 6.3), R.uniform(36, 70), 6, col((112, 128, 82), 24))
    return im
def banana():
    im = tile(); d = ImageDraw.Draw(im); leaf(d, S / 2, S, -math.pi / 2, S * .97, S * .17, (92, 128, 50, 255))
    for i in range(46):
        y = S * (.94 - i * .0185)
        for s in (-1, 1): d.line([(S / 2, y), (S / 2 + s * S * .2, y - 70)], fill=(74, 108, 40, 255) if i % 2 else (106, 140, 60, 255), width=5)
    for i in range(14):
        y = S * R.uniform(.15, .85); s = R.choice((-1, 1)); d.polygon([(S / 2 + s * S * .25, y - 30), (S / 2 + s * S * .25, y), (S / 2 + s * 30, y + 20)], fill=(0, 0, 0, 0))
    d.line([(S / 2, S), (S / 2, 30)], fill=(150, 160, 90, 255), width=12); return im
def drago():
    im = tile(); d = ImageDraw.Draw(im)
    for i in range(150):
        a = R.uniform(0, 6.3); leaf(d, S / 2 + R.gauss(0, 20), S / 2 + R.gauss(0, 20), a, S * R.uniform(.28, .47), 9, col((92, 116, 96), 20))
    return im
def flowers():
    im = tile(); d = ImageDraw.Draw(im)
    for i in range(430):
        r = S * .44 * math.sqrt(R.random()); a = R.uniform(0, 6.3); x, y = S / 2 + math.cos(a) * r, S / 2 + math.sin(a) * r
        leaf(d, x, y, R.uniform(0, 6.3), R.uniform(38, 62), 15, col((178, 40, 104) if i % 4 else (72, 100, 50), 26))
    return im
def bark(c, v):
    n = np.random.default_rng(int(v)).normal(size=(S, S)); a = Image.fromarray(np.uint8(np.clip(n * 60 + 128, 0, 255))).resize((S, S // 6)).resize((S, S)).filter(ImageFilter.GaussianBlur(5))
    b = (np.asarray(a).astype(float) - 128) / 128; b /= b.std() * 4
    o = np.dstack([np.clip(k * (1 + b), 0, 255) for k in c] + [np.full((S, S), 255.)]); return Image.fromarray(o.astype(np.uint8), "RGBA")
T = [pine(), broad(), palm(), grass(), shrub(), banana(), drago(), flowers(), bark((112, 80, 58), 1), bark((134, 112, 86), 2), bark((92, 112, 76), 3), bark((120, 100, 86), 4)]
A = Image.new("RGBA", (1024, 1024))
for i, im in enumerate(T):
    s = im.resize((256, 256), Image.LANCZOS); a = np.asarray(s).astype(float); al = a[..., 3:] / 255
    # Bladkleur onder de randen doortrekken, anders krijgen de mipmaps donkere randen.
    m = (a[..., :3] * al).sum((0, 1)) / al.sum(); f = np.where(al > .02, a[..., :3], m)
    A.paste(Image.fromarray(np.dstack([f, a[..., 3:]]).astype(np.uint8), "RGBA"), (i % 4 * 256, i // 4 * 256))
A.save("textures/foliage.png"); print("klaar")
