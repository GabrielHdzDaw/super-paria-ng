#!/usr/bin/env python3
"""Genera el arte placeholder en pixel art de SuperParia.

Todo sale de la paleta de 20 colores definida abajo, a tamaño nativo (1x).
Ejecutar desde cualquier carpeta:

    python3 godot/tools/gen_placeholders.py

Sobrescribe godot/assets/art/placeholder/. Para cambiar un asset por arte
definitivo basta con dejar un PNG del mismo nombre y tamaño en esa carpeta
(y dejar de ejecutar este script).
"""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets" / "art" / "placeholder"

# --- Paleta "SuperParia 20" -------------------------------------------------
PALETTE = {
    "ink": "#140b1f",
    "night": "#261236",
    "plum": "#43185a",
    "violet": "#6e2f8a",
    "orchid": "#a74fb0",
    "magenta": "#e0468f",
    "pink": "#ff86b0",
    "red": "#d9363e",
    "orange": "#f2853a",
    "gold": "#ffcc4d",
    "cream": "#fff3d9",
    "parchment": "#e8d3a8",
    "stone": "#8b8579",
    "skin": "#f0b089",
    "brown": "#7a4632",
    "teal": "#22b5a5",
    "mint": "#8af0c8",
    "cyan": "#6fd6ff",
    "blue": "#3d5ad6",
    "navy": "#1c2466",
}


def rgb(name):
    h = PALETTE[name].lstrip("#")
    return tuple(int(h[i : i + 2], 16) for i in (0, 2, 4)) + (255,)


C = {k: rgb(k) for k in PALETTE}
CLEAR = (0, 0, 0, 0)

SUIT_COLOR = {"H": "red", "D": "red", "S": "ink", "C": "ink"}
# Colores de acento por palo (figuras, insignias)
SUIT_ACCENT = {
    "H": ("magenta", "pink"),
    "D": ("orange", "gold"),
    "S": ("violet", "orchid"),
    "C": ("teal", "mint"),
}

# --- Bitmaps de los palos ---------------------------------------------------
SUITS_7 = {
    "H": [
        ".XX.XX.",
        "XXXXXXX",
        "XXXXXXX",
        "XXXXXXX",
        ".XXXXX.",
        "..XXX..",
        "...X...",
    ],
    "D": [
        "...X...",
        "..XXX..",
        ".XXXXX.",
        "XXXXXXX",
        ".XXXXX.",
        "..XXX..",
        "...X...",
    ],
    "S": [
        "...X...",
        "..XXX..",
        ".XXXXX.",
        "XXXXXXX",
        "XXXXXXX",
        "...X...",
        "..XXX..",
    ],
    "C": [
        "..XXX..",
        "..XXX..",
        "XXXXXXX",
        "XXXXXXX",
        "XX.X.XX",
        "...X...",
        "..XXX..",
    ],
}

SUITS_5 = {
    "H": [".X.X.", "XXXXX", "XXXXX", ".XXX.", "..X.."],
    "D": ["..X..", ".XXX.", "XXXXX", ".XXX.", "..X.."],
    "S": ["..X..", ".XXX.", "XXXXX", "XXXXX", "..X.."],
    "C": [".XXX.", ".XXX.", "XXXXX", "XXXXX", "..X.."],
}

SUITS_11 = {
    "H": [
        "...........",
        "..XXX.XXX..",
        ".XXXXXXXXX.",
        "XXXXXXXXXXX",
        "XXXXXXXXXXX",
        "XXXXXXXXXXX",
        ".XXXXXXXXX.",
        "..XXXXXXX..",
        "...XXXXX...",
        "....XXX....",
        ".....X.....",
    ],
    "D": [
        ".....X.....",
        "....XXX....",
        "...XXXXX...",
        "..XXXXXXX..",
        ".XXXXXXXXX.",
        "XXXXXXXXXXX",
        ".XXXXXXXXX.",
        "..XXXXXXX..",
        "...XXXXX...",
        "....XXX....",
        ".....X.....",
    ],
    "S": [
        ".....X.....",
        "....XXX....",
        "...XXXXX...",
        "..XXXXXXX..",
        ".XXXXXXXXX.",
        "XXXXXXXXXXX",
        "XXXXXXXXXXX",
        ".XXX.X.XXX.",
        ".....X.....",
        "....XXX....",
        "...XXXXX...",
    ],
    "C": [
        "....XXX....",
        "...XXXXX...",
        "...XXXXX...",
        ".XX.XXX.XX.",
        "XXXXXXXXXXX",
        "XXXXXXXXXXX",
        ".XX..X..XX.",
        ".....X.....",
        "....XXX....",
        "...XXXXX...",
        "...........",
    ],
}


