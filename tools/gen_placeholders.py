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

from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent.parent / "assets" / "art" / "placeholder"

# --- Paleta "SuperParia 24" -------------------------------------------------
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
    # v0.3: sombras y brillos para dar volumen
    "maroon": "#8a1c3c",
    "dusk": "#3d2a52",
    "amber": "#c9762a",
    "sky": "#c4f0ff",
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
    elif name == "lucky_seven":
        d.polygon([(6, 3), (24, 3), (24, 7), (15, 24), (10, 24), (18, 8), (6, 8)], fill=C["gold"], outline=C["ink"])
        d.line([(7, 4), (22, 4)], fill=C["cream"])
        d.point([(4, 20), (26, 14), (5, 12)], fill=C["cream"])
    elif name == "night_owl":
        d.ellipse([4, 3, 26, 25], fill=C["navy"], outline=C["ink"])
        d.polygon([(5, 6), (8, 1), (11, 5)], fill=C["navy"], outline=C["ink"])
        d.polygon([(19, 5), (22, 1), (25, 6)], fill=C["navy"], outline=C["ink"])
        for cx in (10, 20):
            d.ellipse([cx - 4, 8, cx + 4, 16], fill=C["gold"], outline=C["ink"])
            d.rectangle([cx - 1, 11, cx, 13], fill=C["ink"])
        d.polygon([(14, 15), (16, 15), (15, 19)], fill=C["orange"])
    elif name == "twin_flames":
        for ox, col in ((8, "red"), (20, "magenta")):
            d.polygon([(ox - 6, 24), (ox - 5, 12), (ox - 1, 15), (ox, 3), (ox + 3, 12), (ox + 6, 9), (ox + 6, 24)], fill=C[col], outline=C["ink"])
            d.polygon([(ox - 3, 24), (ox - 1, 16), (ox + 1, 19), (ox + 3, 24)], fill=C["gold"])
    elif name == "fortune_teller":
        d.ellipse([6, 2, 24, 20], fill=C["cyan"], outline=C["ink"])
        d.ellipse([9, 5, 15, 11], fill=C["sky"])
        d.point([(17, 13), (13, 15)], fill=C["cream"])
        d.polygon([(7, 25), (9, 19), (21, 19), (23, 25)], fill=C["brown"], outline=C["ink"])
    elif name == "insurance":
        d.polygon([(15, 2), (26, 6), (24, 17), (15, 25), (6, 17), (4, 6)], fill=C["blue"], outline=C["ink"])
        d.rectangle([13, 8, 17, 20], fill=C["cream"])
        d.rectangle([9, 12, 21, 16], fill=C["cream"])
    elif name == "pawn_shop":
        d.line([(4, 3), (26, 3)], fill=C["stone"])
        for (x, y) in ((8, 13), (22, 13), (15, 20)):
            d.line([(x, 3), (x, y - 4)], fill=C["stone"])
            _coin(d, x, y, 4)
    elif name == "alchemist":
        d.rectangle([12, 2, 18, 9], fill=C["cream"], outline=C["ink"])
        d.polygon([(12, 9), (18, 9), (26, 24), (4, 24)], fill=C["cream"], outline=C["ink"])
        d.polygon([(8, 17), (22, 17), (25, 23), (5, 23)], fill=C["mint"])
        d.point([(12, 20), (17, 19), (15, 14)], fill=C["cream"])
        d.rectangle([11, 1, 19, 2], fill=C["brown"])
    elif name == "snowball":
        d.ellipse([3, 3, 27, 25], fill=C["cream"], outline=C["ink"])
        d.arc([3, 3, 27, 25], 20, 160, fill=C["sky"], width=3)
        d.point([(9, 8), (10, 7)], fill=(255, 255, 255, 255))
        d.point([(18, 9), (13, 14), (20, 16)], fill=C["sky"])
    elif name == "boss_hunter":
        for r, col in ((11, "red"), (8, "cream"), (5, "red"), (2, "cream")):
            d.ellipse([15 - r, 13 - r, 15 + r, 13 + r], fill=C[col], outline=C["ink"] if r == 11 else None)
        d.line([(22, 4), (15, 13)], fill=C["brown"])
        d.polygon([(22, 2), (27, 3), (24, 7)], fill=C["stone"])
    elif name == "midas":
        d.rectangle([8, 11, 22, 24], fill=C["gold"], outline=C["ink"])
        for i, x in enumerate((8, 12, 16, 19)):
            d.rectangle([x, 3 + (i % 2) * 2, x + 3, 12], fill=C["gold"], outline=C["ink"])
        d.polygon([(22, 15), (27, 10), (28, 13), (23, 20)], fill=C["gold"], outline=C["ink"])
        d.point([(10, 14), (14, 6)], fill=C["cream"])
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
             "bargain_hunter", "second_chance", "four_leaf_clover",
             "lucky_seven", "night_owl", "twin_flames", "fortune_teller", "insurance", "pawn_shop",
             "alchemist", "snowball", "boss_hunter", "midas"]
BUFF_IDS = ["extra_pocket", "second_wind", "sharp_eye", "thick_skin", "golden_touch", "shopaholic",
            "compound_interest", "combo_master"]
BOSS_IDS = ["shuffler", "broken_clock", "fog", "two_faced", "mirror"]
SPECIAL_IDS = ["gold", "glass", "clock", "bomb", "steel", "lucky", "frozen"]


def buff_frame():
    im = Image.new("RGBA", (CARD_W, CARD_H), CLEAR)
    rounded_rect(im, 0, 0, CARD_W - 1, CARD_H - 1, C["night"], C["ink"])
    d = ImageDraw.Draw(im)
    d.rectangle([2, 2, CARD_W - 3, CARD_H - 3], outline=C["gold"])
    d.rectangle([7, 8, CARD_W - 8, 38], fill=C["navy"], outline=C["ink"])
    d.polygon([(24, 43), (26, 47), (30, 47), (27, 50), (28, 54), (24, 52), (20, 54), (21, 50), (18, 47), (22, 47)], fill=C["gold"], outline=C["ink"])
    return im


# =============================================================================
# v0.3: más detalle (sombreado automático, cartas y figuras nuevas)
# =============================================================================

# color -> sombra y color -> brillo, siempre dentro de la paleta
SHADE = {
    "gold": "amber", "amber": "brown", "cream": "parchment", "parchment": "stone",
    "red": "maroon", "pink": "magenta", "magenta": "maroon", "orange": "amber",
    "cyan": "blue", "sky": "cyan", "mint": "teal", "teal": "navy", "blue": "navy",
    "violet": "plum", "orchid": "violet", "stone": "dusk", "skin": "amber",
    "brown": "maroon", "plum": "night", "navy": "ink", "night": "ink", "dusk": "ink",
    "maroon": "ink", "ink": "dusk",
}
LIGHT = {
    "gold": "cream", "amber": "gold", "cream": "cream", "parchment": "cream",
    "red": "pink", "maroon": "red", "pink": "cream", "magenta": "pink", "orange": "gold",
    "cyan": "sky", "sky": "cream", "mint": "cream", "teal": "mint", "blue": "cyan",
    "violet": "orchid", "plum": "violet", "orchid": "pink", "stone": "parchment",
    "skin": "cream", "brown": "orange", "navy": "blue", "night": "plum", "dusk": "stone",
    "ink": "dusk",
}
_BY_RGB = {v: k for k, v in C.items()}


