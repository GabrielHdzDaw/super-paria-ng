class_name Cast
## Quién se sienta a la mesa: el aspecto de cada rival, jefe y crupier, hecho
## con las piezas de Avatar y Fighter. Los nombres, reglas y frases de los
## rivales siguen en Rival.ROSTER y los de los jefes en Catalog.BOSSES.

## Rivales de los barrios (los mismos retratos que tools/gen_districts.py).
const RIVALS := {
	"lola": {"skin": "#f0b089", "hair": "#7a4632", "hair_style": "short", "body": "#22b5a5", "eyes": "dot", "brows": "up",
		"mouth": "open", "hat": "bandana", "hat_col": "#ff86b0", "extra": "earring"},
	"brea": {"skin": "#f0b089", "hair": "#fff3d9", "hair_style": "short", "body": "#1c2466", "eyes": "dot", "mouth": "flat",
		"beard": "#fff3d9", "hat": "captain", "hat_col": "#1c2466", "extra": "pipe"},
	"nico": {"skin": "#d99a6c", "hair": "#140b1f", "hair_style": "slick", "body": "#d9363e", "eyes": "shades",
		"mouth": "smile", "mustache": "#140b1f", "extra": "chain"},
	"sirena": {"skin": "#f0b089", "hair": "#22b5a5", "hair_style": "long", "body": "#6e2f8a", "eyes": "dot", "brows": "up",
		"mouth": "smile", "extra": "flower"},
	"remedios": {"skin": "#f0b089", "hair": "#fff3d9", "hair_style": "bun", "body": "#3d2a52", "eyes": "glasses",
		"mouth": "smile", "wrinkles": true, "collar": "ruff"},
	"tito": {"skin": "#f0b089", "hair": "#f2853a", "hair_style": "spiky", "body": "#d9363e", "collar": "ruff",
		"eyes": "wide", "mouth": "open", "brows": "up"},
	"clemente": {"skin": "#e8b090", "hair": "#8b8579", "hair_style": "bald", "body": "#7a4632", "eyes": "glasses",
		"mustache": "#8b8579", "mouth": "flat", "wrinkles": true, "collar": "tie"},
	"zurda": {"skin": "#d99a6c", "hair": "#140b1f", "hair_style": "long", "body": "#3d2a52", "eyes": "dot", "brows": "angry",
		"mouth": "smirk", "hat": "beret", "hat_col": "#8a1c3c", "extra": "earring"},
	"marga": {"skin": "#f0b089", "hair": "#7a4632", "hair_style": "bob", "body": "#1c2466", "eyes": "glasses",
		"mouth": "flat", "collar": "shirt"},
	"rayo": {"skin": "#c98a5c", "hair": "#140b1f", "hair_style": "short", "body": "#f2853a", "eyes": "dot",
		"mouth": "grin", "hat": "cap", "hat_col": "#ffcc4d"},
	"vale": {"skin": "#f0b089", "hair": "#e0468f", "hair_style": "long", "body": "#ff86b0", "eyes": "wide",
		"mouth": "red", "extra": "star"},
	"trilero": {"skin": "#e0a27a", "hair": "#140b1f", "hair_style": "slick", "body": "#8a1c3c", "eyes": "dot",
		"brows": "angry", "mouth": "smirk", "mustache": "#140b1f", "extra": "cig"},
	"valdes": {"skin": "#f0b089", "hair": "#fff3d9", "hair_style": "bob", "body": "#3d2a52", "eyes": "dot", "brows": "angry",
		"mouth": "flat", "collar": "shirt", "extra": "earring"},
	"becario": {"skin": "#f0b089", "hair": "#7a4632", "hair_style": "spiky", "body": "#fff3d9", "eyes": "glasses",
		"brows": "up", "mouth": "open", "collar": "tie", "hat": "headset"},
	"toni": {"skin": "#e8b090", "hair": "#ffcc4d", "hair_style": "slick", "body": "#1c2466", "eyes": "shades",
		"shade_col": "#ffcc4d", "mouth": "grin", "collar": "tie", "extra": "chain"},
	"null": {"skin": "#c98a5c", "hair": "#8af0c8", "hair_style": "short", "body": "#3d2a52", "eyes": "visor",
		"shade_col": "#8af0c8", "mouth": "flat"},
	"zambini": {"skin": "#f0b089", "hair": "#140b1f", "hair_style": "short", "body": "#3d2a52", "eyes": "dot", "brows": "up",
		"mouth": "smirk", "mustache": "#140b1f", "hat": "top", "hat_col": "#d9363e", "collar": "shirt", "glove": "#fff3d9"},
	"olga": {"skin": "#e0a27a", "hair": "#140b1f", "hair_style": "long", "body": "#43185a", "eyes": "closed",
		"mouth": "red", "hat": "veil", "hat_col": "#a74fb0", "extra": "crystal"},
	"paco": {"skin": "#e8b090", "hair": "#7a4632", "hair_style": "bald", "body": "#d9363e", "eyes": "dot",
		"mouth": "grin", "mustache": "#7a4632", "hat": "cap", "hat_col": "#d9363e", "extra": "chain"},
	"pirulo": {"skin": "#fff3d9", "hair": "#f2853a", "hair_style": "bald", "body": "#3d5ad6", "eyes": "wide",
		"mouth": "grin", "hat": "clown", "collar": "ruff", "glove": "#fff3d9"},
}