def bitmap(rows, color, outline=None):
    h, w = len(rows), len(rows[0])
    pad = 1 if outline else 0
    im = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), CLEAR)
    px = im.load()
    filled = {(x, y) for y, r in enumerate(rows) for x, ch in enumerate(r) if ch == "X"}
    if outline:
        for x, y in filled:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                px[x + pad + dx, y + pad + dy] = C[outline]
    for x, y in filled:
        px[x + pad, y + pad] = C[color]
    return im


def blit(dst, src, x, y):
    dst.alpha_composite(src, (x, y))


def rounded_rect(im, x0, y0, x1, y1, fill, outline=None, corner=2):
    """Rectángulo con esquinas recortadas en escalera (sin antialias)."""
    d = ImageDraw.Draw(im)
    d.rectangle([x0, y0, x1, y1], fill=fill, outline=outline)
    px = im.load()
    # recortar esquinas
    for i in range(corner):
        for j in range(corner - i):
            for cx, cy, sx, sy in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
                px[cx + sx * i, cy + sy * j] = CLEAR
    if outline and corner > 0:
        for cx, cy, sx, sy in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
            for i in range(corner):
                px[cx + sx * i, cy + sy * (corner - i)] = outline


# --- Cartas -----------------------------------------------------------------
CARD_W, CARD_H = 48, 64


def card_front():
    im = Image.new("RGBA", (CARD_W, CARD_H), CLEAR)
    rounded_rect(im, 0, 0, CARD_W - 1, CARD_H - 1, C["cream"], C["ink"])
    d = ImageDraw.Draw(im)
    # sombra interior abajo/derecha
    d.line([(2, CARD_H - 2), (CARD_W - 3, CARD_H - 2)], fill=C["parchment"])
    d.line([(CARD_W - 2, 2), (CARD_W - 2, CARD_H - 3)], fill=C["parchment"])
    # brillo arriba/izquierda
    d.line([(2, 1), (CARD_W - 3, 1)], fill=(255, 255, 255, 255))
    return im


def card_back():
    im = Image.new("RGBA", (CARD_W, CARD_H), CLEAR)
    rounded_rect(im, 0, 0, CARD_W - 1, CARD_H - 1, C["plum"], C["ink"])
    d = ImageDraw.Draw(im)
    px = im.load()
    # rejilla de rombos
    for y in range(3, CARD_H - 3):
        for x in range(3, CARD_W - 3):
            if (x + y) % 6 == 0 or (x - y) % 6 == 0:
                px[x, y] = C["violet"]
    # marco dorado interior
    d.rectangle([3, 3, CARD_W - 4, CARD_H - 4], outline=C["gold"])
    d.rectangle([4, 4, CARD_W - 5, CARD_H - 5], outline=C["ink"])
    # emblema central: rombo con "doble pareja"
    cx, cy = CARD_W // 2, CARD_H // 2
    for r in range(10, -1, -1):
        col = C["ink"] if r == 10 else (C["magenta"] if r > 6 else (C["gold"] if r > 3 else C["cream"]))
        d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=col)
    return im


