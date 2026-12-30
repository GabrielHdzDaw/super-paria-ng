class_name Districts
## Los barrios de Paria: cada mundo de la run es un barrio, con su mapa
## ilustrado, un nombre para cada sitio, sus rivales y una regla suave propia
## que se nota en todas sus mesas.

const ART := "res://assets/art/districts/"
## Ancho del mapa de un barrio (se recorre de izquierda a derecha).
const MAP_W := 1280.0

const LIST := [
	{"id": "puerto", "name": "EL PUERTO", "color": Color("#3f8fd8"),
		"start": "LA ESTACION",
		"boss": "EL FARO",
		"places": {
			"board": ["LA LONJA", "EL MUELLE", "LA PLAYA", "EL ESPIGON", "LA DARSENA", "EL CHIRINGUITO", "EL PASEO", "LAS GRUAS", "EL ASTILLERO", "LA CALA"],
			"elite": ["EL CLUB NAUTICO", "EL CASINO DEL PASEO"],
			"event": ["EL CALLEJON DE LAS REDES", "LA PARADA DEL 12", "LA CASETA DE SOCORRO", "LA ESCOLLERA"],
			"shop": ["EL BAZAR DEL PUERTO"],
			"joker": ["LA TABERNA DEL ANCLA", "EL VARADERO"],
			"card": ["EL MERCADILLO", "LA CASA DE EMPEÑOS"],
			"upgrade": ["EL TALLER DE REDES"],
			"mystery": ["LA NIEBLA", "EL ALMACEN CERRADO"],
		}},
	{"id": "casco", "name": "EL CASCO VIEJO", "color": Color("#c9762a"),
		"start": "LA PUERTA DE LA MURALLA",
		"boss": "LA CATEDRAL",
		"places": {
			"board": ["LA PLAZA MAYOR", "EL PUENTE VIEJO", "LA CUESTA DEL GATO", "EL MERCADO DE ABASTOS", "LA JUDERIA", "EL LAVADERO", "LA CALLE DEL PEZ", "EL CLAUSTRO", "LA PLAZUELA", "LA RIBERA"],
			"elite": ["EL PALACIO DEL MARQUES", "LA TORRE DEL RELOJ"],
			"event": ["LOS SOPORTALES", "EL ARCO DE LOS CIEGOS", "LA TABERNA DEL TUERTO", "EL PASADIZO"],
			"shop": ["ULTRAMARINOS PEPA"],
			"joker": ["LA CASA DEL ALQUIMISTA", "EL HERBOLARIO"],
			"card": ["LA IMPRENTA", "EL ANTICUARIO"],
			"upgrade": ["LA BIBLIOTECA"],
			"mystery": ["EL CALLEJON SIN SALIDA", "LA CRIPTA"],
		}},
	{"id": "centro", "name": "EL CENTRO", "color": Color("#22b5a5"),
		"start": "LA SALIDA DEL METRO",
		"boss": "LA ESTACION CENTRAL",
		"places": {
			"board": ["LA GRAN VIA", "LA ROTONDA", "EL PARQUE CENTRAL", "LA PARADA DE TAXIS", "EL CINE REX", "LA AVENIDA", "EL KIOSCO", "LA BIBLIOTECA PUBLICA", "EL PASO DE CEBRA", "LA FUENTE DE LOS PATOS"],
			"elite": ["EL AYUNTAMIENTO", "EL TEATRO REAL"],
			"event": ["EL ANDEN 3", "EL PASO SUBTERRANEO", "LA COLA DEL BANCO", "LA OBRA"],
			"shop": ["LAS GALERIAS"],
			"joker": ["LA TIENDA DE DISCOS", "EL BAZAR CHINO"],
			"card": ["LA PAPELERIA", "EL ESTANCO"],
			"upgrade": ["LA ACADEMIA"],
			"mystery": ["EL SOTANO", "LA OFICINA DE OBJETOS PERDIDOS"],
		}},
	{"id": "torres", "name": "LOS RASCACIELOS", "color": Color("#6fd6ff"),
		"start": "EL VESTIBULO",
		"boss": "LA TORRE PARIA",
		"places": {
			"board": ["LA PLANTA 12", "LA SALA DE JUNTAS", "LA PASARELA", "EL ASCENSOR DE CRISTAL", "LA CAFETERIA", "EL OPEN SPACE", "LA TERRAZA", "EL PARKING", "LA RECEPCION", "EL GIMNASIO"],
			"elite": ["EL DESPACHO DEL DIRECTOR", "LA BOLSA"],
			"event": ["LA AZOTEA", "LA MAQUINA DE CAFE", "EL HELIPUERTO", "LA SALA DE SERVIDORES"],
			"shop": ["EL ESCAPARATE"],
			"joker": ["EL LABORATORIO", "LA TIENDA DE GADGETS"],
			"card": ["LA COPISTERIA", "EL ARCHIVO"],
			"upgrade": ["EL CENTRO DE DATOS"],
			"mystery": ["LA PLANTA 13", "EL MONTACARGAS"],
		}},
	{"id": "feria", "name": "LA FERIA", "color": Color("#e0468f"),
		"start": "LA TAQUILLA",
		"boss": "LA NORIA",
		"places": {
			"board": ["EL TIOVIVO", "LOS COCHES DE CHOQUE", "LA CASETA DE TIRO", "EL ALGODON DE AZUCAR", "LA MONTAÑA RUSA", "EL LABERINTO DE ESPEJOS", "LA PISTA DE BAILE", "LOS CHURROS", "LA CANASTA", "EL PULPO"],
			"elite": ["LA CARPA DEL CIRCO", "EL PALACIO DEL TERROR"],
			"event": ["EL TREN DE LA BRUJA", "LA CASA DE LA ADIVINA", "EL ESCENARIO", "LA FUERZA BRUTA"],
			"shop": ["LA TOMBOLA"],
			"joker": ["LA CASETA DE LOS PATITOS", "EL CAÑON HUMANO"],
			"card": ["LA RULETA", "EL MAGO DE LAS CARTAS"],
			"upgrade": ["LA CARAVANA DEL FORZUDO"],
			"mystery": ["LA CARPA CERRADA", "EL HUEVO SORPRESA"],
		}},
]


