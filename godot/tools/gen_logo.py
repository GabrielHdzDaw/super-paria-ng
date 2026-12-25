#!/usr/bin/env python3
"""Logos de SuperParia: letras propias dibujadas como polígonos y pasadas a
pixel art (sin suavizado, solo colores de la paleta).

Hay varios diseños (DESIGNS); el juego enseña uno al azar en cada arranque y la
pegatina es el principal: es la que lleva el icono. Para añadir otro basta con
una función que devuelva sus piezas y una línea en DESIGNS.

Uso: python3 tools/gen_logo.py [carpeta_para_una_hoja_con_todos]
Escribe assets/art/logo/<diseño>/ (una tira por letra, para animarlas, title.png
y big.png, el logo entero con 2 y 4 veces más detalle para la pantalla de título),
src/ui/logo_data.gd e icon.png.
"""
import math
import shutil
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "art" / "logo"
W, H = 640, 144   # lienzo del logo en el menú
FIT = (176, 0, 465, 138)  # todos los diseños caben en este hueco: el menú cuenta con él
BIG = 4           # detalle extra de big.png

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



# --- máscaras (matrices de booleanos) -------------------------------------------
def mask(polys, holes, size, tf=lambda x, y: (x, y)):
    im = Image.new("1", size)
    d = ImageDraw.Draw(im)
    for p in polys:
        d.polygon([tuple(map(round, tf(*q))) for q in p], fill=1)
    for p in holes:
        d.polygon([tuple(map(round, tf(*q))) for q in p], fill=0)
    return np.array(im, bool)


def shift(m, dx, dy):
    o = np.zeros_like(m)
    h, w = m.shape
    o[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] = \
        m[max(0, -dy):h + min(0, -dy), max(0, -dx):w + min(0, -dx)]
    return o


def grow(m, r):
    """Engorda la máscara r píxeles, con las esquinas recortadas."""
    if r <= 0 or not m.any():
        return m.copy()
    ys, xs = np.nonzero(m.any(1))[0], np.nonzero(m.any(0))[0]
    y0, y1 = max(0, ys[0] - r), min(m.shape[0], ys[-1] + r + 1)
    x0, x1 = max(0, xs[0] - r), min(m.shape[1], xs[-1] + r + 1)
    c = m[y0:y1, x0:x1]
    o = c.copy()
    for dy in range(-r, r + 1):
        reach = min(r, r + r // 2 - abs(dy))
        row = c.copy()
        for dx in range(1, reach + 1):
            row |= shift(c, dx, 0) | shift(c, -dx, 0)
        o |= shift(row, 0, dy)
    out = m.copy()
    out[y0:y1, x0:x1] = o
    return out


def shrink(m, r):
    return ~grow(~m, r)


def soften(m, r):
    """Redondea las esquinas."""
    im = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))
    return np.array(im) > 127


def poly(points, u):
    return mask([points], [], (W * u, H * u), lambda x, y: (x * u, y * u))


def disc(cx, cy, r, u):
    yy, xx = np.mgrid[0:H * u, 0:W * u]
    return (xx - cx * u) ** 2 + (yy - cy * u) ** 2 <= (r * u) ** 2


def box(x0, y0, x1, y1, u, cut=0):
    return poly([(x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1 - cut), (x1 - cut, y1),
                 (x0 + cut, y1), (x0, y1 - cut), (x0, y0 + cut)], u)


class Layer:
    """Lienzo RGBA que se pinta con máscaras."""

    def __init__(self, u):
        self.a = np.zeros((H * u, W * u, 4), np.uint8)

    def fill(self, m, col):
        self.a[m] = rgba(col)
        return self

    def under(self, m, col):
        return self.fill(m & (self.a[..., 3] == 0), col)

    def image(self):
        return Image.fromarray(self.a)


def bands(la, m, cols, u):
    """Degradado vertical por bandas, con unas filas tramadas entre cada dos."""
    ys = np.nonzero(m.any(1))[0]
    y0, y1 = ys[0], ys[-1] + 1
    yy, xx = np.mgrid[0:m.shape[0], 0:m.shape[1]]
    f = np.clip((yy - y0) / (y1 - y0), 0, 0.999) * len(cols)
    i = f.astype(int)
    edge = ((f - i) < 2 * u * len(cols) / (y1 - y0)) & (i > 0) & ((xx + yy) % 2 == 0)
    i = np.where(edge, i - 1, i)
    for k, c in enumerate(cols):
        la.fill(m & (i == k), c)


