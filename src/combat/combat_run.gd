class_name CombatRun
extends RefCounted
## Run de la versión de combate: un mazo, una vida y nueve enemigos seguidos.
## Tras cada victoria se elige una carta; antes de cada jefe hay una tienda.

enum Phase { FIGHT, REWARD, SHOP, WON, LOST }

const SAVE_KEYS := ["seed_value", "rolls", "deck_id", "style", "step", "phase", "hp", "max_hp", "gems", "offer", "shop", "shop_healed", "beaten"]
const PER_DISTRICT := 3
const REMOVE_PRICE := 30
const HEAL_PRICE := 25
const HEAL := 15
const REST := 6
const SKIP_HEAL := 6
const MIN_DECK := 8
const GUARD_CAP := 25

## Cada mazo son ocho parejas y una regla propia.
const DECKS := {
	"blade": {"name": "EL FILO", "back": "classic", "suit": "S", "hp": 60, "desc": "Con racha de 3 o más, cada ♠ hace 3 de daño extra.",
		"cards": ["5S", "6S", "7S", "8S", "JS", "4H", "4C", "5C"]},
	"wall": {"name": "LA MURALLA", "back": "miser", "suit": "C", "hp": 50, "desc": "Devuelves al enemigo la mitad de lo que para tu escudo.",
		"cards": ["5C", "6C", "7C", "QC", "5S", "6S", "7S", "4H"]},
	"pyre": {"name": "LA HOGUERA", "back": "blind", "suit": "D", "hp": 60, "desc": "Cada ♦ prende 2 de fuego extra.",
		"cards": ["5D", "6D", "7D", "8D", "JD", "4S", "5H", "5C"]},
	"blood": {"name": "LA SANGRE", "back": "arcane", "suit": "H", "hp": 42, "desc": "Cada ♥ también hiere al enemigo con lo que vale la cura.",
		"cards": ["5H", "6H", "7H", "QH", "5S", "7S", "4C", "4D"]},
}

## Qué hace cada enemigo, por turnos: [acción, cantidad, golpes]. `every` son
## los segundos que tarda en actuar. El aspecto sale de Cast.BOSSES.
const FOES := {
	"poltergeist": {"name": "POLTERGEIST", "hp": 30, "every": 10.0, "acts": [["hit", 5], ["hit", 6], ["swap", 1]],
		"trick": "Cambia cartas de sitio."},
	"hound": {"name": "EL SABUESO", "hp": 38, "every": 9.0, "acts": [["hit", 3, 2], ["hit", 7]],
		"trick": "Muerde rápido y seguido."},
	"shuffler": {"name": "EL BARAJADOR", "hp": 62, "every": 9.5, "acts": [["hit", 8], ["swap", 2], ["guard", 8], ["hit", 5, 2]],
		"trick": "Baraja la mesa y se cubre.", "boss": true},
	"fog": {"name": "LA NIEBLA", "hp": 58, "every": 9.5, "acts": [["guard", 10], ["hit", 10], ["hit", 8]],
		"trick": "Su escudo no para el fuego."},
	"broken_clock": {"name": "EL RELOJ ROTO", "hp": 64, "every": 10.0, "acts": [["hit", 7]], "faster": 0.8,
		"trick": "Cada ataque llega antes que el anterior."},
	"devourer": {"name": "EL DEVORADOR", "hp": 88, "every": 9.5, "acts": [["bite", 9], ["hit", 6, 2], ["bite", 12]],
		"trick": "Se cura con el daño que te hace.", "boss": true},
	"mirror": {"name": "EL ESPEJO", "hp": 84, "every": 9.0, "acts": [["hit", 10], ["guard", 12], ["hit", 6, 2]], "thorns": 2,
		"trick": "Cada golpe de ♠ te devuelve 2 de daño."},
	"drought": {"name": "LA SEQUÍA", "hp": 96, "every": 8.5, "acts": [["hit", 4, 3], ["break", 0], ["hit", 13]],
		"trick": "Evapora tu escudo."},
	"croupier": {"name": "EL GRAN CRUPIER", "hp": 150, "every": 9.0, "acts": [["hit", 13], ["swap", 3], ["hit", 6, 3], ["guard", 14], ["bite", 12]],
		"trick": "La casa se lo sabe todo.", "boss": true},
}
const ROUTE := ["poltergeist", "hound", "shuffler", "fog", "broken_clock", "devourer", "mirror", "drought", "croupier"]

