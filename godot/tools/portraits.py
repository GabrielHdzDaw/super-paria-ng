"""Retratos de las figuras dibujados píxel a píxel (mitad superior 30 x 25).

Leyenda:
  .  fondo (rayas del color del palo)     k  tinta       K  dusk
  s  piel     S  sombra de piel   p  mejilla
  h  pelo     H  sombra de pelo
  g  oro      G  sombra de oro    c  crema   C  pergamino
  A  acento oscuro del palo       a  acento claro     L  brillo del acento
  r  rojo     y  cielo   b  azul   t  piedra   T  dusk (filo)   n  menta  N  teal
"""

# Cada fila: izquierda (9) + cabeza (13) + derecha (8) = 30 columnas.
KING = [
    ("...c.....", ".kgk.kgk.kgk.", "........"),
    ("..cTk....", ".kgggggggggk.", "........"),
    ("..cT.....", ".kgrggyggrgk.", "........"),
    ("..cT.....", ".kGGGGGGGGGk.", "........"),
    ("..cT.....", "hkssssssssskh", "........"),
    ("..cT.....", "hksHHsssHHskh", "........"),
    ("..cT.....", "hkscksssckSkh", "........"),
    ("..cT.....", "hkssssSsssSkh", "........"),
    ("..cT.....", "hkphhhhhhhpkh", "........"),
    ("..cT.....", "hkhhhrrrhhhkh", "........"),
    ("..cT.....", "HkHhhhhhhhHkH", "........"),
    (".kgggk...", "kHHhhhhhhhHHk", "........"),
    ("..kHk....", ".kHhhhhhhhHk.", "........"),
    ("..sk.kkAA", "AAkHhhhhhHkAA", "Akk....."),
    ("..kkAAAAA", "AAAkkHhHkkAAA", "AAAAk..."),
    ("..kLAAAAA", "AAgAAkkkAAgAA", "AAAALk.."),
    (".kaLAAAAA", "AAgAAAAAAAgAA", "AAAAaLk."),
    (".kaLAAAAA", "aAgAAAgAAAgAa", "AAAAaLk."),
    (".kaLAAAAA", "aAgAAgggAAgAa", "AAAAaLk."),
    (".kaLAAAAA", "aAgAAAgAAAgAa", "AAAAaLk."),
    (".kagggggg", "ggggggggggggg", "ggggaLk."),
    (".kaAAAAAA", "AAAAAAAAAAAAA", "AAAAAak."),
    (".kaaaaaaa", "aaaaaaaaaaaaa", "aaaaaak."),
    (".kaLaLaLa", "LaLaLaLaLaLaL", "aLaLaak."),
    (".kaaaaaaa", "aaaaaaaaaaaaa", "aaaaaak."),
]

QUEEN = [
    (".........", "......k......", "...k...."),
    (".........", ".....kgk.....", "..kpk..."),
    (".........", "....kgygk....", ".kpgpk.."),
    (".........", "..hkgggggkh..", "..kpk..."),
    (".........", ".hhkssssssskh", "...nk..."),
    (".........", "hhhksHsssHskh", "...n...."),
    (".........", "hhhkscksckSkh", "..Nn...."),
    (".........", "hhhkpssSsspkh", "..Nnk..."),
    (".........", "hhhkssrrrsskh", "...n...."),
    (".........", "hhhHkssssSkHh", "...nN..."),
    (".........", "hhhHHkkkkkHHh", "...n...."),
    (".........", "hHAAAksskAAAh", "..ksk..."),
    ("......kHH", "HAAAgcgcgAAAH", "Hkks...."),
    ("....kkhHA", "AAAAAgggAAAAA", "AHhkk..."),
    ("...khhAAA", "AAAAAAgAAAAAA", "AAAhhk.."),
    ("..khAAAAA", "AAgAAAAAAAgAA", "AAAAAhk."),
    (".kaLAAAAA", "AAgAAAAAAAgAA", "AAAAaLk."),
    (".kaLAAAAA", "aAgAAAgAAAgAa", "AAAAaLk."),
    (".kaLAAAAA", "aAgAAgggAAgAa", "AAAAaLk."),
    (".kaLAAAAA", "aAgAAAgAAAgAa", "AAAAaLk."),
    (".kacccccc", "ccccccccccccc", "ccccaLk."),
    (".kaAAAAAA", "AAAAAAAAAAAAA", "AAAAAak."),
    (".kaaaaaaa", "aaaaaaaaaaaaa", "aaaaaak."),
    (".kaLaLaLa", "LaLaLaLaLaLaL", "aLaLaak."),
    (".kaaaaaaa", "aaaaaaaaaaaaa", "aaaaaak."),
]

JACK = [
    (".........", ".............", "...cy.t."),
    (".........", "..kkkkkkkkk..", ".kcy.tTt"),
    (".........", ".kAAAAAAAAAkc", "y....kt."),
    (".........", ".kaLaLaLaLaky", ".....k.."),
    (".........", "kkkkkkkkkkkkk", ".....k.."),
    (".........", "hkhhhsssshhkh", ".....k.."),
    (".........", "hkscksssckskh", ".....k.."),
    (".........", "hkpsssSssspkh", ".....k.."),
    (".........", "hkshhhhhhhskh", ".....k.."),
    (".........", "hksssrrrssskh", ".....k.."),
    (".........", ".kSsssssssSk.", ".....k.."),
    (".........", "..kkSsssSkk..", ".....k.."),
    ("........k", "AAAAkssskAAAA", "k....k.."),
    ("....kkAAA", "AAgAAkkkAAgAA", "AAkksk.."),
    ("...kAAAAA", "AAgAAAAAAAgAA", "AAAAsk.."),
    ("..kLAAAAA", "AAgAAAAAAAgAA", "AAAALk.."),
    (".kaLAAAAA", "AAgAAAAAAAgAA", "AAAAaLk."),
    (".kaLAAAAA", "aAgAAAgAAAgAa", "AAAAaLk."),
    (".kaLAAAAA", "aAgAAgggAAgAa", "AAAAaLk."),
    (".kaLAAAAA", "aAgAAAgAAAgAa", "AAAAaLk."),
    (".kagggggg", "ggggggggggggg", "ggggaLk."),
    (".kaAAAAAA", "AAAAAAAAAAAAA", "AAAAAak."),
    (".kaaaaaaa", "aaaaaaaaaaaaa", "aaaaaak."),
    (".kaLaLaLa", "LaLaLaLaLaLaL", "aLaLaak."),
    (".kaaaaaaa", "aaaaaaaaaaaaa", "aaaaaak."),
]

PORTRAITS = {"K": KING, "Q": QUEEN, "J": JACK}

for _name, _rows in PORTRAITS.items():
    assert len(_rows) == 25, _name
    for _i, (_l, _h, _r) in enumerate(_rows):
        assert (len(_l), len(_h), len(_r)) == (9, 13, 8), (_name, _i, len(_l), len(_h), len(_r))