## Jefes. Un id que no esté aquí sale como un encapuchado con su icono.
const BOSSES := {
	"illusionist": {"skin": "#e8b090", "hair": "#6e2f8a", "hair_style": "slick", "body": "#6e2f8a", "eyes": "dot", "brows": "up",
		"mouth": "smirk", "mustache": "#43185a", "collar": "shirt", "glove": "#fff3d9", "extra": "star", "color": "#a74fb0",
		"hello": "NADA POR AQUI, NADA POR ALLA... ¿DONDE ESTABA TU CARTA?"},
	"collector": {"skin": "#e8b090", "hair": "#8b8579", "hair_style": "bald", "body": "#22b5a5", "eyes": "dot", "brows": "angry",
		"mouth": "flat", "mustache": "#8b8579", "collar": "tie", "extra": "monocle", "color": "#22b5a5",
		"hello": "QUE COMODINES TAN BONITOS. ME QUEDO UNO PRESTADO."},
	"watchmaker": {"skin": "#f0b089", "hair": "#fff3d9", "hair_style": "short", "body": "#7a4632", "eyes": "dot",
		"mouth": "flat", "beard": "#fff3d9", "hat": "bowler", "hat_col": "#7a4632", "extra": "monocle", "color": "#ffcc4d",
		"hello": "TU TIEMPO LO PONGO EN HORA YO."},
	"looking_glass": {"head": "mirror", "skin": "#c4f0ff", "body": "#3d5ad6", "eyes": "closed", "mouth": "red", "color": "#c4f0ff",
		"hello": "ESPEJITO, ESPEJITO... ¿QUIEN SE HA PERDIDO?"},
	"gambler": {"skin": "#c98a5c", "hair": "#140b1f", "hair_style": "slick", "body": "#8a1c3c", "eyes": "shades", "shade_col": "#d9363e",
		"mouth": "smirk", "collar": "shirt", "hat": "dealer", "hat_col": "#22b5a5", "extra": "cig", "color": "#f2853a",
		"hello": "¿DOBLE O NADA? YO SIEMPRE DIGO DOBLE."},
	"devourer": {"skin": "#a74fb0", "hair": "#43185a", "hair_style": "spiky", "body": "#43185a", "eyes": "wide", "brows": "angry",
		"mouth": "teeth", "color": "#e0468f", "hello": "TUS FICHAS HUELEN MUY BIEN. ¿ESTAN RECIEN HECHAS?"},
	"director": {"skin": "#f0b089", "hair": "#8b8579", "hair_style": "long", "body": "#140b1f", "eyes": "shades", "shade_col": "#ffcc4d",
		"mouth": "flat", "hat": "beret", "hat_col": "#d9363e", "collar": "scarf", "color": "#d9363e",
		"hello": "¡SILENCIO, SE RUEDA! ESCENA FINAL: TU DERROTA."},
	"shuffler": {"head": "card", "skin": "#fff3d9", "body": "#d9363e", "eyes": "dot", "brows": "up", "mouth": "smirk", "color": "#d9363e",
		"hello": "MEZCLO, CORTO Y VUELVO A MEZCLAR."},
	"broken_clock": {"head": "clock", "skin": "#fff3d9", "body": "#7a4632", "eyes": "wide", "mouth": "flat", "color": "#ffcc4d",
		"hello": "TIC, TAC, TIC... ¿YA ES TAN TARDE?"},
	"fog": {"head": "cloud", "skin": "#aaa395", "body": "#8b8579", "eyes": "closed", "mouth": "flat", "color": "#e8d3a8",
		"hello": "¿VES ALGO? YO TAMPOCO. QUE BIEN."},
	"two_faced": {"head": "split", "skin": "#fff3d9", "skin2": "#d9363e", "hair": "#140b1f", "hair_style": "slick", "body": "#140b1f",
		"eyes": "dot", "brows": "angry", "mouth": "smirk", "collar": "shirt", "color": "#ff86b0",
		"hello": "UNO DE NOSOTROS MIENTE. EL OTRO TAMBIEN."},
	"mirror": {"head": "mirror", "skin": "#6fd6ff", "body": "#1c2466", "eyes": "dot", "mouth": "smirk", "color": "#6fd6ff",
		"hello": "TU IZQUIERDA ES MI DERECHA. SUERTE."},
	"thief": {"skin": "#f0b089", "hair": "#43185a", "hair_style": "short", "body": "#43185a", "eyes": "shades", "shade_col": "#ffcc4d",
		"mouth": "smirk", "hat": "beret", "hat_col": "#43185a", "collar": "scarf", "glove": "#3d2a52", "color": "#a74fb0",
		"hello": "¿LOS PALOS? NO SE DE QUE ME HABLAS."},
	"drought": {"head": "sun", "skin": "#ffcc4d", "body": "#c9762a", "eyes": "dot", "brows": "angry", "mouth": "flat", "color": "#f2853a",
		"hello": "AQUI NO CAE NI UNA GOTA DE TIEMPO."},
	"poltergeist": {"head": "ghost", "skin": "#c4f0ff", "body": "#6fd6ff", "glove": "#c4f0ff", "eyes": "wide", "mouth": "open", "color": "#c4f0ff",
		"hello": "BUUU... ESA CARTA ACABA DE MOVERSE SOLA."},
	"taxman": {"skin": "#d99a6c", "hair": "#140b1f", "hair_style": "slick", "body": "#8b8579", "eyes": "glasses", "brows": "angry",
		"mouth": "flat", "hat": "bowler", "hat_col": "#3d2a52", "collar": "tie", "color": "#e8d3a8",
		"hello": "CADA ERROR LLEVA RECARGO. FIRME AQUI."},
	"hound": {"head": "dog", "skin": "#c9762a", "hat_col": "#7a4632", "body": "#7a4632", "eyes": "dot", "brows": "angry", "mouth": "flat",
		"color": "#f2853a", "hello": "SNIF, SNIF... BUSCA. ¡BUSCA LA PAREJA!"},
	"croupier": {"skin": "#e8b090", "hair": "#fff3d9", "hair_style": "slick", "body": "#8a1c3c", "eyes": "dot", "brows": "angry",
		"mouth": "smirk", "mustache": "#fff3d9", "hat": "dealer", "hat_col": "#ffcc4d", "collar": "shirt", "glove": "#fff3d9", "color": "#ffcc4d",
		"hello": "LA CASA SIEMPRE GANA. Y LA CASA SOY YO."},
}

