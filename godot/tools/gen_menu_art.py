#!/usr/bin/env python3
"""Imágenes de los modos para el menú principal.

    python3 tools/gen_menu_art.py

Escribe assets/art/menu/<modo>_back.png y <modo>_front.png. El juego los pone
uno sobre otro dentro de un marco de 280x188 y los mueve a distinta
velocidad, así que miden 8 píxeles más por cada lado (296x204). Lo que se
mueve (llamas, confeti, tu personaje...) lo dibuja src/ui/mode_picture.gd.
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

from gen_placeholders import PALETTE

ART = Path(__file__).resolve().parent.parent / "assets" / "art"
OUT = ART / "menu"
W, H = 296, 204
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
C = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) for k, v in PALETTE.items()}
INK = C["ink"]


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def layer():
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def gradient(im, names, y0=0, y1=H, value=None):
    """Rampa de la paleta con tramado ordenado. `value(x, y)` da 0..1."""
    px = im.load()
    cols = [C[n] for n in names]
    for y in range(max(0, y0), min(H, y1)):
        for x in range(W):
            t = value(x, y) if value else (y - y0) / (y1 - y0)
            k = min(max(t, 0.0), 0.9999) * (len(cols) - 1)
            i = int(k)
            step = (BAYER[y % 4][x % 4] + 0.5) / 16
            px[x, y] = cols[i + (1 if k - i > step else 0)] + (255,)


def glow(im, cx, cy, r, color, strength=1.0):
    """Halo tramado alrededor de una luz."""
    px = im.load()
    for y in range(max(0, int(cy - r)), min(H, int(cy + r) + 1)):
        for x in range(max(0, int(cx - r)), min(W, int(cx + r) + 1)):
            d = math.hypot(x - cx, y - cy) / r
            if d < 1 and (1 - d) * strength > (BAYER[y % 4][x % 4] + 0.5) / 16 and px[x, y][3]:
                px[x, y] = mix(px[x, y], color, 0.45) + (255,)


def disc(d, cx, cy, r, fill, outline=None):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=fill, outline=outline)


def stars(d, n, y1, rng):
    for _ in range(n):
        x, y = rng.randrange(W), rng.randrange(y1)
        d.point((x, y), fill=C["cream"] if rng.random() < 0.5 else C["orchid"])
        if rng.random() < 0.15:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                d.point((x + dx, y + dy), fill=C["orchid"])


def suit(d, kind, cx, cy, s, col):
    """Palo de la baraja centrado en (cx, cy) con radio s."""
    r = s * 0.5
    if kind == "H":
        disc(d, cx - r, cy - r * 0.5, r, col)
        disc(d, cx + r, cy - r * 0.5, r, col)
        d.polygon([(cx - s, cy - r * 0.1), (cx + s, cy - r * 0.1), (cx, cy + s)], fill=col)
    elif kind == "D":
        d.polygon([(cx, cy - s), (cx + s * 0.75, cy), (cx, cy + s), (cx - s * 0.75, cy)], fill=col)
    elif kind == "S":
        disc(d, cx - r, cy + r * 0.4, r, col)
        disc(d, cx + r, cy + r * 0.4, r, col)
        d.polygon([(cx - s, cy + r * 0.2), (cx + s, cy + r * 0.2), (cx, cy - s)], fill=col)
        d.polygon([(cx, cy), (cx + r, cy + s), (cx - r, cy + s)], fill=col)
    else:
        disc(d, cx, cy - r, r, col)
        disc(d, cx - r, cy + r * 0.4, r, col)
        disc(d, cx + r, cy + r * 0.4, r, col)
        d.polygon([(cx, cy - r), (cx + r, cy + s), (cx - r, cy + s)], fill=col)


def card(figure=None, s="H", back=False):
    """Una carta del juego (48x64), con las piezas que ya existen."""
    base = ART / "placeholder" / "cards"
    if back:
        return Image.open(base / "card_back.png").convert("RGBA")
    im = Image.open(base / "card_front.png").convert("RGBA")
    if figure:
        fig = Image.open(ART / "placeholder" / "figures" / f"{figure}.png").convert("RGBA")
        im.alpha_composite(fig, ((im.width - fig.width) // 2, (im.height - fig.height) // 2))
    else:
        col = C["red"] if s in "HD" else INK
        suit(ImageDraw.Draw(im), s, im.width // 2, im.height // 2, 13, col)
    return im


def put(im, piece, cx, cy, angle=0.0):
    if angle:
        piece = piece.rotate(angle, Image.NEAREST, expand=True)
    im.alpha_composite(piece, (int(cx - piece.width / 2), int(cy - piece.height / 2)))


# --- RUN: el camino hacia la ciudad ------------------------------------------

def run():
    rng = random.Random(5)
    back, d = layer()
    gradient(back, ["navy", "violet", "magenta", "orange", "gold"], 0, 150)
    d.rectangle([0, 150, W, H], fill=C["plum"])
    stars(d, 26, 50, rng)
    # sol a franjas
    disc(d, 196, 104, 40, C["gold"])
    disc(d, 196, 104, 35, C["cream"])
    for i, y in enumerate(range(100, 146, 8)):
        d.rectangle([150, y, 242, y + 1 + i // 2], fill=C["orange"])
    # nubes
    for x, y, w in ((30, 40, 50), (96, 62, 34), (236, 46, 44), (8, 80, 26)):
        d.rectangle([x, y, x + w, y + 2], fill=C["pink"])
        d.rectangle([x + 7, y - 2, x + w - 11, y - 1], fill=C["pink"])
        d.rectangle([x + 4, y + 3, x + w - 4, y + 3], fill=C["orchid"])
    # ciudad del fondo
    x = -4
    while x < W:
        w, h = rng.randint(9, 19), rng.randint(16, 50)
        d.rectangle([x, 150 - h, x + w, 160], fill=C["orchid"])
        d.line([x, 150 - h, x + w, 150 - h], fill=C["pink"])
        x += w
    # noria
    cx, cy, r = 54, 104, 28
    d.line([cx, cy, cx - 16, 154], fill=C["plum"], width=2)
    d.line([cx, cy, cx + 16, 154], fill=C["plum"], width=2)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=C["plum"], width=2)
    for i in range(10):
        a = i * math.tau / 10
        p = (cx + math.cos(a) * r, cy + math.sin(a) * r)
        d.line([cx, cy, *p], fill=C["plum"])
        d.rectangle([p[0] - 2, p[1] - 1, p[0] + 2, p[1] + 3], fill=C[["gold", "cyan", "mint"][i % 3]], outline=INK)

    front, f = layer()

    def tower(x, w, top, col):
        f.rectangle([x, top, x + w, 164], fill=C[col], outline=INK)
        f.line([x + 1, top + 1, x + 1, 163], fill=mix(C[col], C["pink"], 0.45))
        for wy in range(top + 5, 156, 6):
            for wx in range(x + 4, x + w - 3, 5):
                if rng.random() < 0.55:
                    f.rectangle([wx, wy, wx + 1, wy + 2], fill=C["gold"] if rng.random() < 0.7 else C["cyan"])

    for x, w, top, col in ((92, 18, 112, "plum"), (108, 22, 94, "night"), (128, 16, 118, "plum"), (236, 20, 102, "night"),
                           (254, 18, 120, "plum"), (270, 28, 90, "night"), (0, 16, 116, "night"), (14, 14, 130, "plum")):
        tower(x, w, top, col)
    # Torre Paria
    tower(142, 32, 58, "navy")
    f.rectangle([146, 46, 170, 58], fill=C["navy"], outline=INK)
    f.polygon([(148, 46), (158, 22), (168, 46)], fill=C["blue"], outline=INK)
    f.line([158, 10, 158, 24], fill=INK)
    f.polygon([(159, 10), (172, 14), (159, 18)], fill=C["red"], outline=INK)
    suit(f, "S", 158, 70, 7, C["gold"])
    # colinas y camino en curva
    f.polygon([(0, 164), (60, 154), (150, 158), (230, 152), (W, 162), (W, H), (0, H)], fill=C["teal"])
    f.line([(0, 164), (60, 154), (150, 158), (230, 152), (W, 162)], fill=C["mint"], width=2)
    f.polygon([(0, 184), (70, 176), (190, 186), (W, 174), (W, H), (0, H)], fill=mix(C["teal"], C["navy"], 0.45))
    for i in range(48):
        t = i / 47
        x = 158 + math.sin(t * 5.2) * (6 + 52 * t)
        y, w = 158 + 46 * t, 3 + 34 * t
        f.rectangle([x - w - 1, y, x + w + 1, y + 1], fill=INK)
        f.rectangle([x - w, y, x + w, y + 1], fill=C["parchment"])
        f.rectangle([x + w * 0.5, y, x + w, y + 1], fill=mix(C["parchment"], C["brown"], 0.3))
    # farolas
    for x, y, h in ((216, 172, 26), (92, 178, 32), (256, 196, 46)):
        f.rectangle([x, y - h, x + 1, y], fill=INK)
        f.rectangle([x - 3, y - h - 6, x + 4, y - h], fill=C["gold"], outline=INK)
        f.point((x, y - h - 3), fill=C["cream"])
        glow(front, x, y - h - 3, 13, C["gold"], 0.8)
    for x, y in ((18, 178), (40, 194), (236, 184), (282, 184), (120, 172)):
        disc(f, x, y, 7, mix(C["teal"], INK, 0.5), INK)
        disc(f, x - 1, y - 2, 4, C["teal"])
    return back, front


# --- ARCADE: la recreativa ----------------------------------------------------

def arcade():
    back, d = layer()
    gradient(back, ["ink", "night", "plum", "violet"], 0, 140)
    for x in range(0, W, 24):
        d.line([x, 0, x, 140], fill=C["night"])
    # suelo en perspectiva
    gradient(back, ["violet", "plum", "night"], 140, H)
    for i in range(-14, 15):
        d.line([148 + i * 12, 140, 148 + i * 48, H], fill=C["magenta"])
    y, step = 140, 3
    while y < H:
        d.line([0, y, W, y], fill=C["magenta"])
        y += step
        step = int(step * 1.6) + 1
    # tubos de neón
    for y, col in ((14, "cyan"), (20, "magenta")):
        d.line([0, y, W, y], fill=C[col], width=2)
        d.line([0, y, W, y], fill=C["cream"])
        for x in range(0, W, 14):
            glow(back, x, y, 12, C[col], 0.5)
    # carteles de neón
    for kind, x, y, col in (("H", 40, 54, "pink"), ("S", 256, 54, "cyan")):
        suit(d, kind, x, y, 17, C[col])
        suit(d, kind, x, y, 14, C["plum"])
        glow(back, x, y, 34, C[col], 0.75)
    # máquinas del fondo
    for x, col in ((6, "blue"), (46, "teal"), (212, "maroon"), (252, "violet")):
        d.rectangle([x, 84, x + 36, 162], fill=INK)
        d.rectangle([x + 2, 86, x + 34, 160], fill=C[col])
        d.rectangle([x + 2, 86, x + 34, 94], fill=C["gold"])
        d.rectangle([x + 5, 99, x + 31, 120], fill=INK)
        d.rectangle([x + 7, 101, x + 29, 118], fill=mix(C[col], C["cream"], 0.45))
        for k in range(3):
            d.rectangle([x + 9 + k * 7, 105, x + 13 + k * 7, 112], fill=C["plum"])
        d.rectangle([x + 2, 125, x + 34, 130], fill=mix(C[col], INK, 0.45))
        d.rectangle([x + 12, 138, x + 24, 152], fill=mix(C[col], INK, 0.55))

    front, f = layer()
    L, R = 88, 208
    f.ellipse([L - 14, 184, R + 14, 203], fill=INK)
    # laterales y cuerpo
    f.polygon([(L, 10), (R, 10), (R + 4, 38), (R - 2, 118), (R + 10, 138), (R + 6, 196), (L - 6, 196), (L - 10, 138), (L + 2, 118), (L - 4, 38)],
              fill=C["magenta"], outline=INK)
    f.polygon([(R - 8, 12), (R - 1, 12), (R + 3, 38), (R - 3, 118), (R + 9, 138), (R + 5, 195), (R - 7, 195), (R - 10, 118)], fill=C["maroon"])
    f.line([L + 2, 12, L - 2, 38], fill=C["pink"], width=2)
    f.line([L - 2, 38, L + 4, 118], fill=C["pink"], width=2)
    f.line([L - 8, 139, L - 4, 194], fill=C["pink"], width=2)
    # marquesina
    f.rectangle([L + 6, 14, R - 10, 36], fill=INK)
    f.rectangle([L + 8, 16, R - 12, 34], fill=C["gold"])
    f.rectangle([L + 8, 16, R - 12, 19], fill=C["cream"])
    for i, k in enumerate("SHCD"):
        suit(f, k, L + 21 + i * 20, 26, 7, C["red"] if k in "HD" else INK)
    # pantalla
    f.rectangle([L + 8, 40, R - 12, 114], fill=INK)
    f.rectangle([L + 12, 44, R - 16, 110], fill=C["navy"])
    for r in range(2):
        for c in range(4):
            x, y = L + 17 + c * 21, 54 + r * 27
            up = (r, c) in ((0, 1), (1, 2))
            f.rectangle([x, y, x + 16, y + 23], fill=INK)
            f.rectangle([x + 1, y + 1, x + 15, y + 22], fill=C["cream"] if up else C["violet"])
            if up:
                suit(f, "H", x + 8, y + 12, 6, C["red"])
            else:
                f.rectangle([x + 3, y + 3, x + 13, y + 20], outline=C["pink"])
    f.rectangle([L + 17, 47, L + 78, 50], fill=C["plum"])
    f.rectangle([L + 17, 47, L + 58, 50], fill=C["mint"])
    f.line([L + 13, 45, L + 13, 109], fill=C["cyan"])
    # mandos
    f.polygon([(L + 2, 119), (R - 6, 119), (R + 4, 137), (L - 8, 137)], fill=C["plum"], outline=INK)
    f.rectangle([L - 8, 138, R + 4, 143], fill=C["night"], outline=INK)
    f.line([L + 24, 116, L + 24, 130], fill=C["stone"], width=3)
    disc(f, L + 24, 113, 6, C["red"], INK)
    f.point((L + 22, 111), fill=C["cream"])
    for i, col in enumerate(("gold", "mint", "cyan")):
        f.ellipse([L + 52 + i * 17, 122, L + 63 + i * 17, 131], fill=INK)
        f.ellipse([L + 53 + i * 17, 121, L + 62 + i * 17, 128], fill=C[col])
    # monedero
    f.rectangle([L + 34, 150, R - 38, 188], fill=INK)
    f.rectangle([L + 36, 152, R - 40, 186], fill=C["maroon"])
    for x in (L + 42, L + 62):
        f.rectangle([x, 157, x + 12, 170], fill=INK)
        f.rectangle([x + 2, 159, x + 10, 168], fill=C["gold"])
        f.rectangle([x + 5, 161, x + 6, 166], fill=INK)
    f.rectangle([L + 42, 176, L + 74, 181], fill=INK)
    return back, front


# --- ZEN: el estanque ---------------------------------------------------------

def lotus(d, cx, cy, s):
    for k, (n, col) in enumerate(((7, "magenta"), (5, "pink"), (3, "cream"))):
        for i in range(n):
            a = -math.pi / 2 + (i - (n - 1) / 2) * (0.42 + 0.04 * k)
            q = s * (1 - 0.2 * k)
            tip = (cx + math.cos(a) * q, cy + math.sin(a) * q * 0.85)
            sx, sy = math.cos(a + math.pi / 2) * q * 0.2, math.sin(a + math.pi / 2) * q * 0.2
            mx, my = cx + (tip[0] - cx) * 0.55, cy + (tip[1] - cy) * 0.55
            d.polygon([(cx, cy), (mx + sx, my + sy), tip, (mx - sx, my - sy)], fill=C[col], outline=C["maroon"] if k < 2 else C["pink"])
    d.ellipse([cx - s * 0.2, cy - s * 0.16, cx + s * 0.2, cy + s * 0.06], fill=C["gold"])


def zen():
    rng = random.Random(9)
    back, d = layer()
    gradient(back, ["navy", "blue", "teal", "mint", "sky"], 0, 118)
    stars(d, 30, 44, rng)
    disc(d, 206, 54, 28, C["sky"])
    disc(d, 206, 54, 25, C["cream"])
    for x, y, r in ((198, 46, 5), (214, 60, 6), (212, 42, 3)):
        disc(d, x, y, r, C["parchment"])
    glow(back, 206, 54, 48, C["sky"], 0.45)
    # montañas
    for pts, col in (([(0, 92), (44, 58), (74, 84), (112, 50), (164, 98), (210, 78), (252, 96), (W, 70), (W, 122), (0, 122)], "teal"),
                     ([(0, 106), (30, 92), (76, 110), (140, 94), (190, 112), (246, 100), (W, 112), (W, 122), (0, 122)], "navy")):
        d.polygon(pts, fill=mix(C[col], C["blue"], 0.45))
    for x, y in ((44, 58), (112, 50)):
        d.polygon([(x, y), (x + 9, y + 9), (x + 2, y + 8), (x - 3, y + 11), (x - 10, y + 8)], fill=C["cream"])
    # agua
    gradient(back, ["mint", "teal", "blue", "navy"], 118, H)
    for _ in range(80):
        x, y = rng.randrange(W), rng.randrange(122, H)
        w = 3 + (y - 118) // 7
        d.line([x, y, x + w, y], fill=C["mint"] if rng.random() < 0.5 else C["cyan"])
    for i in range(14):
        w = 22 - i + rng.randint(-4, 4)
        d.line([206 - w, 124 + i * 4, 206 + w, 124 + i * 4], fill=C["cream"])
    # arco torii y su reflejo
    x0, x1, top, base = 62, 122, 68, 132
    for x in (x0 + 8, x1 - 12):
        d.rectangle([x, top + 6, x + 5, base], fill=C["red"], outline=INK)
        for y in range(base + 2, base + 30, 3):
            d.line([x + rng.randint(-1, 1), y, x + 5, y], fill=C["maroon"])
    d.rectangle([x0 + 2, top + 18, x1 - 1, top + 22], fill=C["red"], outline=INK)
    d.polygon([(x0 - 6, top - 3), (x1 + 7, top - 3), (x1 + 2, top + 7), (x0 - 1, top + 7)], fill=C["red"], outline=INK)
    d.rectangle([x0 - 6, top - 5, x1 + 7, top - 2], fill=INK)

    front, f = layer()
    for cx, cy, r in ((150, 184, 44), (66, 192, 28), (236, 178, 26), (268, 198, 24)):
        ry = r * 0.3
        f.ellipse([cx - r, cy - ry + 2, cx + r, cy + ry + 2], fill=INK)
        f.ellipse([cx - r, cy - ry, cx + r, cy + ry], fill=C["teal"], outline=INK)
        f.arc([cx - r + 3, cy - ry + 2, cx + r - 3, cy + ry - 1], 180, 300, fill=C["mint"])
        f.polygon([(cx, cy), (cx + r + 1, cy - 3), (cx + r + 1, cy + 5)], fill=C["blue"])
        for a in (2.4, 3.1, 3.9, 4.7):
            f.line([cx, cy, cx + math.cos(a) * r * 0.75, cy + math.sin(a) * ry * 0.75], fill=mix(C["teal"], INK, 0.3))
    lotus(f, 146, 182, 48)
    lotus(f, 238, 176, 20)
    # piedras en equilibrio
    for x, y, rx, ry in ((36, 188, 22, 9), (38, 174, 16, 7), (35, 163, 11, 5), (37, 155, 6, 4)):
        f.ellipse([x - rx, y - ry, x + rx, y + ry], fill=C["stone"], outline=INK)
        f.arc([x - rx + 2, y - ry + 2, x + rx - 3, y + ry], 190, 290, fill=C["parchment"])
        f.arc([x - rx + 2, y - ry, x + rx - 2, y + ry - 1], 20, 130, fill=C["dusk"])
    # juncos
    for x, h, lean in ((8, 92, 4), (16, 70, 7), (3, 60, -2), (288, 104, -6), (280, 76, -9), (293, 66, -3)):
        f.line([x, H, x + lean, H - h], fill=INK, width=3)
        f.line([x, H, x + lean, H - h], fill=C["teal"])
        f.rectangle([x + lean - 2, H - h - 14, x + lean + 2, H - h], fill=C["brown"], outline=INK)
    return back, front


# --- VERSUS: cara a cara ------------------------------------------------------

def versus():
    back, d = layer()
    # diagonal: a la izquierda rojo, a la derecha azul
    def edge(y):
        return 176 - y * 0.28

    left, _ = layer()
    right, _ = layer()
    for im, cx, cols in ((left, 60, ["orange", "red", "maroon", "plum"]), (right, 240, ["cyan", "blue", "navy", "night"])):
        gradient(im, cols, value=lambda x, y, cx=cx: math.hypot(x - cx, y - 96) / 175)
        dd = ImageDraw.Draw(im)
        for i in range(26):
            a = i * math.tau / 26 + 0.07
            p = [(cx + math.cos(a) * 66, 96 + math.sin(a) * 66), (cx + math.cos(a - 0.035) * 330, 96 + math.sin(a - 0.035) * 330),
                 (cx + math.cos(a + 0.035) * 330, 96 + math.sin(a + 0.035) * 330)]
            dd.polygon(p, fill=C[cols[1]])
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon([(0, 0), (edge(0), 0), (edge(H), H), (0, H)], fill=255)
    back.paste(right, (0, 0))
    back.paste(left, (0, 0), mask)
    # rayo por la diagonal
    pts, other = [], []
    for i in range(9):
        y = -4 + i * 27
        z = 11 if i % 2 else -11
        pts.append((edge(y) + z - 4, y))
        other.append((edge(y) + z + 5, y))
    d.polygon([(x - 4, y) for x, y in pts] + [(x + 4, y) for x, y in reversed(other)], fill=INK)
    d.polygon(pts + other[::-1], fill=C["gold"])
    d.line([(x + 4, y) for x, y in pts], fill=C["cream"], width=3)

    front, f = layer()

    def bust(draw, skin, shade, coat, coat_shade):
        """Perfil mirando a la derecha."""
        draw.polygon([(-2, 204), (4, 162), (26, 146), (50, 138), (82, 148), (104, 168), (114, 204)], fill=C[coat], outline=INK)
        draw.polygon([(-1, 204), (5, 163), (26, 147), (36, 144), (26, 204)], fill=C[coat_shade])
        draw.polygon([(38, 116), (72, 116), (72, 150), (56, 162), (40, 148)], fill=C[shade], outline=INK)
        face = [(34, 66), (84, 62), (87, 78), (86, 86), (97, 101), (89, 106), (91, 112), (87, 115), (89, 121), (84, 131), (70, 134), (52, 126), (36, 108)]
        draw.polygon(face, fill=C[skin], outline=INK)
        draw.polygon([(36, 84), (48, 84), (54, 112), (68, 132), (52, 126), (37, 108)], fill=C[shade])
        draw.line([(80, 117), (88, 115)], fill=INK, width=2)
        draw.ellipse([42, 86, 54, 102], fill=C[skin], outline=INK)
        draw.polygon([(70, 85), (84, 88), (83, 94), (71, 92)], fill=C["cream"], outline=INK)
        draw.rectangle([78, 88, 81, 93], fill=INK)

    # el Mago Zambini, con chistera y bigote
    L, ld = layer()
    bust(ld, "skin", "amber", "maroon", "night")
    ld.polygon([(68, 80), (88, 84), (88, 88), (68, 84)], fill=INK)
    ld.polygon([(74, 107), (91, 106), (100, 112), (106, 107), (102, 118), (90, 114), (76, 114)], fill=INK)
    ld.polygon([(32, 72), (32, 104), (42, 100), (44, 78), (58, 72)], fill=INK)
    ld.polygon([(30, 18), (84, 12), (88, 62), (32, 68)], fill=C["night"], outline=INK)
    ld.polygon([(72, 14), (84, 13), (87, 61), (76, 62)], fill=C["plum"])
    ld.polygon([(31, 52), (87, 46), (88, 61), (32, 67)], fill=C["red"], outline=INK)
    ld.polygon([(14, 70), (106, 58), (108, 65), (14, 77)], fill=C["night"], outline=INK)
    ld.polygon([(56, 150), (82, 148), (74, 166), (60, 164)], fill=C["cream"], outline=INK)
    ld.polygon([(64, 156), (80, 150), (82, 164)], fill=C["gold"], outline=INK)
    ld.polygon([(66, 157), (54, 150), (52, 165)], fill=C["gold"], outline=INK)
    front.alpha_composite(L, (0, 0))
    # la rival, con coleta y gorra (se dibuja mirando a la derecha y se voltea)
    R, rd = layer()
    rd.polygon([(36, 60), (10, 66), (-2, 90), (4, 128), (14, 142), (16, 118), (24, 98), (40, 86)], fill=C["magenta"], outline=INK)
    rd.polygon([(30, 68), (14, 74), (7, 94), (10, 116), (20, 92), (36, 80)], fill=C["pink"])
    bust(rd, "brown", "maroon", "teal", "navy")
    rd.polygon([(66, 82), (86, 80), (87, 84), (66, 87)], fill=INK)
    rd.polygon([(30, 62), (32, 100), (42, 92), (48, 78), (74, 74), (86, 64)], fill=C["magenta"], outline=INK)
    rd.pieslice([26, 24, 90, 92], 180, 360, fill=C["gold"], outline=INK)
    rd.polygon([(27, 58), (90, 56), (118, 66), (116, 71), (88, 68), (28, 70)], fill=C["orange"], outline=INK)
    rd.arc([33, 30, 84, 88], 190, 270, fill=C["cream"], width=2)
    suit(rd, "S", 62, 45, 8, INK)
    rd.ellipse([44, 100, 51, 107], outline=C["gold"], width=2)
    rd.polygon([(38, 142), (56, 156), (78, 147), (82, 154), (56, 168), (34, 150)], fill=C["mint"], outline=INK)
    front.alpha_composite(R.transpose(Image.FLIP_LEFT_RIGHT))
    # cada uno con su carta
    put(front, card("HK"), 112, 172, 14)
    put(front, card("SQ"), 186, 172, -14)
    return back, front


# --- MEJORAS: el altar de las almas -------------------------------------------

def upgrades():
    rng = random.Random(3)
    back, d = layer()
    gradient(back, ["ink", "night", "navy", "blue"], value=lambda x, y: 1.05 - math.hypot((x - 148) * 0.8, y - 70) / 130)
    # sillares
    for y in range(0, 160, 16):
        for x in range(-20 + (y // 16 % 2) * 16, W, 32):
            d.line([x, y, x + 30, y], fill=C["night"])
            d.line([x, y, x, y + 14], fill=C["night"])
    # vidriera
    d.pieslice([104, 8, 192, 96], 180, 360, fill=INK)
    d.rectangle([104, 52, 192, 124], fill=INK)
    d.pieslice([109, 13, 187, 91], 180, 360, fill=C["blue"])
    d.rectangle([109, 52, 187, 119], fill=C["blue"])
    for a in range(0, 360, 30):
        x, y = 148 + math.cos(math.radians(a)) * 80, 62 + math.sin(math.radians(a)) * 80
        x, y = min(max(x, 109), 187), min(max(y, 13), 119)
        d.line([148, 62, x, y], fill=C["navy"], width=2)
    disc(d, 148, 62, 27, C["cyan"], INK)
    disc(d, 148, 62, 22, C["sky"], INK)
    suit(d, "S", 148, 61, 14, C["navy"])
    d.arc([104, 8, 192, 96], 180, 360, fill=C["stone"], width=3)
    d.line([104, 52, 104, 124], fill=C["stone"], width=3)
    d.line([191, 52, 191, 124], fill=C["stone"], width=3)
    # columnas
    for x in (18, 62, 208, 252):
        d.rectangle([x, 0, x + 24, 160], fill=C["dusk"], outline=INK)
        for k, col in ((4, "stone"), (5, "stone"), (12, "plum"), (18, "night"), (19, "night")):
            d.line([x + k, 0, x + k, 160], fill=C[col])
        d.rectangle([x - 4, 146, x + 28, 160], fill=C["stone"], outline=INK)
        d.rectangle([x - 4, 0, x + 28, 10], fill=C["stone"], outline=INK)
    gradient(back, ["dusk", "night", "ink"], 160, H)
    for i in range(-10, 11):
        d.line([148 + i * 18, 160, 148 + i * 46, H], fill=INK)
    d.line([0, 172, W, 172], fill=INK)
    d.line([0, 188, W, 188], fill=INK)

    front, f = layer()
    # escalones y altar
    for x, y, h in ((64, 180, 14), (82, 166, 14)):
        f.rectangle([x, y, W - x, y + h], fill=C["stone"], outline=INK)
        f.line([x + 1, y + 1, W - x - 1, y + 1], fill=C["parchment"])
        f.rectangle([x + 1, y + h - 5, W - x - 1, y + h - 1], fill=C["dusk"])
    f.rectangle([64, 194, W - 64, H], fill=INK)
    f.polygon([(122, 166), (128, 138), (168, 138), (174, 166)], fill=C["stone"], outline=INK)
    f.polygon([(154, 139), (167, 139), (173, 165), (158, 165)], fill=C["dusk"])
    suit(f, "D", 143, 152, 7, C["cyan"])
    # brasero
    f.polygon([(104, 118), (192, 118), (178, 138), (118, 138)], fill=C["amber"], outline=INK)
    f.polygon([(160, 119), (191, 119), (178, 137), (152, 137)], fill=C["brown"])
    f.rectangle([100, 113, 196, 119], fill=C["gold"], outline=INK)
    f.line([102, 114, 194, 114], fill=C["cream"])
    # velas
    for x, h in ((74, 22), (88, 14), (100, 26), (196, 24), (208, 12), (220, 20)):
        y = 166 if 82 < x < 212 else 180
        f.rectangle([x - 3, y - h, x + 3, y], fill=C["cream"], outline=INK)
        f.rectangle([x + 1, y - h + 1, x + 2, y - 1], fill=C["parchment"])
        f.polygon([(x - 2, y - h - 2), (x, y - h - 9), (x + 2, y - h - 2)], fill=C["cyan"])
        f.point((x, y - h - 3), fill=C["cream"])
    # fichas ofrecidas
    for x, y, n, col in ((120, 180, 3, "magenta"), (134, 180, 5, "gold"), (168, 180, 4, "teal")):
        for i in range(n):
            f.ellipse([x - 6, y - 4 - i * 3, x + 6, y - i * 3 + 1], fill=C[col], outline=INK)
    return back, front


# --- RECORDS: el podio --------------------------------------------------------

def records():
    rng = random.Random(12)
    back, d = layer()
    gradient(back, ["plum", "violet", "maroon", "night"], 0, 160)
    # telón
    for x in range(0, W, 14):
        d.rectangle([x, 0, x + 4, 156], fill=C["maroon"])
        d.rectangle([x + 5, 0, x + 6, 156], fill=C["magenta"])
        d.rectangle([x + 11, 0, x + 13, 156], fill=C["night"])
    # focos
    px = back.load()
    for sx, dx in ((34, 0.75), (148, 0.0), (262, -0.75)):
        for y in range(8, 160):
            c, w = sx + dx * (y - 8), 5 + (y - 8) * 0.24
            for x in range(max(0, int(c - w)), min(W, int(c + w))):
                if (BAYER[y % 4][x % 4] + 0.5) / 16 < 0.75 - y / 420:
                    px[x, y] = mix(px[x, y], C["gold"], 0.42) + (255,)
        d.rectangle([sx - 9, 0, sx + 9, 10], fill=C["stone"], outline=INK)
        d.rectangle([sx - 6, 9, sx + 6, 12], fill=C["cream"])
    # bambalina con flecos
    for x in range(-10, W, 34):
        d.pieslice([x, -16, x + 34, 16], 0, 180, fill=C["red"], outline=INK)
    gradient(back, ["amber", "brown", "maroon"], 156, H)
    d.line([0, 156, W, 156], fill=INK, width=2)
    for i in range(-10, 11):
        d.line([148 + i * 22, 158, 148 + i * 50, H], fill=C["maroon"])

    front, f = layer()
    # podio
    for x, w, top, n, col in ((52, 62, 156, 2, "stone"), (182, 62, 166, 3, "amber"), (106, 84, 138, 1, "gold")):
        f.rectangle([x, top, x + w, 198], fill=C["violet"], outline=INK)
        f.rectangle([x + w - 10, top + 6, x + w - 1, 197], fill=C["plum"])
        f.rectangle([x - 3, top - 2, x + w + 3, top + 5], fill=C["cream"], outline=INK)
        cx, cy = x + w // 2 - 1, top + 23
        disc(f, cx, cy, 12, C[col], INK)
        if n == 1:
            f.rectangle([cx - 1, cy - 6, cx + 1, cy + 6], fill=INK)
            f.rectangle([cx - 3, cy - 4, cx, cy - 3], fill=INK)
        else:
            f.rectangle([cx - 4, cy - 6, cx + 4, cy - 5], fill=INK)
            f.rectangle([cx - 4, cy - 1, cx + 4, cy], fill=INK)
            f.rectangle([cx - 4, cy + 5, cx + 4, cy + 6], fill=INK)
            f.rectangle([cx + 3, cy - 5, cx + 4, cy], fill=INK)
            side = cx - 4 if n == 2 else cx + 3
            f.rectangle([side, cy, side + 1, cy + 5], fill=INK)
    # copa
    cx = 148
    for s in (-1, 1):
        box = [cx + s * 34 - 16, 38, cx + s * 34 + 16, 80]
        f.ellipse(box, outline=INK, width=8)
        f.ellipse([box[0] + 2, box[1] + 2, box[2] - 2, box[3] - 2], outline=C["amber"], width=4)
    f.polygon([(110, 30), (186, 30), (182, 66), (168, 92), (154, 102), (142, 102), (128, 92), (114, 66)], fill=C["gold"], outline=INK)
    f.polygon([(166, 32), (185, 32), (181, 66), (167, 91), (153, 101), (148, 101), (162, 76)], fill=C["amber"])
    f.polygon([(118, 38), (126, 38), (130, 72), (138, 90), (128, 80), (120, 64)], fill=C["cream"])
    f.rectangle([104, 24, 192, 32], fill=C["gold"], outline=INK)
    f.line([106, 26, 190, 26], fill=C["cream"])
    f.rectangle([142, 102, 154, 116], fill=C["amber"], outline=INK)
    f.rectangle([134, 113, 162, 119], fill=C["gold"], outline=INK)
    f.rectangle([124, 119, 172, 136], fill=C["night"], outline=INK)
    f.rectangle([132, 123, 164, 131], fill=C["gold"], outline=INK)
    suit(f, "S", cx, 60, 15, C["maroon"])
    # público
    for x in range(-4, W + 8, 20):
        y = 196 + rng.randint(-4, 3)
        disc(f, x, y, 9, INK)
        if rng.random() < 0.45:
            f.line([x + 8, y + 4, x + 12, y - 14], fill=INK, width=4)
    return back, front


# --- COLECCION: la vitrina ----------------------------------------------------

def collection():
    back, d = layer()
    gradient(back, ["violet", "plum", "night"], 0, H)
    for x in range(0, W, 16):
        for y in range((x // 16 % 2) * 8, H, 16):
            suit(d, "SHCD"[(x // 16 + y // 16) % 4], x + 8, y + 4, 3, C["plum"] if y < 100 else C["night"])
    # baldas de madera
    for y in (84, 164):
        d.rectangle([0, y, W, y + 7], fill=C["brown"], outline=INK)
        d.line([0, y + 1, W, y + 1], fill=C["amber"])
        d.rectangle([0, y + 8, W, y + 11], fill=C["night"])
    jokers = ART / "placeholder" / "jokers"
    icons = sorted((jokers / "icons").glob("*.png"))
    rar = ["common", "uncommon", "legendary", "rare", "common"]
    for i, r in enumerate(rar):
        j = Image.open(jokers / f"joker_{r}.png").convert("RGBA")
        ic = Image.open(icons[(i * 5 + 3) % len(icons)]).convert("RGBA")
        j.alpha_composite(ic, ((j.width - ic.width) // 2, max(0, 22 - ic.height // 2)))
        x = 34 + i * 57
        d.rectangle([x - 27, 14, x + 27, 83], fill=C["night"], outline=C["amber"])
        put(back, j, x, 50)
        glow(back, x, 14, 30, C["gold"], 0.5)
        d.rectangle([x - 6, 8, x + 6, 12], fill=C["gold"], outline=INK)
    for i, fig in enumerate(("DQ", None, None, None, "CK")):
        if fig or i in (1, 3):
            put(back, card(fig, back=not fig), 34 + i * 57, 131)

    front, f = layer()
    # álbum abierto
    f.polygon([(18, 198), (30, 118), (148, 126), (266, 118), (278, 198), (148, 204)], fill=C["maroon"], outline=INK)
    f.polygon([(26, 191), (36, 114), (148, 124), (148, 198)], fill=C["cream"], outline=INK)
    f.polygon([(270, 191), (260, 114), (148, 124), (148, 198)], fill=C["parchment"], outline=INK)
    f.polygon([(136, 123), (148, 124), (148, 198), (138, 197)], fill=C["parchment"])
    f.line([148, 124, 148, 198], fill=INK)
    for cx, a, c in ((62, 3, card("HQ")), (114, 3, card(None, "S")), (182, -3, card(None, "D")), (234, -3, None)):
        if c is None:  # hueco por llenar
            hole = Image.new("RGBA", (48, 64), (0, 0, 0, 0))
            hd = ImageDraw.Draw(hole)
            hd.rectangle([4, 4, 43, 59], fill=mix(C["parchment"], C["brown"], 0.3) + (255,), outline=C["brown"])
            hd.rectangle([22, 40, 25, 43], fill=C["brown"])
            hd.arc([16, 16, 31, 31], 180, 90, fill=C["brown"], width=4)
            hd.rectangle([22, 29, 25, 35], fill=C["brown"])
            c = hole
        put(front, c, cx, 157, a)
    # lupa
    f.line([276, 190, 296, 203], fill=INK, width=9)
    f.line([276, 190, 296, 203], fill=C["brown"], width=5)
    f.ellipse([246, 158, 282, 194], outline=INK, width=6)
    f.ellipse([248, 160, 280, 192], outline=C["gold"], width=3)
    f.arc([254, 166, 274, 186], 190, 260, fill=C["cream"], width=2)
    return back, front


# --- GALERIA (solo desarrollo) ------------------------------------------------

def gallery():
    back, d = layer()
    gradient(back, ["parchment", "skin", "amber"], 0, 150)
    d.rectangle([0, 150, W, H], fill=C["brown"])
    for y in range(158, H, 10):
        d.line([0, y, W, y], fill=C["maroon"])
    d.rectangle([20, 24, 84, 100], fill=C["sky"], outline=INK, width=3)
    d.line([52, 24, 52, 100], fill=INK, width=2)
    d.line([20, 62, 84, 62], fill=INK, width=2)
    front, f = layer()
    for x0, x1 in ((112, 90), (184, 206), (148, 148)):
        f.line([x0, 20, x1, 198], fill=INK, width=8)
        f.line([x0, 20, x1, 198], fill=C["amber"], width=4)
    f.rectangle([84, 38, 212, 146], fill=C["cream"], outline=INK, width=2)
    for i, s in enumerate("HSDC"):
        suit(f, s, 116 + (i % 2) * 64, 66 + (i // 2) * 50, 18, C[["red", "navy", "orange", "teal"][i]])
    f.rectangle([78, 146, 218, 153], fill=C["amber"], outline=INK)
    f.ellipse([222, 160, 276, 192], fill=C["parchment"], outline=INK)
    for x, y, col in ((234, 172, "red"), (246, 167, "gold"), (260, 170, "teal"), (264, 180, "blue")):
        disc(f, x, y, 4, C[col], INK)
    return back, front


# --- La mesa: fondo para elegir modalidad y tamaño ----------------------------

def table():
    back, d = layer()
    gradient(back, ["mint", "teal", "navy", "night"], value=lambda x, y: 0.22 + math.hypot((x - 148) * 0.72, y - 96) / 165)
    for x in range(0, W, 24):
        for y in range((x // 24 % 2) * 12, H, 24):
            p = back.getpixel((x, y))
            suit(d, "SHCD"[(x // 24 + y // 24) % 4], x, y, 5, mix(p, INK, 0.16))
    front, f = layer()
    for x, y, n, col in ((26, 194, 6, "magenta"), (44, 198, 3, "gold"), (270, 196, 5, "cyan"), (252, 200, 2, "red")):
        for i in range(n):
            top = y - i * 5
            f.ellipse([x - 13, top - 5, x + 13, top + 6], fill=INK)
            f.ellipse([x - 12, top - 6, x + 12, top + 4], fill=C[col], outline=INK)
            f.rectangle([x - 2, top + 2, x + 2, top + 4], fill=C["cream"])
        f.ellipse([x - 6, top - 4, x + 6, top + 1], outline=C["cream"])
    return back, front


SCENES = {"run": run, "arcade": arcade, "zen": zen, "versus": versus, "upgrades": upgrades,
          "records": records, "collection": collection, "gallery": gallery, "table": table}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, make in SCENES.items():
        back, front = make()
        back.save(OUT / f"{name}_back.png")
        front.save(OUT / f"{name}_front.png")
        print(name)
