class_name Rival
extends GameModifier
## Rival de una mesa normal del barrio: juega en tu misma mesa. Cada pocos
## segundos (cuando no tienes una carta levantada) levanta dos cartas: si son
## pareja se la lleva (y esos puntos ya no son tuyos); si no, las enseña y las
## vuelve a tapar, así que también te da pistas.
##
## Recuerda lo que ve (tus fallos, sus fallos, la vista previa) según su
## atención y lo va olvidando. Cada uno tiene su carácter: despistado, fino,
## avaricioso (va a por las cartas de efecto) o tramposo (a veces mira).
## Usa el rng del motor en los ticks, así que la repetición sale igual.

## Plantilla de los rivales. every: segundos entre turnos; skill: probabilidad
## de ir a por una pareja que recuerda; attention: probabilidad de recordar una
## carta que ve; forget: probabilidad de olvidar cada carta en su turno;
## cheat: probabilidad de mirar la pareja de su primera carta; greedy: prefiere
## cartas de efecto o con edición; target: el mínimo de puntos de la mesa se
## multiplica por esto (te quita parejas).
const ROSTER := {
	"lola": {"name": "LOLA REDES", "district": "puerto", "style": "DESPISTADA",
		"bio": "VENDE PESCADO EN LA LONJA DESDE LOS DOCE AÑOS. LO RECUERDA TODO, MENOS DONDE HA DEJADO LAS CARTAS.",
		"every": 6, "skill": 0.4, "attention": 0.45, "forget": 0.25, "cheat": 0.0, "greedy": false, "target": 0.9,
		"color": Color("#ff86b0"),
		"hello": ["¿PAREJAS? ¡YO CREIA QUE ESTO ERA EL BINGO!", "UY, ¿YA EMPEZAMOS? ESPERA QUE ME SECO LAS MANOS."],
		"win": ["¡ANDA! ¡SI HE GANADO Y TODO!"], "lose": ["BUENO, MAÑANA TE TRAIGO UNOS BOQUERONES."]},
	"brea": {"name": "CAPITAN BREA", "district": "puerto", "style": "FINO",
		"bio": "CUARENTA AÑOS CONTANDO CONTENEDORES. NO SE LE ESCAPA UNA CARTA, PERO PIENSA DESPACIO.",
		"every": 8, "skill": 0.95, "attention": 0.9, "forget": 0.03, "cheat": 0.0, "greedy": false, "target": 0.7,
		"color": Color("#6fd6ff"),
		"hello": ["EN MI BARCO NADIE OLVIDA DONDE ESTA CADA COSA.", "MIRA BIEN, GRUMETE. YO YA HE MIRADO."],
		"win": ["AL PUERTO SE VIENE APRENDIDO."], "lose": ["BUENA TRAVESIA. ME QUITO LA GORRA."]},
	"nico": {"name": "NICO TRAPICHEO", "district": "puerto", "style": "AVARICIOSO",
		"bio": "TIENE UN PUESTO EN EL BAZAR QUE NUNCA ABRE. SOLO LE INTERESAN LAS CARTAS QUE BRILLAN.",
		"every": 5, "skill": 0.75, "attention": 0.6, "forget": 0.12, "cheat": 0.0, "greedy": true, "target": 0.8,
		"color": Color("#ffcc4d"),
		"hello": ["LO QUE BRILLA ES MIO. LO DEMAS, TODO TUYO.", "¿ESA CARTA DORADA? YA TIENE DUEÑO."],
		"win": ["UN PLACER HACER NEGOCIOS."], "lose": ["ESTO NO ESTABA EN EL TRATO."]},
	"sirena": {"name": "LA SIRENA", "district": "puerto", "style": "TRAMPOSA",
		"bio": "CANTA EN EL CHIRINGUITO Y JUEGA EN EL ESPIGON. DICEN QUE VE LAS CARTAS A TRAVES DEL AGUA.",
		"every": 6, "skill": 0.6, "attention": 0.6, "forget": 0.15, "cheat": 0.3, "greedy": false, "target": 0.75,
		"color": Color("#22b5a5"),
		"hello": ["NO MIRES MIS MANOS, MIRA LA MESA.", "LAS OLAS ME CUENTAN SECRETOS."],
		"win": ["LA MAREA SIEMPRE GANA."], "lose": ["HOY EL MAR ESTABA DE TU PARTE."]},
}