def block(la, m, u, cols, light, dark, side, depth, bevel=2):
    """Letra con volumen: cara degradada, bisel y canto hacia abajo."""
    if cols:
        bands(la, m, cols, u)
    la.fill(m & ~shift(m, 0, -bevel * u), dark)
    la.fill(m & ~shift(m, -u, 0), dark)
    la.fill(m & ~shift(m, 0, bevel * u), light)
    la.fill(m & ~shift(m, u, 0), light)
    ext = np.zeros_like(m)
    for k in range(1, depth * u + 1):
        ext |= shift(m, 0, k)
    lip = ext & ~m & ~shift(ext, 0, -2 * u)
    la.under(ext & ~lip, side[0])
    la.under(lip, side[1])
    return m | ext


# --- colocación -----------------------------------------------------------------
class Spot:
    """Una letra ya colocada: `f` lleva sus coordenadas al lienzo."""

    def __init__(self, ch, f, u, x):
        self.ch, self.f, self.u, self.x = ch, f, u, x
        self.w, self.outer, self.holes = GLYPHS[ch]

    def mask(self, holes=True):
        return self.poly([self.outer], self.holes if holes else [])

    def poly(self, polys, holes=()):
        return mask(polys, holes, (W * self.u, H * self.u), self.f)


def place(word, cx, base, sx, sy, gap, u, rot=0.0, skew=0.0, each=lambda n: {}):
    """Reparte la palabra centrada en cx sobre la línea `base`. `each(n)` puede
    dar dy, rot y sy propios de cada letra."""
    widths = [GLYPHS[c][0] * sx for c in word]
    x = -(sum(widths) + gap * (len(word) - 1)) / 2
    out = []
    for n, (ch, w) in enumerate(zip(word, widths)):
        e = each(n)
        lx, ly, lr, ky = x + w / 2, e.get("dy", 0), e.get("rot", 0), sy * e.get("sy", 1)

        def f(px, py, gw=GLYPHS[ch][0], lx=lx, ly=ly, lr=lr, ky=ky):
            a, b = (px - gw / 2) * sx, (py - 60) * ky
            a -= b * skew
            a, b = a * math.cos(lr) - b * math.sin(lr) + lx, a * math.sin(lr) + b * math.cos(lr) + ly
            return ((a * math.cos(rot) - b * math.sin(rot) + cx) * u,
                    (a * math.sin(rot) + b * math.cos(rot) + base) * u)
        out.append(Spot(ch, f, u, cx + lx))
        x += w + gap
    return out


def heart(s, x=0.0, y=0.0):
    return [(x + a * s, y + b * s) for a, b in (
        (0, 1), (-1, 0), (-1, -.55), (-.6, -1), (-.25, -1), (0, -.6), (.25, -1), (.6, -1), (1, -.55), (1, 0))]


def spade(s, x=0.0, y=0.0):
    return [(x + a * s, y + b * s) for a, b in (
        (0, -1), (1, .1), (1, .55), (.65, .8), (.2, .6), (.45, 1.15), (-.45, 1.15), (-.2, .6),
        (-.65, .8), (-1, .55), (-1, .1))]


