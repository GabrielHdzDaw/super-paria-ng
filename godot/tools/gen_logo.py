#!/usr/bin/env python3
"""Logo de SuperParia: letras propias dibujadas como polígonos y pasadas a
pixel art (sin suavizado, solo colores de la paleta).

La idea: PARIA lleva dentro una pareja, sus dos A, que son dos ases iguales.

Uso: python3 tools/gen_logo.py [carpeta_para_los_png_sueltos]
Escribe assets/art/logo/*.png (una pieza por letra, para animarlas) y icon.png.
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "art" / "logo"

PAL = {
    "ink": "#140b1f", "night": "#261236", "plum": "#43185a", "violet": "#6e2f8a",
    "orchid": "#a74fb0", "magenta": "#e0468f", "pink": "#ff86b0", "red": "#d9363e",
    "orange": "#f2853a", "gold": "#ffcc4d", "cream": "#fff3d9", "parchment": "#e8d3a8",
    "stone": "#8b8579", "stone_l": "#aaa395", "brown": "#7a4632", "teal": "#22b5a5",
    "mint": "#8af0c8", "cyan": "#6fd6ff", "blue": "#3d5ad6", "navy": "#1c2466",
    "maroon": "#8a1c3c", "dusk": "#3d2a52", "amber": "#c9762a", "sky": "#c4f0ff",
}


def rgba(name):
    h = PAL[name].lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


# --- letras: (ancho, contorno, huecos), en una caja de 60 de alto -------------
GLYPHS = {
    "P": (46, [(0, 0), (36, 0), (46, 9), (46, 33), (36, 42), (19, 42), (19, 60), (0, 60)],
          [[(19, 14), (28, 14), (28, 28), (19, 28)]]),
    "A": (50, [(15, 0), (35, 0), (50, 60), (32, 60), (29, 48), (21, 48), (18, 60), (0, 60)],
          [[(25, 15), (29, 34), (21, 34)]]),
    "R": (48, [(0, 0), (36, 0), (46, 9), (46, 30), (39, 37), (48, 60), (29, 60), (22, 42), (19, 42),
               (19, 60), (0, 60)],
          [[(19, 14), (28, 14), (28, 28), (19, 28)]]),
    "I": (20, [(0, 0), (20, 0), (20, 60), (0, 60)], []),
    "S": (44, [(9, 0), (44, 0), (44, 15), (18, 15), (18, 22), (35, 22), (44, 31), (44, 51), (35, 60),
               (0, 60), (0, 45), (26, 45), (26, 37), (9, 37), (0, 28), (0, 9)], []),
    "U": (46, [(0, 0), (18, 0), (18, 45), (28, 45), (28, 0), (46, 0), (46, 51), (37, 60), (9, 60), (0, 51)], []),
    "E": (40, [(0, 0), (40, 0), (40, 15), (18, 15), (18, 22), (35, 22), (35, 37), (18, 37), (18, 45),
               (40, 45), (40, 60), (0, 60)], []),
}


def mask(polys, holes, size, tf):
    im = Image.new("1", size)
    d = ImageDraw.Draw(im)
    for p in polys:
        d.polygon([tf(*q) for q in p], fill=1)
    for p in holes:
        d.polygon([tf(*q) for q in p], fill=0)
    return np.array(im, bool)


def shift(m, dx, dy):
    o = np.zeros_like(m)
    h, w = m.shape
    o[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] = \
        m[max(0, -dy):h + min(0, -dy), max(0, -dx):w + min(0, -dx)]
    return o


def grow(m, r):
    o = m.copy()
    for dx in range(-r, r + 1):
        for dy in range(-r, r + 1):
            if (dx, dy) != (0, 0) and abs(dx) + abs(dy) <= r + r // 2:
                o |= shift(m, dx, dy)
    return o


class Layer:
    """Lienzo RGBA que se pinta con máscaras."""

    def __init__(self, w, h):
        self.a = np.zeros((h, w, 4), np.uint8)
        self.size = (w, h)

    def fill(self, m, col):
        self.a[m] = rgba(col)

    def under(self, m, col):
        self.fill(m & (self.a[..., 3] == 0), col)

    @property
    def solid(self):
        return self.a[..., 3] > 0

    def image(self):
        return Image.fromarray(self.a)


def bands(layer, m, cols, y0, y1):
    """Degradado vertical por bandas, con una fila tramada entre cada dos."""
    yy, xx = np.mgrid[0:m.shape[0], 0:m.shape[1]]
    f = np.clip((yy - y0) / max(1, y1 - y0), 0, 0.999) * len(cols)
    i = f.astype(int)
    step = len(cols) / max(1, y1 - y0)
    edge = ((f - i) < 2 * step) & (i > 0) & ((xx + yy) % 2 == 0)
    i = np.where(edge, i - 1, i)
    for k, c in enumerate(cols):
        layer.fill(m & (i == k), c)


def block(layer, m, cols, light, dark, side, depth, y0, y1, bevel=2, rim="ink", rim_w=2):
    """Letra con volumen: cara degradada, bisel, canto hacia abajo y contorno."""
    bands(layer, m, cols, y0, y1)
    layer.fill(m & ~shift(m, 0, -bevel), dark)
    layer.fill(m & ~shift(m, -1, 0), dark)
    layer.fill(m & ~shift(m, 0, bevel), light)
    layer.fill(m & ~shift(m, 1, 0), light)
    ext = np.zeros_like(m)
    for k in range(1, depth + 1):
        ext |= shift(m, 0, k)
    lip = ext & ~m & ~shift(ext, 0, -2)
    layer.under(ext & ~lip, side[0])
    layer.under(lip, side[1])
    body = m | ext
    if rim_w:
        layer.under(grow(body, rim_w), rim)
    return body


def xform(x, y, sx=1.0, sy=1.0, rot=0.0, cx=0.0, cy=0.0, skew=0.0):
    """Escala, inclina, gira alrededor de (cx, cy) y lleva a (x, y)."""
    c, s = math.cos(rot), math.sin(rot)

    def f(px, py):
        px, py = (px - cx) * sx, (py - cy) * sy
        px -= py * skew
        return round(x + px * c - py * s), round(y + px * s + py * c)
    return f


def heart(s):
    """Corazón de unos 2*s de ancho centrado en (0, 0)."""
    return [(0, s), (-s, 0), (-s, -s * .55), (-s * .6, -s), (-s * .25, -s), (0, -s * .6),
            (s * .25, -s), (s * .6, -s), (s, -s * .55), (s, 0)]


def spade(s):
    return [(0, -s), (s, s * .1), (s, s * .55), (s * .65, s * .8), (s * .2, s * .6), (s * .45, s * 1.15),
            (-s * .45, s * 1.15), (-s * .2, s * .6), (-s * .65, s * .8), (-s, s * .55), (-s, s * .1)]


# --- propuesta 1: pareja de ases ----------------------------------------------
CARD_W, CARD_H = 60, 82


def ace(size, cx, cy, rot, scale=1.0, face=True):
    """Una carta inclinada cuya figura es la propia letra A con un corazón."""
    la = Layer(*size)
    w, h, k = CARD_W, CARD_H, 4
    f = xform(cx, cy, scale, scale, rot, w / 2, h / 2)
    rect = [(k, 0), (w - k, 0), (w, k), (w, h - k), (w - k, h), (k, h), (0, h - k), (0, k)]
    m = mask([rect], [], size, f)
    if face:
        la.fill(m, "cream")
        la.fill(m & ~shift(m, 0, -3), "parchment")
        gw, outer, _ = GLYPHS["A"]
        ox, oy, s = (w - gw * .86) / 2, 13, .86
        put = lambda p: [(ox + x * s, oy + y * s) for x, y in p]
        glyph = mask([put(outer)], [], size, f)
        pip = mask([[(w / 2 + x, oy + 25 + y) for x, y in heart(7)]], [], size, f)
        la.fill(shift(glyph, 0, 2) & m, "maroon")
        la.fill(glyph, "red")
        la.fill(glyph & ~shift(glyph, 0, 2), "pink")
        la.fill(pip, "cream")
        for px, py in ((8, 8), (w - 8, h - 9)):
            la.fill(mask([[(px + x, py + y) for x, y in heart(3)]], [], size, f), "red")
    else:
        la.fill(m, "magenta")
        inner = [(5, 5), (w - 5, 5), (w - 5, h - 5), (5, h - 5)]
        core = [(7, 7), (w - 7, 7), (w - 7, h - 7), (7, h - 7)]
        la.fill(mask([inner], [], size, f), "gold")
        la.fill(mask([core], [], size, f), "plum")
        for r, c in ((19, "magenta"), (13, "gold"), (7, "cream")):
            la.fill(mask([[(w / 2, h / 2 - r * 1.25), (w / 2 + r, h / 2), (w / 2, h / 2 + r * 1.25),
                           (w / 2 - r, h / 2)]], [], size, f), c)
    ext = m.copy()
    for d in range(1, 5):
        ext |= shift(m, 0, d)
    la.under(ext, "amber" if face else "maroon")
    la.under(grow(ext, 2), "ink")
    return la


# (letra, x del centro, giro) sobre un lienzo de 640x144, el del menú
PAIR_SIZE = (640, 144)
PAIR = [("P", 203, 0.0), ("A", 265, -0.10), ("R", 331, 0.0), ("I", 373, 0.0), ("A", 422, 0.10)]
PAIR_Y = 82


def big_letter(size, ch, cx, cy, sy=1.12):
    la = Layer(*size)
    w, outer, holes = GLYPHS[ch]
    f = xform(cx, cy, 1.0, sy, 0, w / 2, 30)
    m = mask([outer], holes, size, f)
    block(la, m, ["gold", "gold", "orange"], "cream", "amber", ("magenta", "maroon"), 7, cy - 34, cy + 34)
    return la


def small_word(size, word, cx, cy, sc=.5, gap=5):
    """SUPER: una letra por capa."""
    widths = [GLYPHS[c][0] * sc for c in word]
    x = cx - (sum(widths) + gap * (len(word) - 1)) / 2
    out = []
    for c, w in zip(word, widths):
        la = Layer(*size)
        m = mask([GLYPHS[c][1]], GLYPHS[c][2], size, xform(round(x), cy, sc, sc, 0, 0, 30))
        block(la, m, ["sky", "cyan"], "cream", "blue", ("blue", "navy"), 4, cy - 15, cy + 15, bevel=1)
        out.append((c, la))
        x += w + gap
    return out


def pair_layers():
    size = PAIR_SIZE
    big = []
    for ch, x, rot in PAIR:
        big.append((ch, ace(size, x, PAIR_Y, rot) if ch == "A" else big_letter(size, ch, x, PAIR_Y)))
    return small_word(size, "SUPER", 318, 20), big


def flat(layers, size):
    im = Image.new("RGBA", size)
    for la in layers:
        im.alpha_composite(la.image())
    return im


def logo_pair():
    small, big = pair_layers()
    letters = [l for c, l in big if c != "A"]
    aces = [l for c, l in big if c == "A"]
    return flat(letters + aces + [l for _, l in small], PAIR_SIZE)


# --- propuesta 2: neón y piedra (el logo web original, en pixel art) -----------
def logo_stone():
    size = PAIR_SIZE
    rng = np.random.default_rng(7)
    layers = []
    x = 174
    for n, ch in enumerate("PARIA"):
        w, outer, holes = GLYPHS[ch]
        la = Layer(*size)
        jy = [0, 2, -1, 2, 0][n]
        f = xform(x, 82 + jy, 1.12, 1.08, [-.03, .02, 0, .02, .04][n], 0, 30)
        m = mask([outer], holes, size, f)
        block(la, m, ["parchment", "stone_l", "stone"], "cream", "dusk", ("dusk", "night"), 9, 48, 116)
        inner = m & shift(m, 3, 0) & shift(m, -3, 0) & shift(m, 0, 3) & shift(m, 0, -3)
        ys, xs = np.nonzero(m & ~shift(m, 1, 0) | m & ~shift(m, 0, -1))
        for k in rng.choice(len(ys), 5, replace=False):      # grietas
            cy, cx = int(ys[k]), int(xs[k])
            dx, dy = (1 if cx < x + w / 2 else -1), (1 if cy < 82 else -1)
            for _ in range(rng.integers(8, 16)):
                if 0 <= cy < size[1] and m[cy, cx]:
                    la.a[cy, cx] = rgba("dusk")
                    if inner[cy, cx] and inner[cy, cx + 1]:
                        la.a[cy, cx + 1] = rgba("parchment")
                if rng.random() < .6:
                    cx += dx
                if rng.random() < .75:
                    cy += dy
        top = m & ~shift(m, 0, 1)                             # musgo
        for cx in range(size[0]):
            if math.sin(cx * .23 + n) + math.sin(cx * .11) > .55:
                for cy in np.nonzero(top[:, cx])[0]:
                    d = int(rng.integers(3, 7))
                    la.fill(np.logical_and(m, _box(size, cx, cy, d)), "teal")
                    la.fill(np.logical_and(m, _box(size, cx, cy, 2)), "mint")
        layers.append(la)
        x += round(w * 1.12) + 6
    cx = 320
    out = [_glow(size, small_mask(size, cx, 24, .56, 5))]
    m = small_mask(size, cx, 24, .56, 5)
    neon = Layer(*size)
    block(neon, m, ["cyan", "sky", "magenta", "orange", "gold"], "cream", "violet", ("violet", "plum"), 4, 8, 42, bevel=1)
    return flat(layers + out + [neon], size)


def _box(size, x, y, d):
    m = np.zeros((size[1], size[0]), bool)
    m[y:y + d, x] = True
    return m


def _glow(size, m):
    la = Layer(*size)
    la.fill(grow(grow(m | shift(m, 0, 4), 3), 2), "cyan")
    la.fill(grow(m | shift(m, 0, 4), 3), "ink")
    return la


def small_mask(size, cx, cy, sc, gap):
    widths = [GLYPHS[c][0] * sc for c in "SUPER"]
    x = cx - (sum(widths) + gap * 4) / 2
    m = np.zeros((size[1], size[0]), bool)
    for c, w in zip("SUPER", widths):
        m |= mask([GLYPHS[c][1]], GLYPHS[c][2], size, xform(round(x), cy, sc, sc, 0, 0, 30))
        x += w + gap
    return m


# --- propuesta 3: pegatina callejera -------------------------------------------
def logo_sticker():
    size = PAIR_SIZE
    rot, skew = -.07, .16
    m = np.zeros((size[1], size[0]), bool)
    pips, counters = m.copy(), m.copy()
    x = -140
    for n, ch in enumerate("PARIA"):
        w, outer, holes = GLYPHS[ch]
        sy = [1.28, 1.05, 1.12, 1.05, 1.28][n]
        f0 = xform(0, 0, 1.12, sy, 0, 0, 60, skew)
        g = xform(324, 116, 1, 1, rot)
        f = lambda px, py, x=x, f0=f0: g(f0(px, py)[0] + x, f0(px, py)[1])
        if ch == "A":
            m |= mask([outer], [], size, f) & ~grow(m, 2)
            pips |= mask([[(25 + a, 28 + b * .95) for a, b in spade(8)]], [], size, f)
        else:
            m |= mask([outer], holes, size, f) & ~grow(m, 2)
            if holes:
                counters |= mask(holes, [], size, f)
        x += round(w * 1.12) + 3
    s = np.zeros_like(m)
    x = -112
    for ch in "SUPER":
        w, outer, holes = GLYPHS[ch]
        f0 = xform(0, 0, .5, .5, 0, 0, 60, skew)
        g = xform(324, 38, 1, 1, rot)
        s |= mask([outer], holes, size, lambda px, py, x=x: g(f0(px, py)[0] + x, f0(px, py)[1]))
        x += round(w * .5) + 5
    la = Layer(*size)
    b1 = block(la, m, ["pink", "magenta", "magenta", "violet"], "cream", "plum", ("plum", "night"), 5, 44, 122, rim_w=2)
    la.fill(pips, "gold")
    la.under(counters, "ink")
    lb = Layer(*size)
    b2 = block(lb, s, ["gold", "gold"], "cream", "amber", ("maroon", "ink"), 3, 18, 44, bevel=1, rim_w=2)
    back = Layer(*size)
    edge = grow(grow(grow(b1 | b2, 2), 2), 2)
    back.fill(grow(shift(edge, 0, 3) | edge, 1), "ink")
    back.fill(edge, "cream")
    back.fill(grow(grow(b1 | b2, 2), 1), "ink")
    return flat([back, la, lb], size)


# --- icono ----------------------------------------------------------------------
def icon():
    """La pareja de ases sobre fondo de dorso de carta."""
    s = (128, 128)
    bg = Layer(*s)
    bg.a[:] = rgba("plum")
    yy, xx = np.mgrid[0:128, 0:128]
    bg.fill(((xx + yy) % 16 < 2) | ((xx - yy) % 16 < 2), "violet")
    im = bg.image()
    im.alpha_composite(ace(s, 43, 60, -.2, 1.06).image())
    im.alpha_composite(ace(s, 82, 65, .12, 1.12).image())
    return im


def save_pieces():
    """Cada letra recortada a su caja; las posiciones que imprime van en PIECES (logos.gd)."""
    OUT.mkdir(parents=True, exist_ok=True)
    small, big = pair_layers()
    rows = []
    for i, (ch, la) in enumerate(small + big):
        im = la.image()
        box = im.getbbox()
        name = f"{i}_{ch.lower()}"
        im.crop(box).save(OUT / f"{name}.png")
        rows.append((name, ch, box))
    for n, (ch, x, rot) in enumerate(PAIR):
        if ch == "A":
            im = ace(PAIR_SIZE, x, PAIR_Y, rot, face=False).image()
            im.crop(im.getbbox()).save(OUT / f"{5 + n}_back.png")
    return rows


if __name__ == "__main__":
    for r in save_pieces():
        print(r)
    icon().save(ROOT / "icon.png")
    if len(sys.argv) > 1:
        d = Path(sys.argv[1])
        d.mkdir(parents=True, exist_ok=True)
        for name, fn in (("1_pareja_de_ases", logo_pair), ("2_neon_y_piedra", logo_stone),
                         ("3_pegatina", logo_sticker)):
            im = fn()
            im = im.crop(im.getbbox())
            im.resize((im.width * 4, im.height * 4), Image.NEAREST).save(d / f"{name}.png")