def figure(suit, rank):
    """Retrato 30x36 de J/Q/K para el centro de la carta."""
    W, H = 30, 36
    im = Image.new("RGBA", (W, H), CLEAR)
    d = ImageDraw.Draw(im)
    dark, light = SUIT_ACCENT[suit]
    # fondo enmarcado
    d.rectangle([0, 0, W - 1, H - 1], fill=C[light], outline=C["ink"])
    d.rectangle([1, 1, W - 2, 3], fill=C[dark])
    cx = W // 2
    # cuerpo / túnica
    d.rectangle([4, 25, W - 5, H - 2], fill=C[dark], outline=C["ink"])
    d.line([(cx, 25), (cx, H - 2)], fill=C["gold"])
    blit(im, bitmap(SUITS_5[suit], SUIT_COLOR[suit] if suit in "HD" else "cream", "ink"), cx - 3, 27)
    # cuello
    d.rectangle([cx - 2, 22, cx + 1, 25], fill=C["skin"])
    # pelo largo (reina)
    if rank == "Q":
        d.rectangle([cx - 8, 10, cx + 7, 27], fill=C["brown"], outline=C["ink"])
    # cara
    d.rectangle([cx - 6, 9, cx + 5, 22], fill=C["skin"], outline=C["ink"])
    im.load()[cx - 6, 9] = CLEAR if rank != "Q" else C["brown"]
    # ojos y boca
    d.point([(cx - 3, 14), (cx + 2, 14)], fill=C["ink"])
    d.line([(cx - 2, 19), (cx + 1, 19)], fill=C["red"] if rank == "Q" else C["brown"])
    # barba (rey)
    if rank == "K":
        d.rectangle([cx - 6, 18, cx + 5, 24], fill=C["brown"], outline=C["ink"])
        d.line([(cx - 2, 19), (cx + 1, 19)], fill=C["ink"])
    # tocado
    if rank == "K":
        d.rectangle([cx - 7, 5, cx + 6, 9], fill=C["gold"], outline=C["ink"])
        for x in (cx - 7, cx - 1, cx + 5):
            d.rectangle([x, 2, x + 1, 5], fill=C["gold"], outline=C["ink"])
        d.point([(cx - 1, 7), (cx, 7)], fill=C["red"])
    elif rank == "Q":
        d.rectangle([cx - 5, 6, cx + 4, 8], fill=C["gold"], outline=C["ink"])
        d.rectangle([cx - 1, 3, cx, 6], fill=C["gold"], outline=C["ink"])
        d.point([(cx - 1, 4)], fill=C["cyan"])
    else:  # J: gorra con pluma
        d.rectangle([cx - 7, 6, cx + 6, 10], fill=C[dark], outline=C["ink"])
        d.line([(cx + 4, 6), (cx + 9, 1)], fill=C["cream"])
        d.line([(cx + 5, 6), (cx + 10, 1)], fill=C["cream"])
        d.rectangle([cx - 8, 10, cx + 7, 10], fill=C["ink"])
    return im


def badge(kind):
    """Insignias 9x9 de cartas especiales."""
    im = Image.new("RGBA", (9, 9), CLEAR)
    d = ImageDraw.Draw(im)
    if kind == "gold":
        d.polygon([(4, 0), (5, 3), (8, 3), (6, 5), (7, 8), (4, 6), (1, 8), (2, 5), (0, 3), (3, 3)], fill=C["gold"], outline=C["ink"])
    elif kind == "glass":
        d.polygon([(4, 0), (8, 4), (4, 8), (0, 4)], fill=C["cyan"], outline=C["ink"])
        d.point([(3, 2), (2, 3)], fill=(255, 255, 255, 255))
    elif kind == "clock":
        d.ellipse([0, 0, 8, 8], fill=C["cream"], outline=C["ink"])
        d.line([(4, 2), (4, 4), (6, 4)], fill=C["ink"])
    elif kind == "bomb":
        d.ellipse([0, 2, 7, 8], fill=C["ink"])
        d.point([(2, 4)], fill=C["stone"])
        d.line([(5, 2), (7, 0)], fill=C["orange"])
        d.point([(8, 0)], fill=C["gold"])
    return im


def chip():
    im = Image.new("RGBA", (9, 9), CLEAR)
    d = ImageDraw.Draw(im)
    d.ellipse([0, 0, 8, 8], fill=C["gold"], outline=C["ink"])
    d.ellipse([2, 2, 6, 6], outline=C["orange"])
    d.point([(2, 1), (1, 2)], fill=C["cream"])
    return im


