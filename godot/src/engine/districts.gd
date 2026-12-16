class_name Districts
## Los barrios de Paria: cada mundo de la run es un barrio, con su mapa
## ilustrado y un nombre para cada sitio. Por ahora solo el Puerto tiene mapa
## (boceto); el resto usa todavía la torre.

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
	{"id": "casco", "name": "EL CASCO VIEJO", "color": Color("#c9762a")},
	{"id": "centro", "name": "EL CENTRO", "color": Color("#22b5a5")},
	{"id": "torres", "name": "LOS RASCACIELOS", "color": Color("#6fd6ff")},
	{"id": "feria", "name": "LA FERIA", "color": Color("#e0468f")},
]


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


## Curva del paseo por el que van los destinos (la misma que dibuja
## tools/gen_districts.py).
static func path_y(x: float) -> float:
	return 178.0 + 24.0 * sin(x / 170.0)
