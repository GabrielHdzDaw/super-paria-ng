"""Comodines v3: cada comodín es un solo dibujo que ocupa toda la carta y la
rareza se marca solo con el borde. Genera:
  jokers/joker_bg.png          fondo del interior (debajo del dibujo)
  jokers/border_<rareza>.png   borde con el centro transparente (encima)
El dibujo definitivo de cada comodín irá en jokers/art/<id>.png (48x64, se
pinta entre el fondo y el borde); mientras no exista se usa el icono.
Uso: python3 tools/gen_joker_frames.py"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image, ImageDraw
from gen_placeholders import C, CARD_W, CARD_H, rounded_rect, SHADE, LIGHT, CLEAR

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "art", "placeholder", "jokers")


def bg():
    im = Image.new("RGBA", (CARD_W, CARD_H), CLEAR)
    rounded_rect(im, 0, 0, CARD_W - 1, CARD_H - 1, C["night"], C["ink"])
    px = im.load()
    for y in range(3, CARD_H - 3):
        for x in range(3, CARD_W - 3):
            # degradado suave hacia abajo y rombos tenues
            if y > CARD_H * 0.6 and (x + y) % 2 == 0 and y % 2 == 0:
                px[x, y] = C["plum"]
            elif (x + y) % 8 == 0 and (x - y) % 8 == 0:
                px[x, y] = C["plum"]
    return im


def border(rarity):
    col = {"common": "teal", "uncommon": "blue", "rare": "magenta", "legendary": "gold"}[rarity]
    im = Image.new("RGBA", (CARD_W, CARD_H), CLEAR)
    d = ImageDraw.Draw(im)
    px = im.load()
    # contorno de tinta con esquinas redondeadas
    d.rectangle([2, 0, CARD_W - 3, 0], fill=C["ink"])
    d.rectangle([2, CARD_H - 1, CARD_W - 3, CARD_H - 1], fill=C["ink"])
    d.rectangle([0, 2, 0, CARD_H - 3], fill=C["ink"])
    d.rectangle([CARD_W - 1, 2, CARD_W - 1, CARD_H - 3], fill=C["ink"])
    px[1, 1] = px[CARD_W - 2, 1] = px[1, CARD_H - 2] = px[CARD_W - 2, CARD_H - 2] = C["ink"]
    # banda de color de la rareza (2 px) con luz arriba-izquierda y sombra
    for i in (1, 2):
        d.rectangle([i, i, CARD_W - 1 - i, CARD_H - 1 - i], outline=C[col])
    d.line([(2, 1), (CARD_W - 3, 1)], fill=C[LIGHT.get(col, col)])
    d.line([(1, 2), (1, CARD_H - 3)], fill=C[LIGHT.get(col, col)])
    d.line([(2, CARD_H - 2), (CARD_W - 3, CARD_H - 2)], fill=C[SHADE.get(col, col)])
    d.line([(CARD_W - 2, 2), (CARD_W - 2, CARD_H - 3)], fill=C[SHADE.get(col, col)])
    # filo interior de tinta que separa el borde del dibujo
    d.rectangle([3, 3, CARD_W - 4, CARD_H - 4], outline=C["ink"])
    # cuanto más rara, más adorno en el borde
    if rarity in ("uncommon", "rare", "legendary"):
        for cx, cy in ((2, 2), (CARD_W - 3, 2), (2, CARD_H - 3), (CARD_W - 3, CARD_H - 3)):
            d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=C[LIGHT.get(col, col)], outline=C["ink"])
    if rarity in ("rare", "legendary"):
        # gemas en el centro de los lados
        for cx, cy in ((CARD_W // 2, 2), (CARD_W // 2, CARD_H - 3), (2, CARD_H // 2), (CARD_W - 3, CARD_H // 2)):
            d.polygon([(cx, cy - 2), (cx + 2, cy), (cx, cy + 2), (cx - 2, cy)], fill=C["cream"] if rarity == "legendary" else C["pink"], outline=C["ink"])
    if rarity == "legendary":
        # corona en lo alto
        d.polygon([(17, 4), (19, 0), (21, 3), (24, -1), (27, 3), (29, 0), (31, 4)], fill=C["gold"], outline=C["ink"])
        px[24, 1] = C["cream"]
    return im


if __name__ == "__main__":
    bg().save(os.path.join(OUT, "joker_bg.png"))
    for r in ("common", "uncommon", "rare", "legendary"):
        border(r).save(os.path.join(OUT, "border_%s.png" % r))
    print("ok")
