extends Node
## Paleta "SuperParia 24". Es la única fuente de color del juego:
## si un color no está aquí, no se usa. Coincide con tools/gen_placeholders.py.

const INK := Color("#140b1f")
const NIGHT := Color("#261236")
const PLUM := Color("#43185a")
const VIOLET := Color("#6e2f8a")
const ORCHID := Color("#a74fb0")
const MAGENTA := Color("#e0468f")
const PINK := Color("#ff86b0")
const RED := Color("#d9363e")
const ORANGE := Color("#f2853a")
const GOLD := Color("#ffcc4d")
const CREAM := Color("#fff3d9")
const PARCHMENT := Color("#e8d3a8")
## Más claro que en los placeholders (#8b8579) para que el texto secundario se lea.
const STONE := Color("#aaa395")
const SKIN := Color("#f0b089")
const BROWN := Color("#7a4632")
const TEAL := Color("#22b5a5")
const MINT := Color("#8af0c8")
const CYAN := Color("#6fd6ff")
const BLUE := Color("#3d5ad6")
const NAVY := Color("#1c2466")
const MAROON := Color("#8a1c3c")
const DUSK := Color("#3d2a52")
const AMBER := Color("#c9762a")
const SKY := Color("#c4f0ff")

## Colores de los nombres de combo, de GREAT a GODLIKE.
const COMBO_COLORS := [CYAN, MINT, GOLD, ORANGE, MAGENTA, ORCHID, CREAM]

## Color de rareza de comodín.
const RARITY := {"common": TEAL, "uncommon": BLUE, "rare": MAGENTA, "legendary": GOLD}


func suit_color(suit: String) -> Color:
	if four_color():
		return {"H": RED, "D": BLUE, "S": INK, "C": TEAL}[suit]
	return RED if suit == "H" or suit == "D" else INK


## Baraja de 4 colores (opción de accesibilidad): ♦ azul y ♣ verde azulado.
func four_color() -> bool:
	if Engine.is_editor_hint():
		return false
	var s := get_node_or_null("/root/Session")
	return s != null and s.settings.get("four_color", false)

const BY_NAME := {
	"INK": INK, "NIGHT": NIGHT, "PLUM": PLUM, "VIOLET": VIOLET, "ORCHID": ORCHID,
	"MAGENTA": MAGENTA, "PINK": PINK, "RED": RED, "ORANGE": ORANGE, "GOLD": GOLD,
	"CREAM": CREAM, "PARCHMENT": PARCHMENT, "STONE": STONE, "SKIN": SKIN, "BROWN": BROWN,
	"TEAL": TEAL, "MINT": MINT, "CYAN": CYAN, "BLUE": BLUE, "NAVY": NAVY,
	"MAROON": MAROON, "DUSK": DUSK, "AMBER": AMBER, "SKY": SKY,
}


func named(n: String) -> Color:
	return BY_NAME.get(n, INK)
