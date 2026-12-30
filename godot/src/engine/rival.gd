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
	# --- El Casco Viejo ---
	"remedios": {"name": "DOÑA REMEDIOS", "district": "casco", "style": "MEMORIONA",
		"bio": "SESENTA AÑOS JUGANDO AL TUTE EN LA PLAZA MAYOR. TARDA EN DECIDIRSE, PERO NO SE LE OLVIDA NADA.",
		"every": 9, "skill": 0.95, "attention": 0.85, "forget": 0.04, "cheat": 0.0, "greedy": false, "target": 0.7,
		"color": Color("#a74fb0"),
		"hello": ["SIENTATE, HIJO, QUE ESTO VA PARA RATO.", "YO ESTAS CARTAS YA LAS CONOCIA ANTES DE QUE NACIERAS."],
		"win": ["AY, QUE ME HAS DEJADO GANAR, ¿VERDAD?"], "lose": ["MUY BIEN, MUY BIEN. TOMA UN CARAMELO."]},
	"tito": {"name": "TITO", "district": "casco", "style": "NERVIOSO",
		"bio": "MONAGUILLO DE LA CATEDRAL. NO PARA QUIETO: LEVANTA CARTAS SIN PARAR Y SE LE OLVIDAN AL MOMENTO.",
		"every": 3, "skill": 0.3, "attention": 0.35, "forget": 0.35, "cheat": 0.0, "greedy": false, "target": 0.85,
		"color": Color("#d9363e"),
		"hello": ["¡RAPIDO, RAPIDO, QUE TOCAN A MISA!", "¡YO PRIMERO! ¡NO, TU! ¡NO, YO!"],
		"win": ["¡GANE! ¡GANE! ¡NO SE LO DIGAS AL CURA!"], "lose": ["JO... ¿LA REVANCHA DESPUES DE MISA?"]},
	"clemente": {"name": "DON CLEMENTE", "district": "casco", "style": "COLECCIONISTA",
		"bio": "ANTICUARIO DE LA CALLE DEL PEZ. SOLO SE AGACHA POR LAS PIEZAS RARAS: CARTAS DE EFECTO Y EDICIONES.",
		"every": 6, "skill": 0.8, "attention": 0.65, "forget": 0.1, "cheat": 0.0, "greedy": true, "target": 0.8,
		"color": Color("#c9762a"),
		"hello": ["ESA CARTA TIENE MAS DE CIEN AÑOS. Y SERA MIA.", "LO VULGAR SE LO DEJO A USTED."],
		"win": ["UNA PIEZA MAS PARA LA VITRINA."], "lose": ["HMM. TIENE USTED BUEN OJO."]},
	"zurda": {"name": "LA ZURDA", "district": "casco", "style": "TRAMPOSA",
		"bio": "NADIE SABE DE QUE VIVE. EN LOS SOPORTALES DICEN QUE TIENE UNA MANO PARA JUGAR Y OTRA PARA MIRAR.",
		"every": 5, "skill": 0.55, "attention": 0.55, "forget": 0.15, "cheat": 0.35, "greedy": false, "target": 0.75,
		"color": Color("#6e2f8a"),
		"hello": ["MIRA MI MANO DERECHA. ESO, MUY BIEN.", "EN ESTE BARRIO LAS CARTAS HABLAN. CONMIGO."],
		"win": ["NADIE VE LA IZQUIERDA."], "lose": ["TE ESTARE VIGILANDO."]},
	# --- El Centro ---
	"marga": {"name": "MARGA DEL TURNO", "district": "centro", "style": "METODICA",
		"bio": "FUNCIONARIA DE VENTANILLA. LO APUNTA TODO, LO ORDENA TODO Y LEVANTA LAS CARTAS POR RIGUROSO ORDEN.",
		"every": 6, "skill": 0.85, "attention": 0.75, "forget": 0.08, "cheat": 0.0, "greedy": false, "target": 0.75,
		"color": Color("#c4f0ff"),
		"hello": ["COJA NUMERO Y ESPERE SU TURNO.", "TODO ESTO HAY QUE HACERLO POR DUPLICADO."],
		"win": ["SU SOLICITUD HA SIDO DENEGADA."], "lose": ["SELLADO Y APROBADO. VUELVA MAÑANA."]},
	"rayo": {"name": "RAYO", "district": "centro", "style": "RAPIDO",
		"bio": "REPARTIDOR EN PATINETE. JUEGA ENTRE PEDIDO Y PEDIDO, A TODA PRISA Y SIN MIRAR DOS VECES.",
		"every": 3, "skill": 0.5, "attention": 0.5, "forget": 0.2, "cheat": 0.0, "greedy": false, "target": 0.8,
		"color": Color("#ffcc4d"),
		"hello": ["¡TENGO SIETE PEDIDOS, VAMOS!", "EN DIEZ MINUTOS O GRATIS."],
		"win": ["¡ENTREGADO!"], "lose": ["BUAH, ME HA SALIDO UN PEDIDO. ¡OTRO DIA!"]},
	"vale": {"name": "VALE VIRAL", "district": "centro", "style": "AVARICIOSA",
		"bio": "INFLUENCER CON UN MILLON DE SEGUIDORES. SOLO JUEGA LAS CARTAS QUE QUEDAN BIEN EN CAMARA.",
		"every": 5, "skill": 0.75, "attention": 0.6, "forget": 0.12, "cheat": 0.0, "greedy": true, "target": 0.8,
		"color": Color("#ff86b0"),
		"hello": ["¡HOLA, MIS AMORES! HOY JUGAMOS CONTRA UN DESCONOCIDO.", "ESA CARTA BRILLANTE ES PURO CONTENIDO."],
		"win": ["¡DADLE A LIKE SI HE GANADO!"], "lose": ["ESTO LO CORTO EN EL VIDEO."]},
	"trilero": {"name": "EL TRILERO", "district": "centro", "style": "TRAMPOSO",
		"bio": "MONTA SU MESITA EN LA GRAN VIA Y LA RECOGE EN CUANTO VE UN GUARDIA. SIEMPRE SABE DONDE ESTA LA BOLITA.",
		"every": 6, "skill": 0.5, "attention": 0.55, "forget": 0.15, "cheat": 0.4, "greedy": false, "target": 0.75,
		"color": Color("#22b5a5"),
		"hello": ["¿DONDE ESTA LA PAREJA? ¿DONDE ESTA?", "AQUI NO HAY TRUCO, JEFE."],
		"win": ["LA MANO ES MAS RAPIDA QUE LA VISTA."], "lose": ["¡LA POLI! ¡ME LARGO!"]},
	# --- Los Rascacielos ---
	"valdes": {"name": "SRA. VALDES", "district": "torres", "style": "IMPLACABLE",
		"bio": "DIRECTORA GENERAL DE TODO. NO PIERDE EL TIEMPO Y NO PIERDE UNA CARTA.",
		"every": 5, "skill": 0.95, "attention": 0.9, "forget": 0.03, "cheat": 0.0, "greedy": false, "target": 0.65,
		"color": Color("#e8d3a8"),
		"hello": ["TIENE CINCO MINUTOS. APROVECHELOS.", "MI AGENDA NO TIENE HUECO PARA PERDER."],
		"win": ["SIGUIENTE REUNION."], "lose": ["INTERESANTE. LE ENVIARE UNA OFERTA."]},
	"becario": {"name": "EL BECARIO", "district": "torres", "style": "AGOBIADO",
		"bio": "LLEVA TRES AÑOS DE BECARIO. HACE MIL COSAS A LA VEZ Y NINGUNA BIEN, PERO NO PARA.",
		"every": 4, "skill": 0.45, "attention": 0.4, "forget": 0.3, "cheat": 0.0, "greedy": false, "target": 0.85,
		"color": Color("#8af0c8"),
		"hello": ["PERDONA, ¿ESTO ES LA REUNION DE LAS DOCE?", "ME HAN DICHO QUE JUEGUE CONTIGO. CREO."],
		"win": ["¿ESTO CUENTA PARA EL CONTRATO?"], "lose": ["VALE, LO APUNTO EN EL EXCEL."]},
	"toni": {"name": "TONI BOLSA", "district": "torres", "style": "AVARICIOSO",
		"bio": "BROKER DE LA PLANTA 40. COMPRA LO QUE SUBE, VENDE LO QUE BAJA Y SE QUEDA LO QUE BRILLA.",
		"every": 4, "skill": 0.8, "attention": 0.65, "forget": 0.1, "cheat": 0.0, "greedy": true, "target": 0.75,
		"color": Color("#ffcc4d"),
		"hello": ["COMPRO TODAS TUS CARTAS DORADAS. AL DOBLE.", "EL MERCADO ESTA ALCISTA, COLEGA."],
		"win": ["DIVIDENDOS, BABY."], "lose": ["CRASH. VENDO TODO."]},
	"null": {"name": "NULL", "district": "torres", "style": "HACKER",
		"bio": "NADIE LE HA VISTO LA CARA FUERA DE LA SALA DE SERVIDORES. DICEN QUE LEE LAS CARTAS EN EL CODIGO.",
		"every": 6, "skill": 0.65, "attention": 0.7, "forget": 0.1, "cheat": 0.45, "greedy": false, "target": 0.7,
		"color": Color("#8af0c8"),
		"hello": ["ACCESO CONCEDIDO.", "TU MESA TIENE UN AGUJERO DE SEGURIDAD."],
		"win": ["01000111 01000111."], "lose": ["ERROR 404: VICTORIA NO ENCONTRADA."]},
	# --- La Feria ---
	"zambini": {"name": "EL GRAN ZAMBINI", "district": "feria", "style": "ILUSIONISTA",
		"bio": "MAGO DE LA CARPA DEL CIRCO. SACA CONEJOS DEL SOMBRERO Y PAREJAS DE DONDE NO LAS HAY.",
		"every": 5, "skill": 0.6, "attention": 0.6, "forget": 0.15, "cheat": 0.5, "greedy": false, "target": 0.7,
		"color": Color("#d9363e"),
		"hello": ["ELIJA UNA CARTA. CUALQUIER CARTA.", "¡Y AHORA... LA DESAPARECERE!"],
		"win": ["¡TACHAN!"], "lose": ["UN MAGO NUNCA REVELA... QUE HA PERDIDO."]},
	"olga": {"name": "MADAME OLGA", "district": "feria", "style": "VIDENTE",
		"bio": "LEE EL FUTURO EN UNA BOLA DE CRISTAL. EL FUTURO, Y A VECES LAS CARTAS TAPADAS.",
		"every": 7, "skill": 0.9, "attention": 0.8, "forget": 0.06, "cheat": 0.3, "greedy": false, "target": 0.7,
		"color": Color("#a74fb0"),
		"hello": ["YA SE COMO TERMINA ESTO, QUERIDO.", "LAS CARTAS ME HABLAN. TE MENCIONAN MUCHO."],
		"win": ["LO VI VENIR."], "lose": ["ESTO NO SALIA EN LA BOLA..."]},
	"paco": {"name": "PACO TOMBOLA", "district": "feria", "style": "AVARICIOSO",
		"bio": "DUEÑO DE LA TOMBOLA. SIEMPRE TOCA, PERO NUNCA A TI: LOS PREMIOS GORDOS SE LOS QUEDA EL.",
		"every": 4, "skill": 0.75, "attention": 0.6, "forget": 0.12, "cheat": 0.0, "greedy": true, "target": 0.8,
		"color": Color("#f2853a"),
		"hello": ["¡OTRA VUELTA, OTRO REGALO! PARA MI.", "¡SIEMPRE TOCA! ¡SIEMPRE TOCA!"],
		"win": ["¡EL PERRITO PILOTO SE QUEDA EN CASA!"], "lose": ["¡TOCO! ¡TOCO! ...¿A TI?"]},
	"pirulo": {"name": "PIRULO", "district": "feria", "style": "CAOTICO",
		"bio": "PAYASO DEL CIRCO. LEVANTA CARTAS A TODO TRAPO, SE RIE DE TODO Y NO SE ACUERDA DE NADA.",
		"every": 2, "skill": 0.25, "attention": 0.3, "forget": 0.45, "cheat": 0.0, "greedy": false, "target": 0.85,
		"color": Color("#6fd6ff"),
		"hello": ["¡HOLA, HOLA, CARACOLA!", "¿JUGAMOS A LAS PAREJAS O A LAS TARTAS?"],
		"win": ["¡JA JA JA! ¡NI YO ME LO CREO!"], "lose": ["¡BUAAA! *SE LE CAE LA NARIZ*"]},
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
