"""Iconos 16x16 de los destinos del mapa de la run.
Uso: python3 tools/gen_map_icons.py"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image, ImageDraw
from gen_placeholders import C, CLEAR

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "art", "map")
K = C["ink"]


def new():
    im = Image.new("RGBA", (16, 16), CLEAR)
    return im, ImageDraw.Draw(im)


def outline(im):
    """Contorno de tinta alrededor de todo lo pintado."""
    px = im.load()
    w, h = im.size
    pts = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] > 0 and px[nx, ny] != K:
                        pts.append((x, y))
                        break
    for p in pts:
        px[p] = K
    return im


def card(d, x, y, fill="cream", edge="parchment"):
    d.rectangle([x, y, x + 6, y + 9], fill=C[fill])
    d.line([(x + 6, y + 1), (x + 6, y + 9)], fill=C[edge])
    d.line([(x + 1, y + 9), (x + 6, y + 9)], fill=C[edge])


def board():
    im, d = new()
    card(d, 3, 4)
    card(d, 7, 2)
    d.point([(9, 5), (10, 6), (9, 7)], fill=C["red"])
    d.point([(5, 7), (5, 8)], fill=C["ink"])
    return outline(im)


def elite():
    im, d = new()
    card(d, 5, 4, "red", "maroon")
    # llamas
    d.polygon([(4, 4), (6, 0), (7, 3), (9, 0), (10, 3), (12, 1), (12, 4)], fill=C["orange"])
    d.point([(7, 4), (9, 3)], fill=C["gold"])
    d.rectangle([7, 7, 9, 9], fill=C["cream"])
    d.point([(7, 8), (9, 8)], fill=C["ink"])
    return outline(im)


def boss():
    im, d = new()
    d.polygon([(2, 12), (2, 5), (5, 8), (8, 2), (11, 8), (14, 5), (14, 12)], fill=C["gold"])
    d.line([(3, 12), (13, 12)], fill=C["amber"])
    d.point([(8, 9)], fill=C["red"])
    d.point([(5, 10), (11, 10)], fill=C["cyan"])
    return outline(im)


def event():
    im, d = new()
    d.ellipse([2, 2, 13, 12], fill=C["cyan"])
    d.polygon([(4, 11), (3, 14), (7, 12)], fill=C["cyan"])
    d.rectangle([7, 4, 8, 8], fill=C["cream"])
    d.rectangle([7, 10, 8, 10], fill=C["cream"])
    d.point([(4, 4)], fill=C["sky"])
    return outline(im)


def shop():
    im, d = new()
    d.ellipse([2, 5, 13, 14], fill=C["amber"])
    d.rectangle([5, 3, 10, 6], fill=C["amber"])
    d.line([(5, 3), (10, 3)], fill=C["brown"])
    d.ellipse([5, 8, 10, 13], fill=C["gold"])
    d.line([(7, 9), (7, 12)], fill=C["amber"])
    d.point([(4, 7)], fill=C["gold"])
    return outline(im)


def joker():
    im, d = new()
    # gorro de bufón de tres puntas
    d.polygon([(3, 12), (1, 4), (6, 9)], fill=C["magenta"])
    d.polygon([(5, 10), (8, 2), (11, 10)], fill=C["teal"])
    d.polygon([(13, 12), (15, 4), (10, 9)], fill=C["magenta"])
    d.rectangle([3, 11, 13, 13], fill=C["gold"])
    for x, y in ((1, 3), (8, 1), (14, 3)):
        d.rectangle([x, y, x + 1, y + 1], fill=C["gold"])
    return outline(im)


def surprise():
    im, d = new()
    card(d, 4, 3, "mint", "teal")
    d.point([(7, 5), (7, 9), (6, 7), (8, 7), (7, 7)], fill=C["cream"])
    d.point([(12, 2), (13, 3), (2, 12)], fill=C["gold"])
    return outline(im)


def upgrade():
    im, d = new()
    d.polygon([(8, 1), (10, 6), (15, 6), (11, 9), (13, 14), (8, 11), (3, 14), (5, 9), (1, 6), (6, 6)], fill=C["orchid"])
    d.polygon([(8, 4), (10, 8), (6, 8)], fill=C["pink"])
    return outline(im)


def mystery():
    im, d = new()
    d.ellipse([1, 1, 14, 14], fill=C["plum"])
    # interrogación
    d.line([(5, 5), (6, 4)], fill=C["cream"])
    d.line([(6, 4), (9, 4)], fill=C["cream"])
    d.line([(10, 5), (10, 6)], fill=C["cream"])
    d.line([(9, 7), (8, 8)], fill=C["cream"])
    d.point([(8, 9)], fill=C["cream"])
    d.point([(8, 11)], fill=C["gold"])
    return outline(im)


def start():
    im, d = new()
    d.line([(4, 2), (4, 14)], fill=C["stone"])
    d.polygon([(5, 2), (13, 4), (5, 7)], fill=C["mint"])
    d.line([(2, 14), (7, 14)], fill=C["stone"])
    return outline(im)


if __name__ == "__main__":
    for name, fn in [("board", board), ("elite", elite), ("boss", boss), ("event", event), ("shop", shop),
                     ("joker", joker), ("card", surprise), ("upgrade", upgrade), ("mystery", mystery), ("start", start)]:
        fn().save(os.path.join(OUT, name + ".png"))
    print("ok")