def clock_frames(n=8):
    """Cronómetro 11x12 con la aguja girando (n frames en tira)."""
    import math

    sheet = Image.new("RGBA", (11 * n, 12), CLEAR)
    for f in range(n):
        im = Image.new("RGBA", (11, 12), CLEAR)
        d = ImageDraw.Draw(im)
        d.rectangle([4, 0, 6, 1], fill=C["ink"])
        d.ellipse([0, 1, 10, 11], fill=C["cream"], outline=C["ink"])
        a = f / n * 2 * math.pi
        ex = round(5 + 3 * math.sin(a))
        ey = round(6 - 3 * math.cos(a))
        d.line([(5, 6), (ex, ey)], fill=C["red"])
        d.point([(5, 6)], fill=C["ink"])
        sheet.alpha_composite(im, (11 * f, 0))
    return sheet


def joker_frame(rarity):
    border = {"common": "teal", "uncommon": "blue", "rare": "magenta"}[rarity]
    im = Image.new("RGBA", (CARD_W, CARD_H), CLEAR)
    rounded_rect(im, 0, 0, CARD_W - 1, CARD_H - 1, C["night"], C["ink"])
    d = ImageDraw.Draw(im)
    d.rectangle([2, 2, CARD_W - 3, CARD_H - 3], outline=C[border])
    d.rectangle([3, 3, CARD_W - 4, CARD_H - 4], outline=C[border])
    # ventana para el icono del comodín
    d.rectangle([7, 8, CARD_W - 8, 38], fill=C["plum"], outline=C["ink"])
    # gema de rareza
    gem = {"common": 1, "uncommon": 2, "rare": 3}[rarity]
    for i in range(gem):
        x = CARD_W // 2 - (gem * 5) // 2 + i * 5
        d.polygon([(x + 2, 44), (x + 4, 46), (x + 2, 48), (x, 46)], fill=C[border], outline=C["ink"])
    return im


def panel():
    """Panel 9-slice 24x24: el marco blanco grueso de SuperParia."""
    im = Image.new("RGBA", (24, 24), CLEAR)
    rounded_rect(im, 0, 0, 23, 23, C["cream"], C["ink"], corner=3)
    d = ImageDraw.Draw(im)
    d.rectangle([4, 4, 19, 19], fill=C["night"], outline=C["ink"])
    return im


def button(state):
    fills = {
        "normal": ("magenta", "pink", "plum"),
        "hover": ("pink", "cream", "magenta"),
        "pressed": ("plum", "magenta", "ink"),
        "disabled": ("stone", "parchment", "night"),
    }[state]
    face, hi, shadow = fills
    im = Image.new("RGBA", (16, 16), CLEAR)
    top = 2 if state == "pressed" else 0
    rounded_rect(im, 0, 0, 15, 15, C[shadow], C["ink"])
    rounded_rect(im, 0, top, 15, 12 + top if top else 12, C[face], C["ink"])
    d = ImageDraw.Draw(im)
    d.line([(2, top + 1), (13, top + 1)], fill=C[hi])
    return im


def palette_png():
    names = list(PALETTE)
    strip = Image.new("RGBA", (len(names), 1))
    swatch = Image.new("RGBA", (len(names) * 16, 16))
    for i, n in enumerate(names):
        strip.putpixel((i, 0), C[n])
        ImageDraw.Draw(swatch).rectangle([i * 16, 0, i * 16 + 15, 15], fill=C[n])
    return strip, swatch



# --- Iconos de comodines, mejoras y jefes (30x26) ------------------------------
IW, IH = 30, 26


def _icon():
    im = Image.new("RGBA", (IW, IH), CLEAR)
    return im, ImageDraw.Draw(im)


def _suit_big(im, suit, x, y, color=None, outline="ink"):
    blit(im, bitmap(SUITS_11[suit], color or SUIT_COLOR[suit], outline), x, y)