def _name(px):
    return _BY_RGB.get(tuple(px[:3]) + (255,))


def polish(im, outline=True, shade=True, light=True):
    """Contorno tinta + sombra abajo/derecha + brillo arriba/izquierda."""
    im = im.copy()
    w, h = im.size
    src = im.load()
    opaque = lambda x, y: 0 <= x < w and 0 <= y < h and src[x, y][3] > 0
    snap = [[src[x, y] for y in range(h)] for x in range(w)]
    out = im.load()
    for x in range(w):
        for y in range(h):
            p = snap[x][y]
            if p[3] == 0:
                continue
            n = _name(p)
            if n is None or n == "ink":
                continue
            below = y + 1 < h and snap[x][y + 1][3] > 0 and _name(snap[x][y + 1]) not in (None, "ink") and _name(snap[x][y + 1]) == n
            right = x + 1 < w and snap[x + 1][y][3] > 0 and _name(snap[x + 1][y]) == n
            above = y > 0 and snap[x][y - 1][3] > 0 and _name(snap[x][y - 1]) == n
            left = x > 0 and snap[x - 1][y][3] > 0 and _name(snap[x - 1][y]) == n
            if shade and (not below) and n in SHADE and above:
                out[x, y] = C[SHADE[n]]
            elif shade and (not right) and n in SHADE and left and below:
                out[x, y] = C[SHADE[n]]
            elif light and (not above) and (not left) and n in LIGHT and below and right:
                out[x, y] = C[LIGHT[n]]
    if outline:
        res = Image.new("RGBA", (w + 2, h + 2), CLEAR)
        res.alpha_composite(im, (1, 1))
        rp = res.load()
        for x in range(w + 2):
            for y in range(h + 2):
                if rp[x, y][3] > 0:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < w + 2 and 0 <= yy < h + 2 and rp[xx, yy][3] > 0 and rp[xx, yy] != C["ink"]:
                        rp[x, y] = C["ink"]
                        break
        return res.crop((1, 1, w + 1, h + 1)) if w > 20 else res
    return im


def shaded_suit(rows, suit):
    base = SUIT_COLOR[suit]
    if base == "ink":
        im = bitmap(rows, "ink")
        px = im.load()
        w, h = im.size
        # brillo dusk arriba a la izquierda en los palos negros
        for y in range(h):
            for x in range(w):
                if px[x, y][3] and (y == 0 or px[x, y - 1][3] == 0) and (x == 0 or px[x - 1, y][3] == 0):
                    px[x, y] = C["dusk"]
                    if x + 1 < w and px[x + 1, y][3]:
                        px[x + 1, y] = C["dusk"]
                    break
        return im
    return polish(bitmap(rows, base), outline=False)


def card_front_v2():
    im = Image.new("RGBA", (CARD_W, CARD_H), CLEAR)
    rounded_rect(im, 0, 0, CARD_W - 1, CARD_H - 1, C["cream"], C["ink"])
    d = ImageDraw.Draw(im)
    px = im.load()
    # textura de papel: puntitos regulares muy suaves
    for y in range(3, CARD_H - 3):
        for x in range(3, CARD_W - 3):
            if (x * 7 + y * 13) % 29 == 0:
                px[x, y] = C["parchment"]
    # filete interior con esquinas en escalera
    d.rectangle([2, 2, CARD_W - 3, CARD_H - 3], outline=C["parchment"])
    for cx, cy, sx, sy in ((2, 2, 1, 1), (CARD_W - 3, 2, -1, 1), (2, CARD_H - 3, 1, -1), (CARD_W - 3, CARD_H - 3, -1, -1)):
        px[cx, cy] = C["cream"]
        px[cx + sx, cy + sy] = C["parchment"]
    d.line([(2, CARD_H - 2), (CARD_W - 3, CARD_H - 2)], fill=C["parchment"])
    d.line([(CARD_W - 2, 2), (CARD_W - 2, CARD_H - 3)], fill=C["parchment"])
    d.line([(2, 1), (CARD_W - 3, 1)], fill=(255, 255, 255, 255))
    d.line([(1, 2), (1, CARD_H - 4)], fill=(255, 255, 255, 255))
    return im


def _mono(d, x, y, text, col):
    """Letras de 3x5 para el monograma."""
    glyphs = {
        "S": ["XXX", "X..", "XXX", "..X", "XXX"],
        "P": ["XXX", "X.X", "XXX", "X..", "X.."],
    }
    for ch in text:
        for j, row in enumerate(glyphs[ch]):
            for i, c in enumerate(row):
                if c == "X":
                    d.point([(x + i, y + j)], fill=col)
        x += 4


