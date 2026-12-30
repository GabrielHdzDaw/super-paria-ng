"""Genera variantes de las fuentes OFL del juego. Requiere fonttools."""
from pathlib import Path
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1] / "assets/fonts"
OUTPUT = ROOT / "numbers"
OUTPUT.mkdir(exist_ok=True)


def sign(x):
    return (x > 0) - (x < 0)


def thicken(font, digit, dx, dy):
    key = font.getBestCmap()[ord(digit)]
    glyph = font["glyf"][key]
    assert all(flag & 1 for flag in glyph.flags)
    start = 0
    # Los contornos de estas fuentes solo tienen segmentos horizontales y
    # verticales. La normal izquierda apunta hacia fuera de la tinta también
    # en los huecos. Conservamos el ancho de avance y centramos el trazo.
    for end in glyph.endPtsOfContours:
        points = list(glyph.coordinates[start:end + 1])
        for i, (x, y) in enumerate(points):
            px, py = points[i - 1]
            nx, ny = points[(i + 1) % len(points)]
            assert x == nx or y == ny
            glyph.coordinates[start + i] = x - dx * sign(ny - py), y + dy * sign(nx - px)
        start = end + 1
    glyph.recalcBounds(font["glyf"])
    font["hmtx"][key] = font["hmtx"][key][0], glyph.xMin


for face, dx, dy in [("Jersey10", 19, 13), ("Jersey15", 20, 14),
                     ("Silkscreen", 21, 12), ("PressStart2P", 17, 12)]:
    path = ROOT / (face + "-Regular.ttf")
    font = TTFont(path, recalcTimestamp=False)
    for digit in "0123456789":
        thicken(font, digit, dx, dy)
    family = "SuperParia " + face
    for entry in font["name"].names:
        value = {1: family, 3: family + " 1.0", 4: family + " Regular",
                 6: "SuperParia" + face + "-Regular", 16: family}.get(entry.nameID)
        if value:
            entry.string = value.encode(entry.getEncoding())
    font.save(OUTPUT / path.name)