## Valores que salen de premio en cada barrio.
const LOOT := [["6", "7", "8", "9", "J", "Q"], ["8", "9", "10", "J", "Q", "K", "A"], ["10", "J", "Q", "K", "K", "A", "A"]]
const SUIT_COLORS := {"S": Palette.CREAM, "H": Palette.PINK, "C": Palette.MINT, "D": Palette.ORANGE}
const SUIT_LABELS := {"S": "♠ DAÑO", "H": "♥ CURA", "C": "♣ ESCUDO", "D": "♦ FUEGO"}

var seed_value := 0
var rolls := 0
var deck_id := "blade"
## Modalidad de cartas (CardStyle). No cambia las reglas.
var style := CardStyle.CLASSIC
var deck: Array[CardData] = []
var step := 0
var phase := Phase.FIGHT
var hp := 0
var max_hp := 0
var gems := 0
var offer: Array = []
var shop: Array = []
var shop_healed := false
var beaten := 0


func _init(p_seed := -1, p_deck := "blade", p_style := CardStyle.CLASSIC) -> void:
	seed_value = randi() if p_seed < 0 else p_seed
	deck_id = p_deck
	style = p_style
	max_hp = DECKS[deck_id]["hp"]
	hp = max_hp
	for k in DECKS[deck_id]["cards"]:
		deck.append(card(k))


## Color de un palo en los textos: las cartas ilustradas de ♠ son azules.
static func suit_color(suit: String) -> Color:
	return Palette.CYAN if suit == "S" and CardStyle.square() else SUIT_COLORS[suit]


## Los dibujos no llevan número: la carta ilustrada enseña cuánto hace.
static func strength(c: CardData, deck_name := "") -> int:
	return effect(c, 1, deck_name)["n"] if CardStyle.square() else 0


static func info(c: CardData, deck_name := "") -> Array:
	return [[c.pretty(CardStyle.square()), suit_color(c.suit)], [describe(c, deck_name), Palette.CREAM]]


static func card(k: String) -> CardData:
	return CardData.new(k.right(1), k.left(-1))


## Cada tirada sale de la semilla y del número de tirada: al cargar la partida
## no cambian ni los premios ni la tienda.
func roll() -> SeededRng:
	rolls += 1
	return SeededRng.new(hash([seed_value, rolls]))


func foe_id() -> String:
	return ROUTE[mini(step, ROUTE.size() - 1)]


func foe() -> Dictionary:
	return FOES[foe_id()]


func district() -> int:
	return mini(step, ROUTE.size() - 1) / PER_DISTRICT


func is_boss() -> bool:
	return foe().get("boss", false)


## El motor ha terminado: guarda la vida y prepara lo siguiente.
func finish_fight(won: bool, hp_left: int) -> void:
	if phase != Phase.FIGHT:
		return
	hp = clampi(hp_left, 0, max_hp)
	if not won:
		phase = Phase.LOST
		return
	beaten += 1
	gems += 45 if is_boss() else 25
	if step == ROUTE.size() - 1:
		phase = Phase.WON
		return
	# un jefe cura más: se empieza el barrio siguiente con aire
	heal(max_hp / 2 if is_boss() else REST)
	offer = _cards(3)
	phase = Phase.REWARD


func heal(n: int) -> int:
	var before := hp
	hp = mini(max_hp, hp + n)
	return hp - before


func _cards(n: int) -> Array:
	var rng := roll()
	var out := []
	while out.size() < n:
		# el palo de tu mazo sale más a menudo
		var s: String = rng.weighted(["S", "H", "C", "D"], ["S", "H", "C", "D"].map(func(x): return 2.0 if x == DECKS[deck_id]["suit"] else 1.0))
		var k: String = rng.pick(LOOT[district()]) + s
		if not out.has(k):
			out.append(k)
	return out