## La regla de cada barrio: [nombre, explicación].
const RULES := {
	"puerto": ["LA MAREA", "CADA 20 S LA MAREA CAMBIA DE SITIO DOS CARTAS TAPADAS."],
	"casco": ["CALLEJONES", "LAS CALLES SON ESTRECHAS: VES LAS CARTAS UN 25 % MENOS AL EMPEZAR."],
	"centro": ["EL METRO", "CADA 25 S PASA EL METRO Y SE ENSEÑA UN MOMENTO UNA PAREJA TAPADA."],
	"torres": ["VERTIGO", "LOS FALLOS CUESTAN UN 25 % MAS DE TIEMPO."],
	"feria": ["LA TOMBOLA", "1 DE CADA 5 PAREJAS TE TOCA 5000 GEMAS."],
}


static func of(ante: int) -> Dictionary:
	return LIST[(ante - 1) % LIST.size()]


static func name_of(ante: int) -> String:
	return of(ante)["name"]


## Mapa ilustrado del barrio, o null si aún no lo tiene.
static func map_texture(ante: int) -> Texture2D:
	var p: String = ART + of(ante)["id"] + "_map.png"
	return load(p) if ResourceLoader.exists(p) else null


## Fondo del lugar ("shop", "event"...) en este barrio, o null.
static func backdrop(ante: int, kind: String) -> Texture2D:
	var p: String = ART + "%s_%s.png" % [of(ante)["id"], kind]
	return load(p) if ResourceLoader.exists(p) else null


## Nombre de un sitio del mapa. Fijo para cada destino de la run (no cambia
## al volver al mapa) y sin repetir dentro del mismo barrio si se puede.
static func place(ante: int, map: Array, r: int, c: int) -> String:
	var d := of(ante)
	if r < 0:
		return d.get("start", "INICIO")
	var kind: String = map[r][c]["kind"]
	if kind == "boss":
		return d.get("boss", "JEFE")
	var places: Dictionary = d.get("places", {})
	var names: Array = places.get(kind, [])
	if names.is_empty():
		return ""
	# cuántos destinos de este tipo hay antes que este, recorriendo el mapa
	var k := 0
	for rr in r + 1:
		for cc in map[rr].size():
			if rr == r and cc == c:
				break
			if map[rr][cc]["kind"] == kind:
				k += 1
	return names[(k + ante * 3) % names.size()]


static func rule_of(ante: int) -> Array:
	return RULES[of(ante)["id"]]


## Modificador con la regla del barrio para sus mesas (null si no cambia
## nada en el motor: los Callejones acortan la vista previa desde la run).
static func rule_modifier(ante: int) -> GameModifier:
	var id: String = of(ante)["id"]
	if id == "casco":
		return null
	return Rule.new(id)


class Rule extends GameModifier:
	var _t := 0

	func _init(district: String) -> void:
		id = "district_" + district

	func on_tick(e: GameEngine) -> void:
		_t += 1
		match id:
			"district_puerto":
				if _t % 20 == 0 and e.first == -1 and not e.locked:
					var hid := e.hidden_indices()
					if hid.size() >= 4:
						var a: int = hid[e.rng.next_int(hid.size())]
						var b: int = hid[e.rng.next_int(hid.size())]
						if a != b:
							e.swap(a, b)
							e.note("CAMBIA DOS CARTAS", "LA MAREA")
			"district_centro":
				if _t % 25 == 0:
					var hid := e.hidden_indices()
					for i in hid:
						for j in hid:
							if j > i and e.is_pair(e.cards[i], e.cards[j]):
								var both: Array[int] = [i, j]
								e.note("¡PASA!", "EL METRO")
								e.peek(both, "EL METRO")
								return

	func miss_cost_factor(_e: GameEngine) -> float:
		return 1.25 if id == "district_torres" else 1.0

	func on_match(e: GameEngine, _a: int, _b: int) -> void:
		if id == "district_feria" and e.rng.next_int(5) == 0:
			e.award_chips(GameUnits.BONUS, "Tómbola")


## Curva del paseo por el que van los destinos (la misma que dibuja
## tools/gen_districts.py).
static func path_y(x: float) -> float:
	return 178.0 + 24.0 * sin(x / 170.0)