## La primera mesa de la run no tiene rival: reparte ella.
const DEALER := {"skin": "#c98a5c", "hair": "#140b1f", "hair_style": "bun", "body": "#3d2a52", "eyes": "dot", "brows": "up",
	"mouth": "smile", "hat": "dealer", "hat_col": "#22b5a5", "collar": "shirt", "color": "#8af0c8"}


## Todo lo que se enseña de un enemigo ({"kind", "id"}, ver
## RoguelikeRun.table_enemy): name, style, color, spec, hello, win y lose. Los
## textos van sin traducir.
static func of(enemy: Dictionary) -> Dictionary:
	var id: String = enemy["id"]
	match enemy["kind"]:
		"rival":
			var r: Dictionary = Rival.ROSTER[id]
			return {"name": r["name"], "style": r["style"], "color": r["color"], "bio": r["bio"],
				"spec": RIVALS.get(id, _stranger("")), "hello": r["hello"], "win": r["win"], "lose": r["lose"]}
		"boss", "elite":
			var spec: Dictionary = BOSSES.get(id, _stranger(Catalog.boss_icon(id)))
			return {"name": Catalog.BOSSES[id]["name"], "style": "JEFE" if enemy["kind"] == "boss" else "MESA DIFICIL",
				"color": Color(spec["color"]), "bio": Catalog.BOSSES[id]["desc"], "spec": spec,
				"hello": [spec.get("hello", "TOMA ASIENTO. SI TE ATREVES.")],
				"win": ["LA MESA ES MIA."], "lose": ["ESTO NO SE QUEDA ASI."]}
	return {"name": "LA CRUPIER", "style": "REPARTE LAS CARTAS", "color": Color(DEALER["color"]), "bio": "",
		"spec": DEALER, "hello": ["BIENVENIDO A PARIA."], "win": ["LA CASA GANA."], "lose": ["¡BUENA MANO!"]}


static func _stranger(icon: String) -> Dictionary:
	var out := {"head": "hood", "skin": "#6e2f8a", "body": "#43185a", "eyes": "wide", "mouth": "teeth", "color": "#d9363e"}
	if ResourceLoader.exists(icon):
		out["emblem"] = icon
	return out