def card_back_v2():
    im = Image.new("RGBA", (CARD_W, CARD_H), CLEAR)
    rounded_rect(im, 0, 0, CARD_W - 1, CARD_H - 1, C["plum"], C["ink"])
    d = ImageDraw.Draw(im)
    px = im.load()
    # celosía de rombos a dos tonos con puntos dorados en los cruces
    for y in range(5, CARD_H - 5):
        for x in range(5, CARD_W - 5):
            a, b = (x + y) % 8, (x - y) % 8
            if a == 0 or b == 0:
                px[x, y] = C["violet"]
            elif ((x + y) // 8 + (x - y) // 8) % 2 == 0:
                px[x, y] = C["night"]
            if a == 0 and b == 0:
                px[x, y] = C["gold"]
    # marco doble dorado
    d.rectangle([2, 2, CARD_W - 3, CARD_H - 3], outline=C["amber"])
    d.rectangle([3, 3, CARD_W - 4, CARD_H - 4], outline=C["gold"])
    d.rectangle([4, 4, CARD_W - 5, CARD_H - 5], outline=C["ink"])
    # adornos de esquina
    for cx, cy, sx, sy in ((5, 5, 1, 1), (CARD_W - 6, 5, -1, 1), (5, CARD_H - 6, 1, -1), (CARD_W - 6, CARD_H - 6, -1, -1)):
        for i in range(4):
            px[cx + sx * i, cy] = C["gold"]
            px[cx, cy + sy * i] = C["gold"]
        px[cx + sx, cy + sy] = C["magenta"]
    # medallón central
    cx, cy = CARD_W // 2, CARD_H // 2
    d.ellipse([cx - 11, cy - 13, cx + 10, cy + 12], fill=C["ink"])
    d.ellipse([cx - 10, cy - 12, cx + 9, cy + 11], fill=C["magenta"])
    d.ellipse([cx - 8, cy - 10, cx + 7, cy + 9], fill=C["gold"])
    d.ellipse([cx - 7, cy - 9, cx + 6, cy + 8], fill=C["plum"])
    d.arc([cx - 7, cy - 9, cx + 6, cy + 8], 200, 290, fill=C["orchid"])
    _mono(d, cx - 4, cy - 3, "SP", C["cream"])
    d.point([(cx - 9, cy - 6), (cx - 8, cy - 8)], fill=C["pink"])
    return im


def _half_figure(suit, rank):
    """Mitad superior (28 x 23) de una figura de baraja de doble cabeza."""
    W, H = 28, 23
    im = Image.new("RGBA", (W, H), CLEAR)
    d = ImageDraw.Draw(im)
    dark, light = SUIT_ACCENT[suit]
    # fondo con rayas diagonales
    d.rectangle([0, 0, W - 1, H - 1], fill=C[light])
    px = im.load()
    for y in range(H):
        for x in range(W):
            if (x + y) % 5 == 0:
                px[x, y] = C["cream"]
    cx = W // 2
    # túnica con ribetes
    d.polygon([(2, H - 1), (5, 15), (cx - 3, 14), (cx + 2, 14), (W - 6, 15), (W - 3, H - 1)], fill=C[dark])
    d.line([(cx - 1, 15), (cx - 1, H - 1)], fill=C["gold"])
    d.line([(cx, 15), (cx, H - 1)], fill=C["gold"])
    d.line([(5, 16), (W - 6, 16)], fill=C["gold"])
    for x in range(6, W - 6, 3):
        d.point([(x, 18)], fill=C["cream"])
    blit(im, bitmap(SUITS_5[suit], "cream" if SUIT_COLOR[suit] == "ink" else "red", "ink"), cx - 7, 17)
    # pelo largo (reina) detrás
    if rank == "Q":
        d.rectangle([cx - 7, 5, cx + 6, 16], fill=C["brown"])
        d.line([(cx - 7, 8), (cx - 7, 15)], fill=C["maroon"])
    # cara
    d.rectangle([cx - 5, 5, cx + 4, 14], fill=C["skin"])
    d.line([(cx + 4, 6), (cx + 4, 14)], fill=C["amber"])
    d.point([(cx - 3, 9), (cx + 2, 9)], fill=C["ink"])
    d.point([(cx - 3, 8), (cx + 2, 8)], fill=C["brown"])
    d.point([(cx - 1, 11)], fill=C["amber"])
    d.point([(cx - 4, 11), (cx + 3, 11)], fill=C["pink"])
    if rank == "K":
        d.rectangle([cx - 5, 12, cx + 4, 16], fill=C["brown"])
        d.line([(cx - 2, 12), (cx + 1, 12)], fill=C["maroon"])
        d.point([(cx - 4, 15), (cx + 3, 15)], fill=C["maroon"])
        # corona
        d.rectangle([cx - 6, 2, cx + 5, 4], fill=C["gold"])
        for x in (cx - 6, cx - 1, cx + 4):
            d.rectangle([x, 0, x + 1, 2], fill=C["gold"])
        d.line([(cx - 6, 4), (cx + 5, 4)], fill=C["amber"])
        d.point([(cx - 3, 3), (cx + 2, 3)], fill=C["red"])
        d.point([(cx - 1, 3), (cx, 3)], fill=C["cyan"])
        # espada
        d.line([(3, 1), (3, 13)], fill=C["cream"])
        d.line([(4, 1), (4, 13)], fill=C["stone"])
        d.line([(1, 13), (6, 13)], fill=C["gold"])
        d.line([(3, 14), (4, 14)], fill=C["brown"])
    elif rank == "Q":
        d.line([(cx - 2, 14), (cx + 1, 14)], fill=C["red"])
        d.point([(cx - 1, 13)], fill=C["red"])
        # diadema
        d.rectangle([cx - 5, 3, cx + 4, 4], fill=C["gold"])
        d.rectangle([cx - 1, 1, cx, 3], fill=C["gold"])
        d.point([(cx - 1, 2)], fill=C["sky"])
        d.point([(cx - 4, 3), (cx + 3, 3)], fill=C["cream"])
        # flor
        d.line([(W - 4, 6), (W - 4, 14)], fill=C["teal"])
        d.point([(W - 5, 10)], fill=C["mint"])
        d.rectangle([W - 6, 3, W - 2, 6], fill=C["pink"])
        d.point([(W - 4, 4)], fill=C["gold"])
    else:  # J
        d.line([(cx - 2, 13), (cx + 1, 13)], fill=C["brown"])
        d.point([(cx - 3, 12), (cx + 2, 12)], fill=C["brown"])
        d.rectangle([cx - 5, 4, cx + 4, 5], fill=C["brown"])
        # gorra con pluma
        d.rectangle([cx - 6, 1, cx + 5, 4], fill=C[dark])
        d.line([(cx - 7, 4), (cx + 6, 4)], fill=C["ink"])
        d.line([(cx - 5, 2), (cx + 3, 2)], fill=C[light])
        d.line([(cx + 4, 1), (cx + 9, -2)], fill=C["cream"])
        d.line([(cx + 5, 2), (cx + 10, -1)], fill=C["sky"])
        # alabarda
        d.line([(W - 4, 0), (W - 4, 14)], fill=C["brown"])
        d.polygon([(W - 6, 1), (W - 3, 0), (W - 2, 3), (W - 4, 4)], fill=C["stone"])
    return im


def figure_v2(suit, rank):
    """Figura de doble cabeza 28 x 47, con marco y la mitad inferior girada."""
    top = polish(_half_figure(suit, rank), outline=False)
    W, H = 28, 47
    im = Image.new("RGBA", (W, H), CLEAR)
    im.alpha_composite(top, (0, 0))
    im.alpha_composite(top.rotate(180), (0, 24))
    d = ImageDraw.Draw(im)
    dark, _ = SUIT_ACCENT[suit]
    d.line([(0, 23), (W - 1, 23)], fill=C[dark])
    # pequeño palo en el centro de la línea
    d.rectangle([0, 0, W - 1, H - 1], outline=C["ink"])
    d.rectangle([1, 1, W - 2, H - 2], outline=C["gold"])
    return im


def special_frame(kind):
    """Marco superpuesto de 48 x 64 para las cartas especiales."""
    im = Image.new("RGBA", (CARD_W, CARD_H), CLEAR)
    d = ImageDraw.Draw(im)
    px = im.load()
    def frame(c1, c2):
        d.rectangle([1, 1, CARD_W - 2, CARD_H - 2], outline=C[c1])
        d.rectangle([2, 2, CARD_W - 3, CARD_H - 3], outline=C[c2])
    if kind == "gold":
        frame("gold", "amber")
        for (x, y) in ((6, 20), (40, 44), (12, 52), (36, 10)):
            px[x, y] = C["cream"]
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                px[x + dx, y + dy] = C["gold"]
    elif kind == "glass":
        frame("cyan", "sky")
        for i in range(-20, 40, 14):
            for t in range(0, 60):
                x, y = i + t // 2, 4 + t
                if 3 <= x < CARD_W - 3 and 3 <= y < CARD_H - 3 and t % 2 == 0:
                    px[x, y] = (196, 240, 255, 150)
                    if 3 <= x + 1 < CARD_W - 3:
                        px[x + 1, y] = (196, 240, 255, 90)
    elif kind == "clock":
        frame("parchment", "brown")
        for cx, cy in ((5, 5), (CARD_W - 6, 5), (5, CARD_H - 6), (CARD_W - 6, CARD_H - 6)):
            d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=C["amber"], outline=C["ink"])
            px[cx, cy] = C["ink"]
            for dx, dy in ((0, -4), (4, 0), (0, 4), (-4, 0)):
                if 0 <= cx + dx < CARD_W and 0 <= cy + dy < CARD_H:
                    px[cx + dx, cy + dy] = C["amber"]
    elif kind == "bomb":
        frame("orange", "ink")
        for t in range(0, CARD_W - 4):
            col = C["gold"] if (t // 3) % 2 == 0 else C["ink"]
            px[2 + t, 1] = col
            px[2 + t, CARD_H - 2] = col
    elif kind == "steel":
        frame("stone", "dusk")
        for cx, cy in ((4, 4), (CARD_W - 5, 4), (4, CARD_H - 5), (CARD_W - 5, CARD_H - 5), (4, CARD_H // 2), (CARD_W - 5, CARD_H // 2)):
            d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=C["stone"], outline=C["ink"])
            px[cx - 1, cy - 1] = C["cream"]
    elif kind == "lucky":
        frame("mint", "teal")
        for cx, cy in ((6, 6), (CARD_W - 7, CARD_H - 7)):
            for ox, oy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
                d.rectangle([cx + ox * 2 - 1, cy + oy * 2 - 1, cx + ox * 2, cy + oy * 2], fill=C["mint"])
            px[cx, cy] = C["gold"]
    elif kind == "frozen":
        frame("sky", "cyan")
        for x in range(3, CARD_W - 3, 4):
            L = 2 + (x * 7) % 5
            for t in range(L):
                px[x, 2 + t] = C["sky"] if t < L - 1 else C["cyan"]
        for y in range(CARD_H - 5, CARD_H - 2):
            for x in range(3, CARD_W - 3):
                if (x + y) % 3 == 0:
                    px[x, y] = (196, 240, 255, 170)
    return im


def badge_v2(kind):
    im = Image.new("RGBA", (9, 9), CLEAR)
    d = ImageDraw.Draw(im)
    if kind in ("gold", "glass", "clock", "bomb"):
        return badge(kind)
    if kind == "steel":
        d.polygon([(4, 0), (8, 2), (8, 6), (4, 8), (0, 6), (0, 2)], fill=C["stone"], outline=C["ink"])
        d.point([(3, 2), (2, 3)], fill=C["cream"])
    elif kind == "lucky":
        for ox, oy in ((2, 2), (6, 2), (2, 6), (6, 6)):
            d.ellipse([ox - 2, oy - 2, ox + 1, oy + 1], fill=C["mint"], outline=C["ink"])
        d.point([(4, 4)], fill=C["gold"])
    elif kind == "frozen":
        d.line([(4, 0), (4, 8)], fill=C["sky"])
        d.line([(0, 4), (8, 4)], fill=C["sky"])
        d.line([(1, 1), (7, 7)], fill=C["cyan"])
        d.line([(7, 1), (1, 7)], fill=C["cyan"])
        d.point([(4, 4)], fill=C["cream"])
    return im


def joker_frame_v2(rarity):
    border = {"common": "teal", "uncommon": "blue", "rare": "magenta"}[rarity]
    im = Image.new("RGBA", (CARD_W, CARD_H), CLEAR)
    rounded_rect(im, 0, 0, CARD_W - 1, CARD_H - 1, C["night"], C["ink"])
    d = ImageDraw.Draw(im)
    px = im.load()
    # fondo con rombos tenues
    for y in range(4, CARD_H - 4):
        for x in range(4, CARD_W - 4):
            if (x + y) % 6 == 0 and (x - y) % 6 == 0:
                px[x, y] = C["plum"]
    d.rectangle([2, 2, CARD_W - 3, CARD_H - 3], outline=C[border])
    d.rectangle([3, 3, CARD_W - 4, CARD_H - 4], outline=C[SHADE[border]])
    # remaches en las esquinas
    for cx, cy in ((3, 3), (CARD_W - 4, 3), (3, CARD_H - 4), (CARD_W - 4, CARD_H - 4)):
        d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=C["gold"], outline=C["ink"])
        px[cx - 1, cy - 1] = C["cream"]
    # ventana del icono con bisel
    d.rectangle([7, 8, CARD_W - 8, 38], fill=C["plum"], outline=C["ink"])
    d.line([(8, 9), (CARD_W - 9, 9)], fill=C["violet"])
    d.line([(8, 37), (CARD_W - 9, 37)], fill=C["night"])
    # placa inferior y gemas
    d.rectangle([9, 42, CARD_W - 10, 51], fill=C["ink"])
    gem = {"common": 1, "uncommon": 2, "rare": 3}[rarity]
    for i in range(gem):
        x = CARD_W // 2 - (gem * 6) // 2 + i * 6 + 1
        d.polygon([(x + 2, 43), (x + 4, 46), (x + 2, 49), (x, 46)], fill=C[border])
        px[x + 2, 44] = C[LIGHT[border]]
    return im


def locked_frame():
    im = Image.new("RGBA", (CARD_W, CARD_H), CLEAR)
    rounded_rect(im, 0, 0, CARD_W - 1, CARD_H - 1, C["night"], C["ink"])
    d = ImageDraw.Draw(im)
    d.rectangle([2, 2, CARD_W - 3, CARD_H - 3], outline=C["dusk"])
    # candado
    cx = CARD_W // 2
    d.arc([cx - 6, 16, cx + 5, 30], 180, 360, fill=C["stone"], width=2)
    d.rectangle([cx - 8, 23, cx + 7, 38], fill=C["stone"], outline=C["ink"])
    d.line([(cx - 7, 24), (cx + 6, 24)], fill=C["parchment"])
    d.rectangle([cx - 1, 28, cx, 33], fill=C["ink"])
    return im


def panel_v2():
    """Marco 24x24 (márgenes 6): borde crema con bisel y remaches dorados."""
    im = Image.new("RGBA", (24, 24), CLEAR)
    rounded_rect(im, 0, 0, 23, 23, C["cream"], C["ink"], corner=3)
    d = ImageDraw.Draw(im)
    px = im.load()
    d.line([(3, 1), (20, 1)], fill=(255, 255, 255, 255))
    d.line([(3, 22), (20, 22)], fill=C["parchment"])
    d.line([(22, 3), (22, 20)], fill=C["parchment"])
    d.rectangle([4, 4, 19, 19], fill=C["night"], outline=C["ink"])
    d.line([(5, 5), (18, 5)], fill=C["plum"])
    for cx, cy in ((2, 2), (21, 2), (2, 21), (21, 21)):
        px[cx, cy] = C["gold"]
    return im


def button_v2(state):
    fills = {
        "normal": ("magenta", "pink", "maroon"),
        "hover": ("pink", "cream", "magenta"),
        "pressed": ("maroon", "magenta", "ink"),
        "disabled": ("stone", "parchment", "dusk"),
    }[state]
    face, hi, shadow = fills
    im = Image.new("RGBA", (16, 16), CLEAR)
    top = 2 if state == "pressed" else 0
    rounded_rect(im, 0, 0, 15, 15, C[shadow], C["ink"])
    bottom = 12 + top if top else 12
    rounded_rect(im, 0, top, 15, bottom, C[face], C["ink"])
    d = ImageDraw.Draw(im)
    d.line([(2, top + 1), (13, top + 1)], fill=C[hi])
    d.point([(1, top + 2)], fill=C[hi])
    d.line([(2, bottom - 1), (13, bottom - 1)], fill=C[SHADE.get(face, "ink")])
    return im


def chip_v2():
    im = Image.new("RGBA", (9, 9), CLEAR)
    d = ImageDraw.Draw(im)
    d.ellipse([0, 0, 8, 8], fill=C["gold"], outline=C["ink"])
    d.ellipse([2, 2, 6, 6], outline=C["amber"])
    d.point([(4, 4)], fill=C["amber"])
    d.point([(2, 1), (1, 2), (3, 1)], fill=C["cream"])
    d.point([(6, 7), (7, 6)], fill=C["amber"])
    return im



def figure_v3(suit, rank):
    """Figura de doble cabeza 30 x 51 a partir de los retratos de portraits.py."""
    import sys
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from portraits import PORTRAITS
    dark, light = SUIT_ACCENT[suit]
    cmap = {
        "k": "ink", "K": "dusk", "s": "skin", "S": "amber", "p": "pink", "h": "brown", "H": "maroon",
        "g": "gold", "G": "amber", "c": "cream", "C": "parchment", "A": dark, "a": light,
        "L": LIGHT[light], "r": "red", "y": "sky", "b": "blue", "t": "stone", "T": "dusk",
        "n": "mint", "N": "teal",
    }
    W, HH = 30, 25
    half = Image.new("RGBA", (W, HH), CLEAR)
    px = half.load()
    for y, (l, h, r) in enumerate(PORTRAITS[rank]):
        row = l + h + r
        for x, ch in enumerate(row):
            if ch == ".":
                # fondo crema con rayas finas del color del palo
                px[x, y] = C[light] if (x + y) % 3 == 0 else C["cream"]
                if (x - y) % 6 == 0:
                    px[x, y] = C["parchment"]
            else:
                px[x, y] = C[cmap[ch]]
    # emblema del palo en el pecho
    emblem = bitmap(SUITS_5[suit], "red" if SUIT_COLOR[suit] == "red" else "ink", "cream")
    half.alpha_composite(emblem, (12, 15))
    im = Image.new("RGBA", (W, HH * 2 + 1), CLEAR)
    im.alpha_composite(half, (0, 0))
    im.alpha_composite(half.rotate(180), (0, HH + 1))
    d = ImageDraw.Draw(im)
    d.line([(0, HH), (W - 1, HH)], fill=C[dark])
    for x in range(1, W, 4):
        d.point([(x, HH)], fill=C["gold"])
    d.rectangle([0, 0, W - 1, HH * 2], outline=C["ink"])
    return im


def ace_emblem(suit):
    """As: palo grande (22 x 22, sombreado) dentro de una corona de laurel."""
    big = bitmap(SUITS_11[suit], SUIT_COLOR[suit]).resize((22, 22), Image.NEAREST)
    if SUIT_COLOR[suit] == "ink":
        px = big.load()
        for y in range(22):
            for x in range(22):
                if px[x, y][3] and x + y < 16 and (x + y) % 3 == 0:
                    px[x, y] = C["dusk"]
    else:
        big = polish(big, outline=False)
    W = 34
    im = Image.new("RGBA", (W, W), CLEAR)
    d = ImageDraw.Draw(im)
    dark, light = SUIT_ACCENT[suit]
    d.ellipse([0, 0, W - 1, W - 1], outline=C["gold"])
    d.ellipse([1, 1, W - 2, W - 2], outline=C["amber"])
    # hojas de laurel alrededor
    import math
    for i in range(16):
        a = i / 16 * 2 * math.pi
        if 0.75 * math.pi < a < 1.25 * math.pi:
            continue
        x = round(W / 2 - 0.5 + (W / 2 - 1.5) * math.sin(a))
        y = round(W / 2 - 0.5 - (W / 2 - 1.5) * math.cos(a))
        d.point([(x, y)], fill=C[light])
        d.point([(x + (1 if math.sin(a) > 0 else -1), y)], fill=C[dark])
    im.alpha_composite(big, (6, 6))
    return im


def main():
    for sub in ("cards", "suits", "figures", "icons", "jokers", "ui", "jokers/icons", "bosses"):
        (OUT / sub).mkdir(parents=True, exist_ok=True)

    card_front_v2().save(OUT / "cards" / "card_front.png")
    card_back_v2().save(OUT / "cards" / "card_back.png")
    for s in "HDSC":
        bitmap(SUITS_5[s], SUIT_COLOR[s]).save(OUT / "suits" / f"{s}_5.png")
        shaded_suit(SUITS_7[s], s).save(OUT / "suits" / f"{s}_7.png")
        shaded_suit(SUITS_11[s], s).save(OUT / "suits" / f"{s}_11.png")
        for r in "JQK":
            figure_v3(s, r).save(OUT / "figures" / f"{s}{r}.png")
        ace_emblem(s).save(OUT / "suits" / f"{s}_ace.png")
    for k in SPECIAL_IDS:
        badge_v2(k).save(OUT / "icons" / f"badge_{k}.png")
        special_frame(k).save(OUT / "cards" / f"special_{k}.png")
    chip_v2().save(OUT / "icons" / "chip.png")
    clock_frames().save(OUT / "icons" / "clock_strip.png")
    for r in ("common", "uncommon", "rare"):
        joker_frame_v2(r).save(OUT / "jokers" / f"joker_{r}.png")
    locked_frame().save(OUT / "jokers" / "locked.png")
    for j in JOKER_IDS + BUFF_IDS:
        polish(icon(j)).save(OUT / "jokers" / "icons" / f"{j}.png")
    for b in BOSS_IDS:
        polish(icon(b)).save(OUT / "bosses" / f"{b}.png")
    buff_frame().save(OUT / "jokers" / "buff.png")
    panel_v2().save(OUT / "ui" / "panel.png")
    for st in ("normal", "hover", "pressed", "disabled"):
        button_v2(st).save(OUT / "ui" / f"button_{st}.png")
    strip, swatch = palette_png()
    strip.save(OUT / "palette.png")
    swatch.save(OUT / "palette_swatch.png")
    print("OK ->", OUT)


# =============================================================================
# v0.4: Fase 1 (comodines de vista y legendarios, jefes, mazos, eventos)
# =============================================================================

def icon_v4(name):
    im, d = _icon()
    if name == "eagle_eye":
        d.polygon([(3, 14), (10, 6), (20, 4), (27, 9), (22, 11), (26, 15), (18, 14), (12, 22)], fill=C["brown"], outline=C["ink"])
        d.polygon([(20, 4), (27, 9), (22, 11)], fill=C["cream"], outline=C["ink"])
        d.polygon([(26, 9), (29, 11), (25, 12)], fill=C["gold"], outline=C["ink"])
        d.ellipse([20, 6, 24, 10], fill=C["gold"], outline=C["ink"])
        d.point([(22, 8)], fill=C["ink"])
        d.line([(6, 13), (13, 9)], fill=C["amber"])
    elif name == "lighthouse":
        d.polygon([(11, 24), (13, 8), (17, 8), (19, 24)], fill=C["cream"], outline=C["ink"])
        for y in (12, 18):
            d.line([(12, y), (18, y)], fill=C["red"])
            d.line([(12, y + 1), (18, y + 1)], fill=C["red"])
        d.rectangle([12, 4, 18, 8], fill=C["gold"], outline=C["ink"])
        d.polygon([(11, 4), (15, 1), (19, 4)], fill=C["red"], outline=C["ink"])
        d.polygon([(19, 5), (29, 1), (29, 9)], fill=C["sky"])
        d.polygon([(11, 5), (1, 1), (1, 9)], fill=C["sky"])
        d.line([(6, 24), (24, 24)], fill=C["blue"])
    elif name == "the_twins":
        for ox, col in ((9, "pink"), (21, "cyan")):
            d.ellipse([ox - 6, 3, ox + 6, 15], fill=C["skin"], outline=C["ink"])
            d.rectangle([ox - 6, 15, ox + 6, 24], fill=C[col], outline=C["ink"])
            d.point([(ox - 2, 8), (ox + 2, 8)], fill=C["ink"])
            d.line([(ox - 2, 11), (ox + 2, 11)], fill=C["maroon"])
            d.arc([ox - 6, 1, ox + 6, 9], 180, 360, fill=C["gold"], width=2)
        d.polygon([(15, 18), (17, 20), (15, 22), (13, 20)], fill=C["gold"], outline=C["ink"])
    elif name == "infinity":
        d.ellipse([2, 6, 16, 20], outline=C["ink"], width=4)
        d.ellipse([14, 6, 28, 20], outline=C["ink"], width=4)
        d.ellipse([3, 7, 15, 19], outline=C["magenta"], width=2)
        d.ellipse([15, 7, 27, 19], outline=C["cyan"], width=2)
        d.point([(6, 9), (18, 9)], fill=C["cream"])
        d.point([(15, 2), (27, 23), (2, 23)], fill=C["gold"])
    elif name == "photographic_memory":
        d.rectangle([3, 8, 27, 23], fill=C["dusk"], outline=C["ink"])
        d.rectangle([6, 5, 12, 8], fill=C["dusk"], outline=C["ink"])
        d.rectangle([21, 5, 25, 7], fill=C["gold"], outline=C["ink"])
        d.ellipse([9, 9, 21, 21], fill=C["stone"], outline=C["ink"])
        d.ellipse([11, 11, 19, 19], fill=C["cyan"], outline=C["ink"])
        d.rectangle([14, 14, 16, 16], fill=C["ink"])
        d.point([(13, 12)], fill=C["cream"])
    # jefes
    elif name == "thief":
        d.ellipse([7, 3, 23, 19], fill=C["skin"], outline=C["ink"])
        d.rectangle([6, 8, 24, 12], fill=C["ink"])
        d.point([(11, 10), (19, 10)], fill=C["gold"])
        d.polygon([(5, 6), (15, 0), (25, 6)], fill=C["night"], outline=C["ink"])
        d.rectangle([9, 19, 21, 25], fill=C["night"], outline=C["ink"])
        _suit_big(im, "S", 21, 15, "stone")
    elif name == "drought":
        d.ellipse([9, 2, 21, 14], fill=C["gold"], outline=C["amber"])
        for x in range(2, 28, 4):
            d.line([(x, 18), (x + 2, 21), (x, 24)], fill=C["brown"])
        d.rectangle([2, 17, 27, 25], outline=C["brown"])
        d.point([(15, 0), (6, 4), (24, 4)], fill=C["orange"])
    elif name == "poltergeist":
        d.polygon([(6, 24), (6, 9), (10, 3), (20, 3), (24, 9), (24, 24), (21, 21), (18, 24), (15, 21), (12, 24), (9, 21)], fill=C["sky"], outline=C["ink"])
        d.ellipse([10, 9, 13, 13], fill=C["ink"])
        d.ellipse([17, 9, 20, 13], fill=C["ink"])
        d.ellipse([13, 15, 17, 19], fill=C["night"])
        d.line([(1, 6), (4, 9)], fill=C["cyan"])
        d.line([(26, 9), (29, 6)], fill=C["cyan"])
    elif name == "taxman":
        d.rectangle([5, 4, 22, 24], fill=C["cream"], outline=C["ink"])
        for y in (8, 12, 16):
            d.line([(8, y), (19, y)], fill=C["stone"])
        d.text((8, 15), "x2", fill=C["red"])
        d.rectangle([19, 2, 27, 10], fill=C["red"], outline=C["ink"])
        d.point([(23, 6)], fill=C["cream"])
    # eventos
    elif name == "ev_merchant":
        d.polygon([(4, 25), (7, 10), (23, 10), (26, 25)], fill=C["brown"], outline=C["ink"])
        d.ellipse([9, 1, 21, 13], fill=C["skin"], outline=C["ink"])
        d.polygon([(7, 4), (15, -1), (23, 4)], fill=C["plum"], outline=C["ink"])
        d.point([(12, 7), (18, 7)], fill=C["ink"])
        for (x, y) in ((9, 16), (20, 19)):
            d.rectangle([x, y, x + 3, y + 3], fill=C["gold"], outline=C["ink"])
    elif name == "ev_chest":
        d.rectangle([3, 11, 27, 24], fill=C["brown"], outline=C["ink"])
        d.pieslice([3, 3, 27, 19], 180, 360, fill=C["amber"], outline=C["ink"])
        d.rectangle([3, 11, 27, 13], fill=C["stone"], outline=C["ink"])
        d.rectangle([13, 11, 17, 17], fill=C["gold"], outline=C["ink"])
        d.point([(15, 15)], fill=C["ink"])
    elif name == "ev_altar":
        d.rectangle([5, 17, 25, 24], fill=C["stone"], outline=C["ink"])
        d.polygon([(15, 2), (21, 10), (15, 16), (9, 10)], fill=C["cyan"], outline=C["ink"])
        d.line([(15, 3), (15, 15)], fill=C["sky"])
        d.point([(5, 4), (25, 6), (3, 12), (27, 13)], fill=C["pink"])
    elif name == "ev_fountain":
        d.ellipse([3, 15, 27, 25], fill=C["stone"], outline=C["ink"])
        d.ellipse([6, 16, 24, 22], fill=C["blue"])
        d.rectangle([13, 7, 17, 17], fill=C["stone"], outline=C["ink"])
        d.arc([7, 1, 23, 17], 200, 340, fill=C["sky"])
        d.point([(9, 12), (21, 12)], fill=C["sky"])
    elif name == "ev_thief":
        d.ellipse([7, 2, 23, 18], fill=C["night"], outline=C["ink"])
        d.rectangle([9, 8, 21, 11], fill=C["skin"])
        d.point([(12, 9), (18, 9)], fill=C["ink"])
        d.polygon([(20, 14), (28, 22), (26, 24), (18, 16)], fill=C["parchment"], outline=C["ink"])
        d.rectangle([7, 18, 23, 25], fill=C["night"], outline=C["ink"])
    elif name == "ev_spirit":
        d.ellipse([7, 2, 23, 18], fill=C["mint"], outline=C["ink"])
        d.polygon([(7, 10), (7, 22), (11, 19), (15, 24), (19, 19), (23, 22), (23, 10)], fill=C["mint"], outline=C["ink"])
        d.point([(12, 9), (18, 9)], fill=C["ink"])
        d.arc([12, 10, 18, 15], 0, 180, fill=C["ink"])
    elif name == "ev_gambler":
        d.ellipse([8, 3, 22, 17], fill=C["skin"], outline=C["ink"])
        d.rectangle([5, 1, 25, 4], fill=C["ink"])
        d.rectangle([9, -2, 21, 2], fill=C["ink"])
        d.point([(12, 9)], fill=C["ink"])
        d.line([(17, 8), (19, 10)], fill=C["ink"])
        d.rectangle([3, 15, 11, 25], fill=C["cream"], outline=C["ink"])
        d.rectangle([19, 15, 27, 25], fill=C["cream"], outline=C["ink"])
        d.point([(7, 20)], fill=C["red"])
        d.point([(23, 20)], fill=C["ink"])
    return im


def joker_frame_legendary():
    im = joker_frame_v2("rare")
    px = im.load()
    # el magenta pasa a oro y la placa lleva cuatro gemas
    swap = {C["magenta"]: C["gold"], C["maroon"]: C["amber"], C["pink"]: C["cream"], C["plum"]: C["night"]}
    for y in range(CARD_H):
        for x in range(CARD_W):
            p = px[x, y]
            if p in swap:
                px[x, y] = swap[p]
    d = ImageDraw.Draw(im)
    d.rectangle([9, 42, CARD_W - 10, 51], fill=C["ink"])
    for i in range(4):
        x = CARD_W // 2 - 12 + i * 6 + 1
        d.polygon([(x + 2, 43), (x + 4, 46), (x + 2, 49), (x, 46)], fill=C["gold"])
        px[x + 2, 44] = C["cream"]
    # corona sobre la ventana
    d.polygon([(18, 5), (20, 2), (22, 5), (24, 1), (26, 5), (28, 2), (30, 5)], fill=C["gold"], outline=C["ink"])
    return im


DECK_COLORS = {
    "classic": {},
    "blind": {"plum": "night", "violet": "dusk", "night": "ink", "magenta": "stone", "gold": "parchment", "orchid": "stone"},
    "miser": {"plum": "brown", "violet": "amber", "night": "maroon", "magenta": "gold", "orchid": "orange"},
    "arcane": {"plum": "navy", "violet": "blue", "night": "ink", "magenta": "cyan", "orchid": "sky"},
}


def deck_back(deck):
    im = card_back_v2()
    swap = {C[a]: C[b] for a, b in DECK_COLORS[deck].items()}
    px = im.load()
    for y in range(CARD_H):
        for x in range(CARD_W):
            if px[x, y] in swap:
                px[x, y] = swap[px[x, y]]
    return im


V4_JOKERS = ["eagle_eye", "lighthouse", "the_twins", "infinity", "photographic_memory"]
V4_BOSSES = ["thief", "drought", "poltergeist", "taxman"]
V4_EVENTS = ["merchant", "chest", "altar", "fountain", "thief", "spirit", "gambler"]


def main_v4():
    (OUT / "events").mkdir(parents=True, exist_ok=True)
    for j in V4_JOKERS:
        polish(icon_v4(j)).save(OUT / "jokers" / "icons" / f"{j}.png")
    for b in V4_BOSSES:
        polish(icon_v4(b)).save(OUT / "bosses" / f"{b}.png")
    for e in V4_EVENTS:
        polish(icon_v4("ev_" + e)).save(OUT / "events" / f"{e}.png")
    joker_frame_legendary().save(OUT / "jokers" / "joker_legendary.png")
    for k in DECK_COLORS:
        deck_back(k).save(OUT / "cards" / f"back_{k}.png")


def main_four_color():
    """Baraja de 4 colores (accesibilidad): ♦ azul y ♣ verde azulado."""
    out = OUT / "suits4"
    out.mkdir(parents=True, exist_ok=True)
    saved = dict(SUIT_COLOR)
    SUIT_COLOR.update({"D": "blue", "C": "teal"})
    try:
        for s in "HDSC":
            bitmap(SUITS_5[s], SUIT_COLOR[s]).save(out / f"{s}_5.png")
            shaded_suit(SUITS_7[s], s).save(out / f"{s}_7.png")
            shaded_suit(SUITS_11[s], s).save(out / f"{s}_11.png")
            ace_emblem(s).save(out / f"{s}_ace.png")
    finally:
        SUIT_COLOR.clear()
        SUIT_COLOR.update(saved)


def _tv(on):
    """Tele chafa de Chafatronics: antena doblada, pantalla rajada y cara."""
    w, h = 48, 44
    im = Image.new("RGBA", (w, h), CLEAR)
    px = im.load()

    def rect(x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px[x, y] = C[c]

    # antenas: la izquierda recta, la derecha doblada
    for i in range(8):
        px[19 - i, 9 - i] = C["stone"]
    for i in range(4):
        px[28 + i, 9 - i] = C["stone"]
    for i in range(4):
        px[32 + i, 5] = C["stone"]
    px[11, 1] = C["red"]; px[12, 1] = C["red"]; px[11, 2] = C["red"]; px[12, 2] = C["red"]
    px[36, 4] = C["gold"]; px[36, 5] = C["gold"]
    # cuerpo
    rect(4, 10, 43, 39, "ink")
    rect(5, 11, 42, 38, "orange")
    rect(5, 11, 42, 12, "gold")
    rect(5, 36, 42, 38, "amber")
    for y in (10, 39):
        px[4, y] = CLEAR; px[43, y] = CLEAR
    # pantalla
    rect(8, 14, 32, 34, "ink")
    rect(9, 15, 31, 33, "night" if not on else "navy")
    if on:
        for y in range(15, 34, 2):
            for x in range(9, 32):
                if px[x, y] == C["navy"]:
                    px[x, y] = C["night"]
        # ojo normal y ojo en X
        rect(13, 19, 15, 22, "mint")
        for i in range(4):
            px[24 + i, 19 + i] = C["mint"]; px[27 - i, 19 + i] = C["mint"]
        # sonrisa torcida
        for x in range(13, 27):
            y = 28 if 15 <= x <= 24 else 27
            px[x, y] = C["mint"]
        px[26, 26] = C["mint"]
    # raja de la pantalla
    for (x, y) in [(31, 26), (30, 27), (29, 28), (29, 29), (28, 30), (29, 31), (30, 32), (31, 33)]:
        px[x, y] = C["cream"]
    # brillo
    px[10, 16] = C["sky"]; px[11, 16] = C["sky"]; px[10, 17] = C["sky"]
    # botones
    rect(35, 15, 39, 19, "ink"); rect(36, 16, 38, 18, "cream")
    rect(35, 22, 39, 26, "ink"); rect(36, 23, 38, 25, "red")
    rect(35, 29, 39, 30, "maroon"); rect(35, 32, 39, 33, "maroon")
    # patas (una más corta)
    rect(9, 40, 11, 43, "ink"); rect(36, 40, 38, 42, "ink")
    return im


def _wordmark(text, size, top, bottom, ring):
    """Rótulo con degradado en bandas, contorno de tinta y sombra de color."""
    font = ImageFont.truetype(str(OUT.parent.parent / "fonts" / "PressStart2P-Regular.ttf"), size)
    bb = font.getbbox(text)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    pad = 4
    mask = Image.new("L", (tw + pad * 2, th + pad * 2), 0)
    ImageDraw.Draw(mask).text((pad - bb[0], pad - bb[1]), text, font=font, fill=255)
    mask = mask.point(lambda v: 255 if v > 127 else 0)
    w, h = mask.size
    out = Image.new("RGBA", (w + 2, h + 2), CLEAR)
    m = mask.load()
    o = out.load()

    def on(x, y):
        return 0 <= x < w and 0 <= y < h and m[x, y] > 0

    # sombra de color (2 px abajo a la derecha) y contorno de tinta
    for y in range(h + 2):
        for x in range(w + 2):
            if on(x - 2, y - 2) or on(x - 1, y - 2) or on(x - 2, y - 1):
                o[x, y] = C[ring]
    for y in range(h):
        for x in range(w):
            if not on(x, y) and any(on(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                o[x, y] = C["ink"]
    bands = 4
    for y in range(h):
        t = min(bands - 1, max(0, int((y - pad) / max(1, th) * bands)))
        a, b = C[top], C[bottom]
        col = tuple(int(a[i] + (b[i] - a[i]) * t / (bands - 1)) for i in range(3)) + (255,)
        for x in range(w):
            if on(x, y):
                o[x, y] = col
    return out


def main_studio():
    """Logo del estudio (Chafatronics) para la intro."""
    out = OUT / "studio"
    out.mkdir(parents=True, exist_ok=True)
    _tv(False).save(out / "tv_off.png")
    _tv(True).save(out / "tv_on.png")
    _wordmark("CHAFATRONICS", 16, "cream", "orange", "magenta").save(out / "wordmark.png")


def icon_final(name):
    """Iconos del Sabueso y del jefe final."""
    im, d = _icon()
    if name == "hound":
        # perro de caza con una lupa
        d.polygon([(7, 6), (3, 9), (3, 18), (7, 19)], fill=C["brown"], outline=C["ink"])
        d.polygon([(19, 6), (23, 9), (23, 18), (19, 19)], fill=C["brown"], outline=C["ink"])
        d.rectangle([7, 3, 19, 14], fill=C["amber"], outline=C["ink"])
        d.rectangle([9, 12, 17, 21], fill=C["parchment"], outline=C["ink"])
        d.rectangle([11, 12, 15, 14], fill=C["ink"])
        d.point([(10, 8), (16, 8), (10, 9), (16, 9)], fill=C["ink"])
        d.line([(12, 18), (14, 18)], fill=C["red"])
        d.line([(24, 20), (28, 24)], fill=C["ink"], width=3)
        d.ellipse([17, 13, 25, 21], fill=C["sky"], outline=C["gold"])
        d.point([(19, 16), (20, 15)], fill=C["cream"])
    elif name == "croupier":
        # crupier con visera, pajarita y la esfera en la mano
        d.rectangle([8, 5, 21, 16], fill=C["skin"], outline=C["ink"])
        d.rectangle([6, 2, 23, 6], fill=C["maroon"], outline=C["ink"])
        d.polygon([(4, 8), (7, 6), (22, 6), (25, 8)], fill=C["red"], outline=C["ink"])
        d.point([(11, 11), (18, 11)], fill=C["gold"])
        d.line([(12, 14), (17, 14)], fill=C["maroon"])
        d.polygon([(4, 25), (8, 17), (21, 17), (25, 25)], fill=C["night"], outline=C["ink"])
        d.polygon([(11, 17), (14, 19), (11, 21)], fill=C["gold"])
        d.polygon([(18, 17), (15, 19), (18, 21)], fill=C["gold"])
        d.ellipse([20, 14, 29, 23], fill=C["cyan"], outline=C["ink"])
        d.line([(21, 18), (28, 18)], fill=C["blue"])
        d.line([(24, 15), (24, 22)], fill=C["blue"])
    return im


def main_final():
    for b in ("hound", "croupier"):
        polish(icon_final(b)).save(OUT / "bosses" / f"{b}.png")


if __name__ == "__main__":
    main()
    main_final()
    main_v4()
    main_four_color()
    main_studio()