var data: Dictionary
## Lo que cree que hay en cada sitio: índice -> CardData.
var memory := {}
var _wait := 0


func _init(rival_id: String) -> void:
	id = rival_id
	data = ROSTER[rival_id]
	_wait = int(data["every"])


static func for_district(district: String) -> Array:
	var out: Array = []
	for k in ROSTER:
		if ROSTER[k]["district"] == district:
			out.append(k)
	return out


func on_start(e: GameEngine) -> void:
	memory.clear()
	# la vista previa: también la ve él (menos que tú)
	for i in e.cards.size():
		if not e.matched[i] and e.rng.next_float() < float(data["attention"]) * 0.35:
			memory[i] = e.cards[i]


func on_miss(e: GameEngine) -> void:
	for i in [e.first, e.second]:
		if i >= 0 and e.rng.next_float() < float(data["attention"]):
			memory[i] = e.cards[i]


func on_match(_e: GameEngine, a: int, b: int) -> void:
	memory.erase(a)
	memory.erase(b)


func on_tick(e: GameEngine) -> void:
	_wait -= 1
	if _wait > 0:
		return
	# no juega mientras tienes una carta levantada: espera al siguiente segundo
	if e.first != -1 or e.locked:
		return
	_wait = int(data["every"])
	_turn(e)


func _turn(e: GameEngine) -> void:
	var hidden := e.hidden_indices()
	if hidden.size() < 4:
		return  # la última pareja es tuya
	for k in memory.keys():
		if not hidden.has(k) or e.rng.next_float() < float(data["forget"]):
			memory.erase(k)
	var pick := _known_pair(e, hidden)
	if pick.is_empty() or e.rng.next_float() >= float(data["skill"]):
		pick = _guess(e, hidden)
	var a: int = pick[0]
	var b: int = pick[1]
	if e.is_pair(e.cards[a], e.cards[b]):
		memory.erase(a)
		memory.erase(b)
		e.rival_take(a, b, id)
	else:
		e.rival_show(a, b, id)
		for i in [a, b]:
			if e.rng.next_float() < float(data["attention"]):
				memory[i] = e.cards[i]


## Una pareja que cree conocer (el avaricioso prefiere las que brillan).
func _known_pair(e: GameEngine, hidden: Array) -> Array:
	var found: Array = []
	var keys := memory.keys()
	keys.sort()
	for i in keys:
		for j in keys:
			if j > i and hidden.has(i) and hidden.has(j) and e.is_pair(memory[i], memory[j]):
				found.append([i, j])
	if found.is_empty():
		return []
	if data["greedy"]:
		var shiny := found.filter(func(p): return _shiny(memory[p[0]]))
		if not shiny.is_empty():
			return shiny[0]
	return found[0]


## Levanta una carta que no conoce y, si recuerda (o mira) su pareja, va a por
## ella; si no, otra que no conozca.
func _guess(e: GameEngine, hidden: Array) -> Array:
	var unknown := hidden.filter(func(i): return not memory.has(i))
	if unknown.size() < 2:
		unknown = hidden.duplicate()
	var a: int = unknown[e.rng.next_int(unknown.size())]
	for k in memory:
		if k != a and hidden.has(k) and e.is_pair(memory[k], e.cards[a]):
			return [a, k]
	if e.rng.next_float() < float(data["cheat"]):
		for j in hidden:
			if j != a and e.is_pair(e.cards[a], e.cards[j]):
				return [a, j]
	var rest := unknown.filter(func(i): return i != a)
	if rest.is_empty():
		rest = hidden.filter(func(i): return i != a)
	return [a, rest[e.rng.next_int(rest.size())]]


static func _shiny(c: CardData) -> bool:
	return c.special != "" or c.edition != ""