def _coin(d, x, y, r=4):
    d.ellipse([x - r, y - r, x + r, y + r], fill=C["gold"], outline=C["ink"])
    d.point([(x - 1, y - r + 2)], fill=C["cream"])


def _clock(d, x, y, r=7):
    d.ellipse([x - r, y - r, x + r, y + r], fill=C["cream"], outline=C["ink"])
    d.line([(x, y - r + 2), (x, y), (x + r - 3, y)], fill=C["red"])


def _plus(d, x, y, col="mint"):
    d.rectangle([x - 1, y - 3, x + 1, y + 3], fill=C[col], outline=None)
    d.rectangle([x - 3, y - 1, x + 3, y + 1], fill=C[col])


def icon(name):
    im, d = _icon()
    if name == "burning_heart":
        for i, col in enumerate(["red", "orange", "gold"]):
            d.polygon([(8 + i * 5, 14), (10 + i * 5, 2 + i * 2), (13 + i * 5, 14)], fill=C[col])
        _suit_big(im, "H", 9, 12)
    elif name == "royal_court":
        d.polygon([(4, 20), (4, 8), (10, 14), (15, 4), (20, 14), (26, 8), (26, 20)], fill=C["gold"], outline=C["ink"])
        d.rectangle([4, 20, 26, 23], fill=C["gold"], outline=C["ink"])
        for x, col in ((9, "red"), (15, "cyan"), (21, "red")):
            d.point([(x, 21), (x + 1, 21)], fill=C[col])
    elif name == "small_change":
        for (x, y) in ((9, 18), (16, 14), (22, 19), (13, 8)):
            _coin(d, x, y)
    elif name == "gold_rush":
        _suit_big(im, "D", 3, 4)
        _coin(d, 21, 9)
        _coin(d, 23, 18)
    elif name == "momentum":
        for ox in (3, 11, 19):
            d.polygon([(ox, 5), (ox + 7, 13), (ox, 21), (ox + 3, 13)], fill=C["cyan"], outline=C["ink"])
    elif name == "hourglass":
        d.rectangle([8, 2, 22, 4], fill=C["brown"], outline=C["ink"])
        d.rectangle([8, 21, 22, 23], fill=C["brown"], outline=C["ink"])
        d.polygon([(10, 5), (20, 5), (15, 13), (20, 20), (10, 20), (15, 13)], fill=C["cream"], outline=C["ink"])
        d.polygon([(12, 20), (18, 20), (15, 16)], fill=C["gold"])
        d.polygon([(12, 6), (18, 6), (15, 10)], fill=C["gold"])
    elif name == "calm_mind":
        d.ellipse([5, 3, 25, 23], fill=C["mint"], outline=C["ink"])
        d.line([(9, 12), (13, 12)], fill=C["ink"])
        d.line([(17, 12), (21, 12)], fill=C["ink"])
        d.line([(12, 17), (18, 17)], fill=C["ink"])
    elif name == "pickpocket":
        d.polygon([(8, 9), (22, 9), (25, 23), (5, 23)], fill=C["brown"], outline=C["ink"])
        d.rectangle([12, 4, 18, 9], fill=C["brown"], outline=C["ink"])
        _coin(d, 15, 16, 3)
    elif name == "elephant_memory":
        d.ellipse([3, 4, 13, 18], fill=C["stone"], outline=C["ink"])
        d.ellipse([9, 3, 23, 17], fill=C["stone"], outline=C["ink"])
        d.rectangle([17, 13, 20, 23], fill=C["stone"], outline=C["ink"])
        d.point([(18, 8)], fill=C["ink"])
    elif name == "clairvoyant":
        d.polygon([(2, 13), (15, 4), (28, 13), (15, 22)], fill=C["cream"], outline=C["ink"])
        d.ellipse([10, 8, 20, 18], fill=C["orchid"], outline=C["ink"])
        d.rectangle([14, 12, 16, 14], fill=C["ink"])
        d.point([(13, 10)], fill=C["cream"])
    elif name == "greed":
        for i in range(4):
            d.ellipse([7, 18 - i * 4, 23, 23 - i * 4], fill=C["gold"], outline=C["ink"])
        d.text((24, 1), "x", fill=C["magenta"])
    elif name == "piggy_bank":
        d.ellipse([4, 6, 24, 21], fill=C["pink"], outline=C["ink"])
        d.rectangle([7, 20, 9, 23], fill=C["pink"], outline=C["ink"])
        d.rectangle([18, 20, 20, 23], fill=C["pink"], outline=C["ink"])
        d.rectangle([23, 11, 26, 15], fill=C["pink"], outline=C["ink"])
        d.line([(12, 7), (16, 7)], fill=C["ink"])
        d.point([(20, 11)], fill=C["ink"])
    elif name == "bargain_hunter":
        d.polygon([(3, 13), (11, 4), (26, 4), (26, 22), (11, 22)], fill=C["gold"], outline=C["ink"])
        d.ellipse([7, 11, 10, 14], fill=C["night"])
        d.text((13, 8), "%", fill=C["ink"])
    elif name == "second_chance":
        _suit_big(im, "H", 2, 6, "pink")
        _plus(d, 22, 13)
    elif name == "four_leaf_clover":
        for (x, y) in ((10, 4), (16, 4), (10, 10), (16, 10)):
            d.ellipse([x - 4, y - 1, x + 4, y + 7], fill=C["teal"], outline=C["ink"])
        d.line([(15, 16), (19, 24)], fill=C["teal"])
    # mejoras
    elif name == "extra_pocket":
        d.rectangle([5, 6, 25, 22], fill=C["blue"], outline=C["ink"])
        d.line([(5, 11), (25, 11)], fill=C["ink"])
        _plus(d, 15, 17, "gold")
    elif name == "second_wind":
        for y, w in ((7, 18), (13, 22), (19, 14)):
            d.line([(4, y), (4 + w, y)], fill=C["cyan"])
            d.point([(4 + w + 1, y - 1)], fill=C["cyan"])
    elif name == "sharp_eye":
        d.polygon([(2, 13), (15, 6), (28, 13), (15, 20)], fill=C["cream"], outline=C["ink"])
        d.ellipse([11, 9, 19, 17], fill=C["cyan"], outline=C["ink"])
        d.point([(15, 13)], fill=C["ink"])
    elif name == "thick_skin":
        d.polygon([(15, 2), (26, 6), (24, 17), (15, 24), (6, 17), (4, 6)], fill=C["stone"], outline=C["ink"])
        d.polygon([(15, 6), (21, 8), (20, 15), (15, 19)], fill=C["parchment"])
    elif name == "golden_touch":
        d.rectangle([9, 9, 21, 23], fill=C["gold"], outline=C["ink"])
        for x in (9, 12, 15, 18):
            d.rectangle([x, 3, x + 2, 10], fill=C["gold"], outline=C["ink"])
    elif name == "shopaholic":
        d.polygon([(5, 9), (25, 9), (23, 23), (7, 23)], fill=C["magenta"], outline=C["ink"])
        d.arc([10, 3, 20, 13], 180, 360, fill=C["ink"])
    elif name == "compound_interest":
        for i in range(4):
            d.rectangle([4 + i * 6, 20 - i * 5, 8 + i * 6, 23], fill=C["mint"], outline=C["ink"])
    elif name == "combo_master":
        d.text((5, 8), "x8", fill=C["gold"])
        d.text((6, 9), "x8", fill=C["magenta"])
    # jefes
    elif name == "shuffler":
        d.rectangle([3, 5, 13, 19], fill=C["cream"], outline=C["ink"])
        d.rectangle([16, 7, 26, 21], fill=C["plum"], outline=C["ink"])
        d.line([(8, 23), (22, 23)], fill=C["red"])
        d.line([(8, 2), (22, 2)], fill=C["red"])
    elif name == "broken_clock":
        _clock(d, 15, 13, 10)
        d.line([(9, 4), (13, 12), (11, 16), (16, 23)], fill=C["ink"])
    elif name == "fog":
        for y, col in ((6, "stone"), (12, "parchment"), (18, "stone")):
            d.ellipse([2, y - 3, 16, y + 3], fill=C[col])
            d.ellipse([12, y - 2, 28, y + 4], fill=C[col])
    elif name == "two_faced":
        d.rectangle([5, 4, 14, 22], fill=C["red"], outline=C["ink"])
        d.rectangle([15, 4, 24, 22], fill=C["ink"], outline=C["ink"])
        d.point([(10, 10), (19, 10)], fill=C["cream"])
        d.line([(8, 17), (12, 17)], fill=C["cream"])
        d.line([(17, 17), (21, 17)], fill=C["cream"])
    elif name == "mirror":
        d.ellipse([6, 2, 24, 24], fill=C["cyan"], outline=C["ink"])
        d.line([(15, 3), (15, 23)], fill=C["cream"])
        d.line([(10, 7), (13, 10)], fill=C["cream"])
    return im