## Elige la carta i del premio, o -1 para saltarla y curarte.
func take(i: int) -> bool:
	if phase != Phase.REWARD or i >= offer.size():
		return false
	if i < 0:
		heal(SKIP_HEAL)
	else:
		deck.append(card(offer[i]))
	offer = []
	step += 1
	if is_boss():
		shop = _cards(3).map(func(k): return {"card": k, "price": price(k), "sold": false})
		shop_healed = false
		phase = Phase.SHOP
	else:
		phase = Phase.FIGHT
	return true


static func price(k: String) -> int:
	return 25 + (15 if k.left(-1) in ["Q", "K", "A"] else 0)


func buy(i: int) -> bool:
	if phase != Phase.SHOP or i < 0 or i >= shop.size() or shop[i]["sold"] or gems < shop[i]["price"]:
		return false
	gems -= shop[i]["price"]
	shop[i]["sold"] = true
	deck.append(card(shop[i]["card"]))
	return true


func buy_heal() -> bool:
	if phase != Phase.SHOP or shop_healed or gems < HEAL_PRICE or hp >= max_hp:
		return false
	gems -= HEAL_PRICE
	shop_healed = true
	heal(HEAL)
	return true


func can_remove() -> bool:
	return phase == Phase.SHOP and gems >= REMOVE_PRICE and deck.size() > MIN_DECK


func remove(i: int) -> bool:
	if not can_remove() or i < 0 or i >= deck.size():
		return false
	gems -= REMOVE_PRICE
	deck.remove_at(i)
	return true


func leave_shop() -> void:
	if phase == Phase.SHOP:
		phase = Phase.FIGHT


func alive() -> bool:
	return phase not in [Phase.WON, Phase.LOST]


# --- Efectos --------------------------------------------------------------------

static func points(value: String) -> int:
	match value:
		"A": return 4
		"J", "Q": return 8
		"K": return 15
	return int(value)


## Lo que hace una pareja: {"kind", "n", "delay", "peek"}. `combo` empieza en 1.
static func effect(c: CardData, combo: int, deck_name := "") -> Dictionary:
	var base := float(points(c.value))
	if c.value == "A":
		base *= combo  # el as vale 4 por cada pareja de la racha
	else:
		base *= 1.0 + 0.25 * (combo - 1)
	var out := {"kind": {"S": "hit", "H": "heal", "C": "guard", "D": "burn"}[c.suit]}
	match c.suit:
		"S":
			if deck_name == "blade" and combo >= 3:
				base += 3
		"H": base *= 0.55
		"C": base *= 0.75
		"D":
			base *= 1.2
			if deck_name == "pyre":
				base += 2
	out["n"] = maxi(1, roundi(base))
	out["delay"] = 3.0 if c.value == "J" else 0.0
	out["peek"] = c.value == "Q"
	return out


## Texto corto de una carta para premios, tienda y mazo.
static func describe(c: CardData, deck_name := "") -> String:
	var e := effect(c, 1, deck_name)
	var t: String = {"hit": "%d de daño", "heal": "Cura %d", "guard": "%d de escudo", "burn": "%d de fuego"}[e["kind"]]
	t = TranslationServer.translate(t) % e["n"]
	match c.value:
		"A": t += " " + TranslationServer.translate("por cada pareja de la racha")
		"J": t += ". " + TranslationServer.translate("Retrasa 3 s al enemigo")
		"Q": t += ". " + TranslationServer.translate("Enseña una pareja")
	return t


# --- Guardado -------------------------------------------------------------------

func save(path: String) -> bool:
	var data := {"v": 1, "deck": deck.map(func(c): return c.key())}
	for k in SAVE_KEYS:
		data[k] = get(k)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(data)
	return true


static func restore(path: String) -> CombatRun:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	var data: Variant = f.get_var() if f else null
	if not data is Dictionary or data.get("v") != 1 or not DECKS.has(data.get("deck_id", "")):
		return null
	var r := CombatRun.new(data["seed_value"], data["deck_id"])
	for k in SAVE_KEYS:
		if data.has(k):  # las partidas de antes no guardaban la modalidad
			r.set(k, data[k])
	r.deck.assign(data["deck"].map(func(k): return card(k)))
	return r