# --- piezas ---------------------------------------------------------------------
class Piece:
    """Lo que se mueve por separado. Sus fotogramas se dibujan por capas entre
    todas las piezas: contorno exterior y borde de todas, y luego contorno
    interior y letra de PARIA y, encima, los de SUPER. Así los bordes se funden
    aunque cada letra se mueva por su cuenta. `solo` lo aplana en uno."""

    def __init__(self, ch, group, la, body, u, ink=2, border=None, edge=1, drop=0, ink_col="ink",
                 edge_col="ink", solo=False, back=None):
        self.ch, self.group, self.back = ch, group, back
        k = grow(body, ink * u)
        frames = []
        if border:
            b = k
            for r in range(border[1] // 2):
                b = grow(b, 2 * u)
            frames = [Layer(u).fill(grow(b | shift(b, 0, drop * u), edge * u), edge_col),
                      Layer(u).fill(b, border[0])]
        frames.append(Layer(u).fill(k, ink_col))
        frames.append(la)
        self.frames = [f.image() for f in frames]
        if solo or group == "back":
            self.frames = [flat(self.frames)]


def flat(ims):
    out = Image.new("RGBA", ims[0].size)
    for im in ims:
        out.alpha_composite(im)
    return out


def compose(pieces):
    """El mismo orden de dibujo que LogoBase._draw."""
    ims = [p.frames[0] for p in pieces if p.group == "back"]
    for k in range(2):
        ims += [p.frames[k] for p in pieces if p.group != "back" and len(p.frames) == 4]
    for g in ("big", "small"):
        for k in range(2):
            ims += [p.frames[k - 2] for p in pieces if p.group == g and (len(p.frames) > 1)]
        ims += [p.frames[0] for p in pieces if p.group == g and len(p.frames) == 1]
    return flat(ims)


def simple(spots, group, u, style, bevel=2, depth=5, **kw):
    """Letras con volumen sin más adornos. style: colores, luz, sombra, canto."""
    out = []
    for s in spots:
        la, m = Layer(u), s.mask()
        body = block(la, m, u, *style, depth, bevel)
        out.append(Piece(s.ch, group, la, body, u, **kw))
    return out


# --- diseños --------------------------------------------------------------------
def d_sticker(u):
    """Pegatina: inclinada, con borde crema y una pica en cada A."""
    kw = dict(border=("cream", 4), drop=3)
    small = simple(place("SUPER", 303, 41, .5, .5, 5, u, -.07, .16), "small", u,
                   (["gold"], "cream", "amber", ("maroon", "ink")), 1, 3, **kw)
    big, taken = [], np.zeros((H * u, W * u), bool)
    tall = [1.2, 1, 1.06, 1, 1.2]
    for s in place("PARIA", 316, 112, 1.12, 1, 3, u, -.07, .16, lambda n: {"sy": tall[n]}):
        la = Layer(u)
        m = s.mask(s.ch != "A") & ~grow(taken, 2 * u)
        taken |= m
        body = block(la, m, u, ["pink", "magenta", "magenta", "violet"], "cream", "plum", ("plum", "night"), 5)
        if s.ch == "A":
            la.fill(s.poly([spade(8, 25, 28)]), "gold")
        elif s.holes:
            hole = s.poly(s.holes)
            la.under(hole, "ink")
            body |= hole
        big.append(Piece(s.ch, "big", la, body, u, **kw))
    return small + big


def card_piece(ch, group, cx, cy, w, h, rot, u, art, back_cols=("magenta", "plum")):
    """Una carta inclinada con su reverso. `art(la, m, poly)` dibuja la cara en
    coordenadas de carta (origen en el centro)."""
    c, s = math.cos(rot), math.sin(rot)

    def f(x, y):
        return (x * c - y * s + cx) * u, (x * s + y * c + cy) * u

    def pl(*ps):
        return mask(ps, [], (W * u, H * u), f)

    a, b, k = w / 2, h / 2, max(2, w // 15)

    def rect(i, k=0):
        p, q = a - i, b - i
        return [(-p + k, -q), (p - k, -q), (p, -q + k), (p, q - k), (p - k, q), (-p + k, q), (-p, q - k), (-p, -q + k)]

    m = pl(rect(0, k))
    out = []
    for face in (True, False):
        la = Layer(u)
        if face:
            la.fill(m, "cream")
            la.fill(m & ~shift(m, 0, -3 * u), "parchment")
            art(la, m, pl)
        else:
            la.fill(m, back_cols[0])
            la.fill(pl(rect(w * .08)), "gold")
            la.fill(pl(rect(w * .08 + 2)), back_cols[1])
            for r, col in ((.32, back_cols[0]), (.22, "gold"), (.12, "cream")):
                r *= w
                la.fill(pl([(0, -r * 1.25), (r, 0), (0, r * 1.25), (-r, 0)]), col)
        ext = m.copy()
        for d in range(1, 4 * u + 1):
            ext |= shift(m, 0, d)
        la.under(ext, "amber" if face else "maroon")
        out.append(Piece(ch, group, la, ext, u, solo=True))
    out[0].back = out[1].frames[0]
    return out[0]


def card_glyph(ch, col, dark, light, s, dy, pip=None):
    gw, outer, holes = GLYPHS[ch]

    def art(la, m, pl):
        put = lambda p: [((x - gw / 2) * s, (y - 30) * s + dy) for x, y in p]
        g = pl(put(outer))
        cut = pl(*[put(h) for h in holes]) if holes and not pip else np.zeros_like(g)
        g &= ~cut
        u = m.shape[0] // H
        la.fill(shift(g, 0, 2 * u) & m, dark)
        la.fill(g, col)
        la.fill(g & ~shift(g, 0, 2 * u), light)
        if pip:
            pip(la, pl)
    return art


def d_aces(u):
    """Pareja de ases: las dos A de PARIA son dos cartas iguales."""
    def pips(la, pl):
        la.fill(pl(heart(7, 0, -3)), "cream")
        la.fill(pl(heart(3, -22, -33), heart(3, 22, 32)), "red")
    small = simple(place("SUPER", 318, 35, .5, .5, 5, u), "small", u,
                   (["sky", "cyan"], "cream", "blue", ("blue", "navy")), 1, 4)
    big = []
    for ch, x, rot in (("P", 203, 0), ("A", 265, -.10), ("R", 331, 0), ("I", 373, 0), ("A", 422, .10)):
        if ch == "A":
            big.append(card_piece(ch, "big", x, 84, 60, 82, rot, u,
                                  card_glyph("A", "red", "maroon", "pink", .86, -3, pips)))
        else:
            big += simple(place(ch, x, 118, 1, 1.12, 0, u), "big", u,
                          (["gold", "gold", "orange"], "cream", "amber", ("magenta", "maroon")), 2, 7)
    return small + big


def d_hand(u):
    """Mano de cartas: cada letra en la suya, abiertas en abanico."""
    out = []
    for n, ch in enumerate("SUPER"):
        d = n - 2
        out.append(card_piece(ch, "small", 320 + d * 31, 23 + d * d * 1.2, 30, 40, d * .05, u,
                              card_glyph(ch, "ink", "stone_l", "dusk", .5, 0), ("blue", "navy")))
    for n, ch in enumerate("PARIA"):
        d = n - 2
        out.append(card_piece(ch, "big", 320 + d * 51, 80 + d * d * 2.2, 56, 74, d * .10, u,
                              card_glyph(ch, "red", "maroon", "pink", .95, 0)))
    return out


def d_stone(u):
    """Neón y piedra: el logo de la primera versión web, en pixel art."""
    small = simple(place("SUPER", 320, 42, .56, .56, 5, u), "small", u,
                   (["cyan", "sky", "magenta", "orange", "gold"], "cream", "violet", ("violet", "plum")), 1, 4,
                   border=("cyan", 2), edge=0)
    big = []
    tilts = [-.03, .02, 0, .02, .04]
    for n, s in enumerate(place("PARIA", 320, 117, 1.12, 1.08, 6, u,
                                each=lambda n: {"rot": tilts[n], "dy": [0, 2, -1, 2, 0][n]})):
        la, m = Layer(u), s.mask()
        rng = np.random.default_rng(20 + n)
        body = block(la, m, u, ["parchment", "stone_l", "stone"], "cream", "dusk", ("dusk", "night"), 9)
        pts = s.outer + s.outer[:1]
        for _ in range(6):                                   # grietas desde el borde
            i, t = rng.integers(len(s.outer)), rng.random()
            x, y = (pts[i][k] + (pts[i + 1][k] - pts[i][k]) * t for k in (0, 1))
            ang = math.atan2(30 - y, s.w / 2 - x)
            line = [(x, y)]
            for _ in range(4):
                a = ang + rng.uniform(-.9, .9)
                line.append((line[-1][0] + math.cos(a) * 4, line[-1][1] + math.sin(a) * 4))
            im = Image.new("1", (W * u, H * u))
            ImageDraw.Draw(im).line([s.f(*p) for p in line], fill=1, width=u)
            c = np.array(im, bool) & m
            la.fill(shift(c, u, 0) & m, "parchment").fill(c, "dusk")
        top = m & ~shift(m, 0, 1)                             # musgo que cuelga
        xs = np.arange(W * u) / u
        drop = np.sin(xs * .23 + n) + np.sin(xs * .11)
        for x in np.nonzero((drop > .5) & top.any(0))[0]:
            for y in np.nonzero(top[:, x])[0]:
                d = int((3 + 3 * abs(math.sin(x // u * 1.7))) * u)
                for k in range(d):
                    if y + k < H * u and m[y + k, x]:
                        la.a[y + k, x] = rgba("mint" if k < 2 * u else "teal")
        big.append(Piece(s.ch, "big", la, body, u))
    return small + big


def d_comic(u):
    """Viñeta: letras que saltan sobre un estallido con trama de puntos."""
    rng = np.random.default_rng(4)
    star = []
    for k in range(32):
        a = k / 32 * math.tau
        r = (1.0 if k % 2 == 0 else .74) * rng.uniform(.92, 1.0)
        star.append((320 + math.cos(a) * 142 * r, 68 + math.sin(a) * 68 * r))
    la, m = Layer(u), poly(star, u)
    la.fill(m, "red")
    yy, xx = np.mgrid[0:H * u, 0:W * u] / u
    dots = ((xx + (yy // 6 % 2) * 3) % 6 - 3) ** 2 + (yy % 6 - 3) ** 2
    size = np.clip((yy - 30) / 100, 0, 1) * 2.6
    la.fill(m & (dots < size ** 2), "orange")
    la.fill(m & ~shrink(m, 2 * u), "gold")
    back = Piece("", "back", la, m, u, ink=2)
    hop = lambda n: {"rot": [-.10, .06, -.05, .05, .10][n], "dy": [2, -3, 1, -3, 2][n], "sy": [1, 1.1, 1, 1.1, 1][n]}
    small = simple(place("SUPER", 314, 43, .5, .5, 4, u, -.05, each=hop), "small", u,
                   (["cream"], "cream", "parchment", ("ink", "ink")), 1, 4)
    big = simple(place("PARIA", 320, 113, .98, 1.04, 3, u, -.05, each=hop), "big", u,
                 (["gold", "gold", "orange"], "cream", "amber", ("ink", "ink")), 2, 7)
    return [back] + small + big


def bulbs(la, x0, y0, x1, y1, step, u):
    """Bombillas alternas a lo largo de un rectángulo."""
    pts = [(x, y) for y in (y0, y1) for x in np.arange(x0, x1 + 1, step)]
    pts += [(x, y) for x in (x0, x1) for y in np.arange(y0 + step, y1 - step / 2, step)]
    for k, (x, y) in enumerate(pts):
        la.fill(disc(x, y, 3.2, u), "amber")
        la.fill(disc(x, y, 2.4, u), "cream" if k % 2 else "gold")


def d_marquee(u):
    """Marquesina de casino, con su marco de bombillas."""
    la = Layer(u)
    m = box(179, 4, 461, 133, u, 8)
    la.fill(m, "red")
    la.fill(m & ~shift(m, 0, u * 2), "pink")
    la.fill(box(191, 16, 449, 121, u, 4), "ink")
    la.fill(box(193, 18, 447, 119, u, 4), "night")
    bulbs(la, 185, 10, 455, 127, 12.27, u)
    back = Piece("", "back", la, m, u)
    small = simple(place("SUPER", 320, 46, .42, .4, 9, u), "small", u,
                   (["cream"], "cream", "parchment", ("magenta", "maroon")), 1, 3)
    big = simple(place("PARIA", 320, 108, .97, .92, 5, u), "big", u,
                 (["cream", "gold", "gold", "orange"], "cream", "amber", ("maroon", "maroon")), 2, 5)
    return [back] + small + big


def d_ice(u):
    """Hielo: nieve encima y carámbanos debajo."""
    arc = lambda n: {"dy": abs(n - 2) ** 2 * 1.5, "rot": (n - 2) * .035}
    out = []
    for word, group, cx, base, sx, sy, gap, k in (("SUPER", "small", 320, 38, .5, .5, 5, .5),
                                                  ("PARIA", "big", 320, 106, 1.14, 1.06, 5, 1)):
        for n, s in enumerate(place(word, cx, base, sx, sy, gap, u, each=arc)):
            la, m = Layer(u), s.mask()
            body = block(la, m, u, ["sky", "cyan", "cyan", "blue"], "cream", "blue", ("navy", "navy"),
                         round(5 * k) + 1, 1 if k < 1 else 2)
            if group == "big":
                low = max(p[1] for p in s.outer)
                teeth = []
                xs = [x for x in range(4, int(s.w) - 2, 7)]
                for i, x in enumerate(xs):
                    y = low + 4
                    if s.poly([[(x - 1, 55), (x + 1, 55), (x + 1, 59), (x - 1, 59)]])[m].any():
                        teeth.append([(x - 3, y), (x + 3, y), (x, y + [9, 15, 6][(i + n) % 3])])
                t = s.poly(teeth) & ~body
                la.under(t, "sky")
                body |= t
            top = m & ~shift(m, 0, 1)
            for x in np.nonzero(top.any(0))[0]:
                y = np.nonzero(top[:, x])[0][0]
                d = int((4 + 2.5 * math.sin(x / u * .55 + n)) * u * k)
                la.a[y:y + d, x][m[y:y + d, x]] = rgba("cream")
            shine = s.poly([[(6, 34), (12, 28), (12, 33), (6, 39)]]) & m
            la.fill(shine, "cream")
            out.append(Piece(s.ch, group, la, body, u, ink_col="navy" if k == 1 else "navy"))
    return out


def d_fire(u):
    """Fuego: lenguas que salen de las letras."""
    out = []
    for word, group, cx, base, sx, sy, gap, k in (("SUPER", "small", 320, 41, .5, .46, 5, .45),
                                                  ("PARIA", "big", 320, 124, 1.14, 1.02, 5, 1)):
        for n, s in enumerate(place(word, cx, base, sx, sy, gap, u, 0, .06,
                                    each=lambda n: {"dy": -abs(n - 2) * 1.5})):
            la, m = Layer(u), s.mask()
            tongues = []
            top = [p for p in s.outer if p[1] == 0]
            x0, x1 = min(p[0] for p in top), max(p[0] for p in top)
            cnt = max(2, round((x1 - x0) / 9))
            for i in range(cnt):
                a = x0 + (x1 - x0) * i / cnt
                b = x0 + (x1 - x0) * (i + 1) / cnt
                h = [15, 9, 18, 11][(i * 3 + n) % 4]
                mid, lean = (a + b) / 2, [3, -2, 4][(i + n) % 3]
                tongues.append([(a, 4), (a + 1, -h * .35), (mid + lean, -h), (b, -h * .3), (b, 4)])
            t = s.poly(tongues)
            whole = soften(m | t, .5 * u) | m
            body = block(la, whole, u, ["gold", "gold", "orange", "red"], "cream", "maroon", ("maroon", "ink"),
                         round(6 * k), 1 if k < 1 else 2)
            core = shrink(whole, round(5 * u * k)) if k == 1 else np.zeros_like(m)
            if core.any():
                ys = np.nonzero(core.any(1))[0]
                core[int(ys[0] + (ys[-1] - ys[0]) * .55):] = False
                la.fill(core, "cream")
            out.append(Piece(s.ch, group, la, body, u, ink_col="ink"))
    return out


def d_slime(u):
    """Moco: letras blandas que gotean."""
    out = []
    for word, group, cx, base, sx, sy, gap, k in (("SUPER", "small", 320, 40, .52, .52, 5, .5),
                                                  ("PARIA", "big", 320, 108, 1.16, 1.06, 5, 1)):
        for n, s in enumerate(place(word, cx, base, sx, sy, gap, u,
                                    each=lambda n: {"rot": [-.05, .03, -.02, .03, .05][n]})):
            la = Layer(u)
            m = soften(s.mask(), 3.2 * u * k)
            rows = np.nonzero(m.any(1))[0]
            foot = np.nonzero(m[rows[-1] - 3 * u])[0]
            if group == "big":
                spots = [foot[0] / u + 7, foot[-1] / u - 7]
                for i, x in enumerate(spots[:1 if s.ch == "I" else 2]):
                    y0, y1 = rows[-1] / u - 8, rows[-1] / u + [14, 7, 11, 17, 5, 12, 8][(n * 2 + i) % 7]
                    m |= box(x - 3, y0, x + 3, y1, u) | disc(x, y1, 4.4, u)
                m = soften(m, 1.3 * u)
            body = block(la, m, u, ["mint", "mint", "teal"], "cream", "teal", ("navy", "navy"),
                         3 if k == 1 else 2, 1 if k < 1 else 2)
            inner = shrink(m, round(4 * u * k))
            gloss = inner & ~shift(inner, round(3 * u * k), round(3 * u * k))
            half = np.zeros_like(m)
            half[:int(rows[0] + (rows[-1] - rows[0]) * .45)] = True
            la.fill(gloss & half, "cream")
            out.append(Piece(s.ch, group, la, body, u))
    return out


def d_blocks(u):
    """Bloques: letras hechas de cubos, cada una de un color."""
    font = {"S": ["111", "100", "111", "001", "111"], "U": ["101", "101", "101", "101", "111"],
            "P": ["111", "101", "111", "100", "100"], "E": ["111", "100", "110", "100", "111"],
            "R": ["111", "101", "110", "101", "101"], "A": ["111", "101", "111", "101", "101"],
            "I": ["1", "1", "1", "1", "1"]}
    tones = [("red", "pink", "maroon"), ("gold", "cream", "amber"), ("teal", "mint", "navy"),
             ("magenta", "pink", "plum"), ("cyan", "sky", "blue")]
    out = []
    for word, group, y, c, gap, off in (("SUPER", "small", 5, 7, 6, 2), ("PARIA", "big", 48, 16, 6, 0)):
        x = 320 - (sum(len(font[ch][0]) * c for ch in word) + gap * 4) / 2
        for n, ch in enumerate(word):
            col, light, dark = tones[(n + off) % 5]
            la, body = Layer(u), np.zeros((H * u, W * u), bool)
            b = 1 if c < 10 else 2
            for j, row in enumerate(font[ch]):
                for i, v in enumerate(row):
                    if v == "1":
                        a, d = x + i * c, y + j * c
                        cell = box(a, d, a + c, d + c, u) & ~box(a + c, d, a + c + 1, d + c, u)
                        cell &= ~box(a, d + c, a + c, d + c + 1, u)
                        la.fill(cell, dark)
                        la.fill(box(a, d, a + c - b - 1, d + c - b - 1, u), light)
                        la.fill(box(a + b, d + b, a + c - b - 1, d + c - b - 1, u), col)
                        body |= cell
            ext = body | shift(body, 0, 4 * u if c > 10 else 2 * u)
            la.under(ext, "ink")
            out.append(Piece(ch, group, la, ext, u))
            x += len(font[ch][0]) * c + gap
    return out


def d_neon(u):
    """Rótulo de neón: tubos encendidos sobre fondo negro."""
    out = []
    for word, group, cx, base, sx, sy, gap, t, cols in (
            ("SUPER", "small", 320, 39, .56, .52, 6, 2, ("cyan", "cream", "blue", "navy")),
            ("PARIA", "big", 320, 122, 1.16, 1.16, 6, 4, ("magenta", "cream", "violet", "plum"))):
        for s in place(word, cx, base, sx, sy, gap, u, 0, .1):
            la = Layer(u)
            m = soften(s.mask(), (1 if t == 2 else 2) * u)
            tube = m & ~shrink(m, t * u)
            a = shrink(m, max(1, t * u // 4))
            core = a & ~shrink(a, max(1, t * u // 2))
            la.fill(m, "ink").fill(tube, cols[0]).fill(core, cols[1])
            out.append(Piece(s.ch, group, la, m, u, ink=1 if t == 2 else 2, border=(cols[3], 2), edge=2,
                             ink_col=cols[2], edge_col="night"))
    return out


def d_chip(u):
    """Ficha de póquer detrás del nombre."""
    la = Layer(u)
    cx, cy, r = 320, 68, 64
    yy, xx = np.mgrid[0:H * u, 0:W * u] / u
    ang = np.arctan2(yy - cy, xx - cx)
    m = disc(cx, cy, r, u)
    side = shift(m, 0, 3 * u) & ~m
    la.fill(side, "maroon")
    la.fill(m, "red")
    la.fill(m & (np.cos(ang * 8) > .35), "cream")
    la.fill(disc(cx, cy, r - 13, u), "ink")
    la.fill(disc(cx, cy, r - 14.5, u), "gold")
    la.fill(disc(cx, cy, r - 17, u), "maroon")
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        shape = heart if k % 2 else spade
        la.fill(poly(shape(5, cx + math.cos(a) * 40, cy + math.sin(a) * 40), u), "gold")
    back = Piece("", "back", la, m | side, u)
    small = simple(place("SUPER", 320, 42, .52, .5, 5, u, each=lambda n: {"dy": (n - 2) ** 2 * 1.6, "rot": (n - 2) * .06}),
                   "small", u, (["gold"], "cream", "amber", ("maroon", "ink")), 1, 3)
    big = simple(place("PARIA", 320, 107, 1.2, .98, 5, u), "big", u,
                 (["cream", "cream", "parchment"], "cream", "stone_l", ("blue", "navy")), 2, 7)
    return [back] + small + big


def d_wanted(u):
    """Cartel de «se busca»: un paria tiene que tener el suyo."""
    rng = np.random.default_rng(11)
    pts = []
    for (x0, y0), (x1, y1) in (((183, 8), (457, 6)), ((457, 6), (460, 130)), ((460, 130), (180, 132)),
                               ((180, 132), (183, 8))):
        steps = 22 if abs(x1 - x0) > 50 else 10
        for i in range(steps):
            t = i / steps
            pts.append((x0 + (x1 - x0) * t + rng.uniform(-2, 2), y0 + (y1 - y0) * t + rng.uniform(-2, 2)))
    la, m = Layer(u), poly(pts, u)
    la.fill(m, "parchment")
    la.fill(m & ~shrink(m, 3 * u), "amber")
    la.fill(m & shift(~m, 0, -2 * u), "brown")
    for y in (50, 53):
        la.fill(box(196, y, 444, y + 1, u), "brown")
    for x, y in ((190, 15), (450, 14), (188, 123), (452, 122)):
        la.fill(disc(x, y + 1, 3.4, u), "brown").fill(disc(x, y, 2.6, u), "stone").fill(disc(x - .8, y - .8, 1, u), "cream")
    back = Piece("", "back", la, m, u)
    small = simple(place("SUPER", 320, 43, .52, .48, 14, u), "small", u,
                   (["red"], "red", "maroon", ("parchment", "parchment")), 1, 1, ink=0)
    wob = lambda n: {"rot": [-.02, .015, 0, -.015, .02][n]}
    big = simple(place("PARIA", 320, 118, 1.06, .98, 5, u, each=wob), "big", u,
                 (["brown"], "amber", "ink", ("ink", "ink")), 1, 3, ink=0)
    for s in (spade(8, 219, 29), heart(7, 421, 29)):
        la.fill(poly(s, u), "red")
    back = Piece("", "back", la, m, u)
    return [back] + small + big


def d_slots(u):
    """Tragaperras: PARIA sale en los cinco rodillos."""
    la = Layer(u)
    body = box(178, 38, 446, 133, u, 8) | box(218, 4, 406, 46, u, 8)
    la.fill(body, "violet")
    la.fill(body & ~shift(body, 0, 3 * u), "orchid")
    la.fill(body & ~shift(body, 0, -4 * u), "plum")
    lever = box(448, 60, 458, 66, u) | box(454, 32, 458, 66, u)
    la.under(lever, "stone_l")
    ball = disc(456, 28, 6, u)
    la.fill(ball, "red").fill(disc(454, 26, 2, u), "pink")
    la.fill(box(226, 10, 398, 41, u, 4), "ink").fill(box(228, 12, 396, 39, u, 4), "maroon")
    la.fill(box(188, 50, 436, 124, u, 4), "ink").fill(box(190, 52, 434, 122, u, 4), "gold")
    slots = [193 + n * 48 for n in range(5)]
    for x in slots:
        la.fill(box(x, 56, x + 46, 118, u), "ink")
        la.fill(box(x + 1, 57, x + 45, 117, u), "parchment")
        la.fill(box(x + 1, 62, x + 45, 110, u), "cream")
    back = Piece("", "back", la, body | lever | ball, u)
    small = simple(place("SUPER", 312, 36, .46, .38, 7, u), "small", u,
                   (["gold"], "cream", "amber", ("ink", "ink")), 1, 2, ink=1)
    big = []
    for ch, x in zip("PARIA", slots):
        col = ("red", "pink", "maroon") if ch == "A" else ("blue", "cyan", "navy")
        big += simple(place(ch, x + 23, 109, .78, .78, 0, u), "big", u,
                      ([col[0]], col[1], col[2], (col[2], "ink")), 2, 4, ink=1)
    return [back] + small + big


# El primero es el principal.
DESIGNS = {
    "sticker": d_sticker, "aces": d_aces, "stone": d_stone, "hand": d_hand, "comic": d_comic,
    "marquee": d_marquee, "ice": d_ice, "fire": d_fire, "slime": d_slime, "blocks": d_blocks,
    "neon": d_neon, "chip": d_chip, "wanted": d_wanted, "slots": d_slots,
}


def icon():
    """Una A de la pegatina, con su pica, sobre fondo de dorso de carta."""
    bg = Image.new("RGBA", (128, 128), rgba("plum"))
    px = np.array(bg)
    yy, xx = np.mgrid[0:128, 0:128]
    px[((xx + yy) % 16 < 2) | ((xx - yy) % 16 < 2)] = rgba("violet")
    bg = Image.fromarray(px)
    s = place("A", 320, 107, 1.75, 1.45, 0, 1, -.07, .16)[0]
    la = Layer(1)
    body = block(la, s.mask(False), 1, ["pink", "magenta", "magenta", "violet"], "cream", "plum",
                 ("plum", "night"), 8, 3)
    la.fill(s.poly([spade(8, 25, 28)]), "gold")
    art = compose([Piece("A", "big", la, body, 1, ink=3, border=("cream", 4), edge=2, drop=4)])
    x0, y0, x1, y1 = art.getbbox()
    art = art.crop((x0, y0, x1, y1))
    bg.alpha_composite(art, ((128 - art.width) // 2, (128 - art.height) // 2))
    return bg


def export(name):
    """Dibuja un diseño y guarda sus piezas; devuelve su entrada de logo_data.gd."""
    d = OUT / name
    d.mkdir(parents=True, exist_ok=True)
    pieces = DESIGNS[name](1)
    rows = []
    for i, p in enumerate(pieces):
        b = p.frames[0].getbbox()
        w, h = b[2] - b[0], b[3] - b[1]
        strip = Image.new("RGBA", (w * len(p.frames), h))
        for k, im in enumerate(p.frames):
            strip.paste(im.crop(b), (k * w, 0))
        strip.save(d / f"{i}.png")
        if p.back:
            p.back.crop(b).save(d / f"{i}_back.png")
        rows.append('["%s", "%s", Vector2(%d, %d), %d, %s]' % (
            p.ch, p.group, b[0], b[1], len(p.frames), "true" if p.back else "false"))
    title = compose(DESIGNS[name](2))
    title.crop(title.getbbox()).save(d / "title.png")
    big = compose(DESIGNS[name](BIG))
    b = big.getbbox()
    big.crop(b).save(d / "big.png")
    text = '\t"%s": {"pieces": [\n\t\t%s]},\n' % (name, ",\n\t\t".join(rows))
    im = compose(pieces)
    b = im.getbbox()
    if b[0] < FIT[0] or b[1] < FIT[1] or b[2] > FIT[2] or b[3] > FIT[3]:
        raise ValueError(f"{name} se sale del hueco: {b}, máximo {FIT}")
    return text, im


if __name__ == "__main__":
    if OUT.exists():
        for old in OUT.rglob("*.png"):
            old.unlink()
    with Pool() as pool:
        done = pool.map(export, DESIGNS, chunksize=1)
    (ROOT / "src" / "ui" / "logo_data.gd").write_text(
        "class_name LogoData\nextends RefCounted\n"
        "## Generado por tools/gen_logo.py: no editar a mano.\n"
        "## Cada pieza: letra, grupo (back, small = SUPER, big = PARIA), esquina, nº de\n"
        "## fotogramas de su tira y si tiene reverso (cartas).\n\n"
        "const DESIGNS := {\n%s}\n" % "".join(t for t, _ in done), encoding="utf-8")
    icon().save(ROOT / "icon.png")
    if len(sys.argv) > 1:
        out = Path(sys.argv[1])
        out.mkdir(parents=True, exist_ok=True)
        rows = (len(done) + 1) // 2
        sheet = Image.new("RGBA", (W * 2 - 520, rows * 156 + 12), rgba("dusk"))
        for i, (_, im) in enumerate(done):
            sheet.alpha_composite(im.crop((130, 0, 510, H)), (i % 2 * 380, i // 2 * 156 + 12))
        sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(out / "todos_los_logos.png")