JOKER_IDS = ["burning_heart", "royal_court", "small_change", "gold_rush", "momentum", "hourglass",
             "calm_mind", "pickpocket", "elephant_memory", "clairvoyant", "greed", "piggy_bank",
             "bargain_hunter", "second_chance", "four_leaf_clover"]
BUFF_IDS = ["extra_pocket", "second_wind", "sharp_eye", "thick_skin", "golden_touch", "shopaholic",
            "compound_interest", "combo_master"]
BOSS_IDS = ["shuffler", "broken_clock", "fog", "two_faced", "mirror"]


def buff_frame():
    im = Image.new("RGBA", (CARD_W, CARD_H), CLEAR)
    rounded_rect(im, 0, 0, CARD_W - 1, CARD_H - 1, C["night"], C["ink"])
    d = ImageDraw.Draw(im)
    d.rectangle([2, 2, CARD_W - 3, CARD_H - 3], outline=C["gold"])
    d.rectangle([7, 8, CARD_W - 8, 38], fill=C["navy"], outline=C["ink"])
    d.polygon([(24, 43), (26, 47), (30, 47), (27, 50), (28, 54), (24, 52), (20, 54), (21, 50), (18, 47), (22, 47)], fill=C["gold"], outline=C["ink"])
    return im


def main():
    for sub in ("cards", "suits", "figures", "icons", "jokers", "ui", "jokers/icons", "bosses"):
        (OUT / sub).mkdir(parents=True, exist_ok=True)

    card_front().save(OUT / "cards" / "card_front.png")
    card_back().save(OUT / "cards" / "card_back.png")
    for s in "HDSC":
        bitmap(SUITS_5[s], SUIT_COLOR[s]).save(OUT / "suits" / f"{s}_5.png")
        bitmap(SUITS_7[s], SUIT_COLOR[s]).save(OUT / "suits" / f"{s}_7.png")
        bitmap(SUITS_11[s], SUIT_COLOR[s]).save(OUT / "suits" / f"{s}_11.png")
        for r in "JQK":
            figure(s, r).save(OUT / "figures" / f"{s}{r}.png")
    for k in ("gold", "glass", "clock", "bomb"):
        badge(k).save(OUT / "icons" / f"badge_{k}.png")
    chip().save(OUT / "icons" / "chip.png")
    clock_frames().save(OUT / "icons" / "clock_strip.png")
    for r in ("common", "uncommon", "rare"):
        joker_frame(r).save(OUT / "jokers" / f"joker_{r}.png")
    for j in JOKER_IDS + BUFF_IDS:
        icon(j).save(OUT / "jokers" / "icons" / f"{j}.png")
    for b in BOSS_IDS:
        icon(b).save(OUT / "bosses" / f"{b}.png")
    buff_frame().save(OUT / "jokers" / "buff.png")
    panel().save(OUT / "ui" / "panel.png")
    for st in ("normal", "hover", "pressed", "disabled"):
        button(st).save(OUT / "ui" / f"button_{st}.png")
    strip, swatch = palette_png()
    strip.save(OUT / "palette.png")
    swatch.save(OUT / "palette_swatch.png")
    print("OK ->", OUT)


if __name__ == "__main__":
    main()
