class_name Catalog
extends RefCounted
## Comodines, mejoras, jefes y cartas especiales del modo Run.
## Los datos (nombre, rareza, texto) y su comportamiento (GameModifier) viven aquí.

const JOKERS := {
	"burning_heart": {"name": "Burning Heart", "rarity": "common", "desc": "Parejas de ♥: +3 s", "tag": "tiempo"},
	"royal_court": {"name": "Royal Court", "rarity": "common", "desc": "Parejas J/Q/K: +3 s", "tag": "tiempo"},
	"small_change": {"name": "Small Change", "rarity": "common", "desc": "Parejas A–5: +2 s", "tag": "tiempo"},
	"gold_rush": {"name": "Gold Rush", "rarity": "common", "desc": "Parejas de ♦: +5000 gemas", "tag": "oro"},
	"momentum": {"name": "Momentum", "rarity": "common", "desc": "+1 s por pareja con combo ≥ 3", "tag": "combo"},
	"hourglass": {"name": "Hourglass", "rarity": "uncommon", "desc": "+10 s al empezar cada mesa", "tag": "tiempo"},
	"calm_mind": {"name": "Calm Mind", "rarity": "uncommon", "desc": "1 de cada 2 fallos no resta tiempo", "tag": "guardia"},
	"pickpocket": {"name": "Pickpocket", "rarity": "uncommon", "desc": "+5000 gemas por combo cerrado", "tag": "oro"},
	"elephant_memory": {"name": "Elephant Memory", "rarity": "uncommon", "desc": "El primer fallo de cada mesa no rompe el combo", "tag": "guardia"},
	"clairvoyant": {"name": "Clairvoyant", "rarity": "uncommon", "desc": "Cada 3 parejas enseña dos cartas tapadas", "tag": "vista"},
	"greed": {"name": "Greed", "rarity": "rare", "desc": "Combos ×1,5, pero cada mesa empieza con −8 s", "tag": "combo"},
	"piggy_bank": {"name": "Piggy Bank", "rarity": "rare", "desc": "Tope de interés +15000", "tag": "oro"},
	"bargain_hunter": {"name": "Bargain Hunter", "rarity": "rare", "desc": "Tienda un 25 % más barata", "tag": "oro"},
	"second_chance": {"name": "Second Chance", "rarity": "rare", "desc": "Una vez por run, al agotarse el tiempo, +15 s", "tag": "guardia"},
	"four_leaf_clover": {"name": "Four-Leaf Clover", "rarity": "rare", "desc": "Parejas de ♣: +2 s y +5000 gemas", "tag": "oro"},
	# desbloqueables (ver UNLOCKS)
	"lucky_seven": {"name": "Lucky Seven", "rarity": "common", "desc": "Parejas de 7: 1 de cada 2 veces, +7 s", "tag": "tiempo"},
	"night_owl": {"name": "Night Owl", "rarity": "common", "desc": "Parejas de ♠: +2 s y +5000 gemas", "tag": "oro"},
	"twin_flames": {"name": "Twin Flames", "rarity": "uncommon", "desc": "Al cerrar un combo CRAZY o mayor: +4 s", "tag": "combo"},
	"fortune_teller": {"name": "Fortune Teller", "rarity": "uncommon", "desc": "Al empezar cada mesa enseña 4 cartas", "tag": "vista"},
	"insurance": {"name": "Insurance", "rarity": "uncommon", "desc": "El primer fallo de cada mesa no resta tiempo", "tag": "guardia"},
	"pawn_shop": {"name": "Pawn Shop", "rarity": "uncommon", "desc": "Vender un comodín devuelve su precio entero", "tag": "oro"},
	"alchemist": {"name": "Alchemist", "rarity": "rare", "desc": "Cartas de la tienda a mitad de precio", "tag": "oro"},
	"snowball": {"name": "Snowball", "rarity": "rare", "desc": "Combos ×(1 + 0,1 por mesa ganada en la run)", "tag": "combo"},
	"boss_hunter": {"name": "Boss Hunter", "rarity": "rare", "desc": "+40000 gemas al derrotar a un jefe", "tag": "oro"},
	"midas": {"name": "Midas", "rarity": "rare", "desc": "Las cartas Gold dan además +3 s", "tag": "tiempo"},
	# v0.4: vista
	"eagle_eye": {"name": "Eagle Eye", "rarity": "common", "desc": "La vista previa dura 1 s más", "tag": "vista"},
	"lighthouse": {"name": "Lighthouse", "rarity": "uncommon", "desc": "Tras un fallo, 1 de cada 2 veces enseña una carta tapada", "tag": "vista"},
	# legendarios: como mucho uno por run
	"the_twins": {"name": "The Twins", "rarity": "legendary", "desc": "Las cartas especiales activan su efecto dos veces", "tag": "leyenda"},
	"infinity": {"name": "Infinity", "rarity": "legendary", "desc": "El combo no tiene tope: tras GODLIKE cada pareja vale ×1,25", "tag": "leyenda"},
	"photographic_memory": {"name": "Photographic Memory", "rarity": "legendary", "desc": "Las cartas que ya has visto llevan una marca en el dorso", "tag": "leyenda"},
}

## Etiquetas de comodín. Con SET_SIZE comodines de la misma etiqueta se activa
## su bonus de set (los legendarios no forman set).
const TAGS := {
	"tiempo": {"name": "Tiempo", "bonus": "+5 s al empezar cada mesa"},
	"oro": {"name": "Oro", "bonus": "+15000 gemas por mesa superada"},
	"combo": {"name": "Combo", "bonus": "Combos ×1,25"},
	"vista": {"name": "Vista", "bonus": "Vista previa +1 s"},
	"guardia": {"name": "Guardia", "bonus": "Los fallos cuestan 1 s menos"},
	"leyenda": {"name": "Leyenda", "bonus": ""},
}
const SET_SIZE := 3

## Mazos iniciales. Se eligen al empezar la run.
const DECKS := {
	"classic": {"name": "Clásico", "desc": "♥ y ♠. Sin trucos."},
	"blind": {"name": "Ciego", "desc": "Sin previa salvo en multifase (0,5 s). Combos ×1,5"},
	"miser": {"name": "Avaro", "desc": "+50000 gemas al empezar; la tienda ofrece una carta menos"},
	"arcane": {"name": "Arcano", "desc": "Empieza con 4 cartas especiales; −10 s iniciales"},
}

## Niveles de Ascensión: cada uno añade su penalización a las anteriores.
## Ganar una run en el nivel N desbloquea el N+1.
const ASCENSION := [
	"Run normal",
	"Empiezas con 10000 gemas menos",
	"La tienda es un 20 % más cara",
	"Los fallos cuestan 1 s más",
	"El bonus de tiempo de cada barrio se reduce a la mitad",
	"Cada jefe tiene un segundo efecto",
	"Tope de interés −5000",
	"Las parejas dan 1,5 s en vez de 2",
	"Empiezas con 40 s",
]

## Acabados de carta: se suman a su efecto especial.
const EDITIONS := {
	"holo": {"name": "Holo", "desc": "+10000 puntos al emparejarla", "price": 6},
	"ghost": {"name": "Fantasma", "desc": "Fallar con ella no rompe el combo ni resta tiempo", "price": 6},
	"marked": {"name": "Marcada", "desc": "Su dorso enseña el valor: siempre sabes dónde está", "price": 5},
}

## Ediciones de comodín: salen a veces en la tienda (suplemento en el precio).
const JOKER_EDITIONS := {
	"holo": {"name": "Holo", "desc": "+10000 puntos por cada combo de 3 o más", "price": 3},
	"ghost": {"name": "Fantasma", "desc": "+4 s al empezar cada mesa", "price": 3},
	"gold": {"name": "Dorado", "desc": "+10000 gemas por mesa superada y se vende por 3 s más", "price": 3},
}
## Probabilidad (%) de que un comodín de la tienda salga con edición.
const JOKER_EDITION_CHANCE := 20

const BUFFS := {
	"fever_guard": {"name": "Fiebre persistente", "desc": "El primer fallo de cada Fiebre conserva el doble de puntos.", "icon": "thick_skin"},
	"extra_pocket": {"name": "Extra Pocket", "desc": "+1 hueco de comodín"},
	"second_wind": {"name": "Second Wind", "desc": "Cada mesa empieza con +8 s"},
	"sharp_eye": {"name": "Sharp Eye", "desc": "La vista previa dura 1 s más"},
	"thick_skin": {"name": "Thick Skin", "desc": "Los fallos cuestan 1 s menos"},
	"golden_touch": {"name": "Golden Touch", "desc": "+15000 gemas por mesa"},
	"shopaholic": {"name": "Shopaholic", "desc": "Tienda un 20 % más barata"},
	"compound_interest": {"name": "Compound Interest", "desc": "Tope de interés +10000"},
	"combo_master": {"name": "Combo Master", "desc": "+5000 gemas por combo cerrado"},
}

static func boss_icon(id: String) -> String:
	return "res://assets/art/placeholder/bosses/%s.png" % BOSSES[id].get("icon", id)

const BOSSES := {
	"illusionist": {"name": "Ilusionista", "desc": "Tras un fallo cambia dos cartas", "icon": "shuffler"},
	"collector": {"name": "Coleccionista", "desc": "Bloquea un comodín activo por fase", "icon": "thief"},
	"watchmaker": {"name": "Relojero", "desc": "Cada 5 s alterna pausa y tiempo doble", "icon": "broken_clock"},
	"looking_glass": {"name": "Espejo", "desc": "Cada fase invierte el orden de las cartas", "icon": "mirror"},
	"gambler": {"name": "Tahúr", "desc": "Combos ×1,5 y fallos ×2", "icon": "taxman"},
	"devourer": {"name": "Devorador", "desc": "Pierdes 5000 gemas por fallo", "icon": "drought"},
	"director": {"name": "Director", "desc": "Intercambio, espejo y doble penalización", "icon": "poltergeist"},
	"shuffler": {"name": "The Shuffler", "desc": "Cada 8 s intercambia dos cartas tapadas"},
	"broken_clock": {"name": "Broken Clock", "desc": "El tiempo corre 1,5×"},
	"fog": {"name": "The Fog", "desc": "Previa de 0,5 s y fallos de 300 ms"},
	"two_faced": {"name": "Two-Faced", "desc": "Pareja = mismo valor y color opuesto (7♥ + 7♠)"},
	"mirror": {"name": "The Mirror", "desc": "Tras cada fallo el tablero se refleja"},
	"thief": {"name": "The Thief", "desc": "Sin palos: solo ves el valor"},
	"drought": {"name": "Drought", "desc": "Las parejas no dan tiempo"},
	"poltergeist": {"name": "Poltergeist", "desc": "Tras cada pareja intercambia dos cartas tapadas"},
	"taxman": {"name": "The Taxman", "desc": "Los fallos cuestan el doble de tiempo"},
	"hound": {"name": "El Sabueso", "desc": "Te enseña una carta y tienes que encontrar su pareja"},
	"croupier": {"name": "El Gran Crupier", "desc": "Una mesa tras otra con las reglas de todos los jefes. Al final, una esfera de mesas"},
}

## Mejoras permanentes que se compran con almas entre runs.
## cost[i] = almas para pasar del nivel i al i + 1.
const META_UPGRADES := {
	"start_time": {"name": "Reloj de bolsillo", "desc": "+4 s al empezar la run", "cost": [8, 16, 28, 45, 70]},
	"start_chips": {"name": "Bolsa vieja", "desc": "+10000 gemas al empezar la run", "cost": [10, 22, 40]},
	"pair_time": {"name": "Pulso firme", "desc": "+0,25 s por pareja", "cost": [25, 55]},
	"miss_guard": {"name": "Sangre fría", "desc": "Los fallos cuestan un 10 % menos", "cost": [15, 35, 60]},
	"shop_discount": {"name": "Cliente fiel", "desc": "Todo un 5 % más barato en la tienda", "cost": [20, 45, 80]},
	"interest": {"name": "Hucha", "desc": "+5000 al tope de interés", "cost": [30, 65]},
	"start_joker": {"name": "Amuleto", "desc": "Empiezas con un comodín común al azar", "cost": [50]},
	"joker_slot": {"name": "Bolsillo extra", "desc": "+1 hueco de comodín", "cost": [120]},
}

## Jefes con varias fases: tras su primera mesa sale otra por cada entrada,
## sumando el efecto (o la regla) de esa fase al del jefe.
const BOSS_PHASES := {
	"director": [{"mod": "mirror"}, {"mod": "taxman"}],
	"looking_glass": [{}, {"mod": "poltergeist"}],
	"collector": [{}, {}],
	"illusionist": [{}],
	"watchmaker": [{}],
	"devourer": [{}],
	"shuffler": [{"mod": "poltergeist"}],
	"mirror": [{"mod": "shuffler"}, {"mod": "taxman"}],
	"fog": [{"mod": "broken_clock"}],
	"thief": [{"mod": "mirror"}, {"rules": {"pair_mode": "two_faced"}}],
	"two_faced": [{"rules": {"hide_suits": true}}],
	"drought": [{"mod": "taxman"}, {"mod": "broken_clock"}],
	"hound": [{}],
	"croupier": [{}, {}, {}, {}, {}, {}],
}

## Jefe final: siempre el del último barrio (y uno de cada cinco en infinito).
const FINAL_BOSS := "croupier"
## Sus mesas: cada una junta las reglas de varios jefes, que se van al limpiarla.
## Entre todas salen todos los jefes. La última, sin reglas, es la esfera.
const FINAL_STAGES := [
	["illusionist", "gambler"],
	["hound", "drought"],
	["thief", "two_faced", "looking_glass"],
	["watchmaker", "shuffler", "collector"],
	["fog", "broken_clock", "poltergeist"],
	["director", "mirror", "taxman", "devourer"],
	[],
]
## Segundos que da llegar a cada mesa siguiente del jefe final y a la esfera.
const FINAL_STAGE_TIME := 15.0
const SPHERE_TIME := 60.0
## La esfera: mesas de 3x3 alrededor del jugador. Tienen que ser pares, porque
## cada una lleva 9 cartas y el total debe repartirse en parejas (6 x 9 = 54).
const SPHERE_TABLES := 6
const SPHERE_SIDE := 3
const SPHERE_RULE := ["La esfera", "Gira la esfera y elige una mesa. Las parejas están repartidas entre todas"]


static func sphere_pairs() -> int:
	return SPHERE_TABLES * SPHERE_SIDE * SPHERE_SIDE / 2


## Reglas de reparto y presentación de una mesa del jefe final.
static func final_rules(stage: int) -> Dictionary:
	var ids: Array = FINAL_STAGES[stage]
	var out := {"solo": true, "called": false, "hide_suits": false, "pair_mode": "same", "stage": stage}
	if ids.is_empty():
		out.merge({"cols": SPHERE_SIDE * SPHERE_SIDE, "rows": SPHERE_TABLES, "panel": SPHERE_SIDE,
			"pairs": sphere_pairs(), "copies": 2, "time_bonus": SPHERE_TIME, "miss_show": 0.8}, true)
	elif stage > 0:
		out["time_bonus"] = FINAL_STAGE_TIME
	for b in ids:
		out.merge(boss_rules(b), true)
	return out


## Efectos de una mesa del jefe final. `skip`: el que ya lleva puesto por la
## Ascensión, para que no cuente dos veces.
static func final_mods(stage: int, skip := "") -> Array:
	var out: Array = []
	for b in FINAL_STAGES[stage]:
		var m := boss_modifier(b) if b != skip else null
		if m:
			out.append(m)
	return out


## Lo que hay que saber de una mesa del jefe final: [[nombre, texto], ...].
static func final_lines(stage: int) -> Array:
	if FINAL_STAGES[stage].is_empty():
		return [SPHERE_RULE]
	return FINAL_STAGES[stage].map(func(b): return [BOSSES[b]["name"], BOSSES[b]["desc"]])

## Eventos entre mesas: siempre dos opciones. Se resuelven en RoguelikeRun.
const EVENTS := {
	"merchant": {"name": "El mercader", "text": "Un hombre con un abrigo lleno de bolsillos te ofrece algo raro.",
		"options": [["Pagar 8 s", "Comodín raro al azar"], ["Seguir", "No pasa nada"]]},
	"chest": {"name": "Cofre cerrado", "text": "Un cofre con la cerradura oxidada. Algo hace tic-tac dentro.",
		"options": [["Abrirlo", "50 %: +30000 gemas. 50 %: −8 s"], ["Dejarlo", "No pasa nada"]]},
	"altar": {"name": "Altar de cristal", "text": "Un altar que refleja las cartas en mil colores.",
		"options": [["Ofrecer 4 s", "Una carta del mazo se vuelve Holo"], ["Rezar", "+5 s"]]},
	"fountain": {"name": "Fuente de los deseos", "text": "El agua devuelve el reflejo de una carta que aún no has visto.",
		"options": [["Dar 3 s", "Una carta del mazo se vuelve Marcada"], ["Beber", "+6 s"]]},
	"thief": {"name": "El ratero", "text": "Alguien te corta el paso con una sonrisa y una navaja de cartón.",
		"options": [["Pagar 5 s", "Te deja en paz"], ["No pagar", "Se lleva un comodín al azar"]]},
	"spirit": {"name": "Espíritu errante", "text": "Un fantasma amable quiere viajar dentro de una de tus cartas.",
		"options": [["Acogerlo", "Una carta se vuelve Fantasma; −4 s"], ["Espantarlo", "+10000 gemas"]]},
	"gambler": {"name": "El tahúr", "text": "Doble o nada, dice, barajando con una sola mano.",
		"options": [["Apostarlo todo", "50 %: dobla tus gemas. 50 %: pierdes la mitad"], ["No apostar", "No pasa nada"]]},
}

const SPECIAL_CARDS := {
	"gold": {"name": "Gold", "desc": "+15000 gemas al emparejarla", "price": 5, "weight": 2},
	"glass": {"name": "Glass", "desc": "+8 s; después se rompe y sale del mazo", "price": 3, "weight": 3},
	"clock": {"name": "Clock", "desc": "+4 s cada vez", "price": 4, "weight": 3},
	"bomb": {"name": "Bomb", "desc": "Enseña un momento las cartas tapadas vecinas", "price": 4, "weight": 2},
	# desbloqueables
	"steel": {"name": "Steel", "desc": "Su pareja suma +1 extra al combo", "price": 5, "weight": 2},
	"lucky": {"name": "Lucky", "desc": "1 de cada 3 veces: +25000 gemas", "price": 4, "weight": 2},
	"frozen": {"name": "Frozen", "desc": "Congela el reloj 5 s", "price": 5, "weight": 2},
	# solo en la modalidad ILUSTRADA (cartas cuadradas)
	"magnet": {"name": "Imán", "desc": "Enseña un momento una pareja tapada", "price": 4, "weight": 3, "style": "square"},
	"star": {"name": "Estrella", "desc": "+3000 puntos por cada pareja del combo actual", "price": 4, "weight": 3, "style": "square"},
	"shield": {"name": "Escudo", "desc": "El siguiente fallo de la mesa no resta tiempo ni rompe el combo", "price": 5, "weight": 2, "style": "square"},
	"bolt": {"name": "Rayo", "desc": "Empareja sola otra pareja tapada al azar", "price": 6, "weight": 1, "style": "square"},
	"lantern": {"name": "Linterna", "desc": "Enseña un momento su fila y su columna", "price": 4, "weight": 3, "style": "square"},
	"chest": {"name": "Cofre", "desc": "+5000 gemas por cada pareja hecha en la mesa (máx. 30000)", "price": 5, "weight": 2, "style": "square"},
	"rewind": {"name": "Rebobinar", "desc": "Devuelve 2 s por cada fallo de la mesa (máx. 8 s)", "price": 4, "weight": 3, "style": "square"},
	"dice": {"name": "Dado", "desc": "Baraja las cartas tapadas y luego las enseña todas un momento", "price": 3, "weight": 2, "style": "square"},
	# v0.9 ilustrada: cartas para construir el mazo. Combinan por palo, por
	# valor, por combo, por cartas de efecto, por ediciones y por tiempo.
	"bonfire": {"name": "Hoguera", "desc": "+2500 puntos por cada pareja de su palo hecha en la mesa", "price": 4, "weight": 3, "style": "square"},
	"court": {"name": "Corte", "desc": "+6000 puntos por cada pareja de figuras (J, Q, K) hecha en la mesa", "price": 5, "weight": 2, "style": "square"},
	"pennies": {"name": "Calderilla", "desc": "+4000 puntos por cada pareja de A–5 hecha en la mesa", "price": 4, "weight": 3, "style": "square"},
	"ladder": {"name": "Escalera", "desc": "+2000 puntos por su valor (A = 1, J = 11, Q = 12, K = 13)", "price": 3, "weight": 3, "style": "square"},
	"megaphone": {"name": "Megáfono", "desc": "Los combos que cierres en la mesa valen un 50 % más (se acumula)", "price": 6, "weight": 2, "style": "square"},
	"turbo": {"name": "Turbo", "desc": "Con combo x4 o más: +20000 puntos", "price": 4, "weight": 3, "style": "square"},
	"collector": {"name": "Coleccionista", "desc": "+3000 puntos por cada carta de efecto emparejada antes en la mesa", "price": 5, "weight": 2, "style": "square"},
	"seed": {"name": "Semilla", "desc": "Cada pareja que hagas después en la mesa da +1500 puntos (se acumula)", "price": 5, "weight": 2, "style": "square"},
	"golden_sand": {"name": "Arena dorada", "desc": "Cambia 5 s del reloj por 25000 puntos", "price": 4, "weight": 3, "style": "square"},
	"precision": {"name": "Precisión", "desc": "Si no has fallado en la mesa: +25000 puntos", "price": 4, "weight": 3, "style": "square"},
	"echo": {"name": "Eco", "desc": "Repite el efecto de la última carta de efecto emparejada en la mesa", "price": 5, "weight": 2, "style": "square"},
	"catalyst": {"name": "Catalizador", "desc": "La siguiente carta de efecto que emparejes en la mesa actúa una vez más", "price": 5, "weight": 2, "style": "square"},
	"prism": {"name": "Prisma", "desc": "+5000 puntos por cada carta con edición emparejada en la mesa (contando esta)", "price": 5, "weight": 2, "style": "square"},
	"hologram": {"name": "Holograma", "desc": "Las cartas Holo de la mesa dan el doble desde ahora", "price": 5, "weight": 2, "style": "square"},
	"calm": {"name": "Remanso", "desc": "+1000 puntos por cada segundo que te quede (máx. 40000)", "price": 4, "weight": 2, "style": "square"},
	"slot": {"name": "Tragaperras", "desc": "1 de cada 4 veces: +40000 puntos; si no, +5000 gemas", "price": 4, "weight": 2, "style": "square"},
	"grudge": {"name": "Rencor", "desc": "+5000 puntos por cada fallo de la mesa (máx. 40000)", "price": 4, "weight": 2, "style": "square"},
}


## Las cartas con "style" solo salen en esa modalidad; el resto, en todas.
static func special_in_style(id: String, style: String) -> bool:
	return SPECIAL_CARDS.get(id, {}).get("style", style) == style

## Qué desbloquea cada logro. `stat` y `goal` se comprueban en Progress.
const UNLOCKS := {
	"lucky_seven": {"kind": "joker", "stat": "max_combo", "goal": 7, "text": "Haz un combo SEER (7 parejas seguidas)"},
	"night_owl": {"kind": "joker", "stat": "flawless_boards", "goal": 1, "text": "Limpia una mesa sin fallar"},
	"twin_flames": {"kind": "joker", "stat": "combos_closed", "goal": 25, "text": "Cierra 25 combos"},
	"fortune_teller": {"kind": "joker", "stat": "boss_fog", "goal": 1, "text": "Derrota a The Fog"},
	"insurance": {"kind": "joker", "stat": "runs_lost", "goal": 1, "text": "Pierde una run"},
	"pawn_shop": {"kind": "joker", "stat": "jokers_sold", "goal": 3, "text": "Vende 3 comodines"},
	"alchemist": {"kind": "joker", "stat": "specials_bought", "goal": 10, "text": "Compra 10 cartas en la tienda"},
	"snowball": {"kind": "joker", "stat": "runs_won", "goal": 1, "text": "Gana una run"},
	"boss_hunter": {"kind": "joker", "stat": "bosses_beaten", "goal": 5, "text": "Derrota a 5 jefes"},
	"midas": {"kind": "joker", "stat": "gold_matched", "goal": 10, "text": "Empareja 10 cartas Gold"},
	"steel": {"kind": "special", "stat": "max_combo", "goal": 8, "text": "Haz un combo GODLIKE (8 seguidas)"},
	"lucky": {"kind": "special", "stat": "chips_total", "goal": 200000, "text": "Gana 2 millones de gemas en total"},
	"frozen": {"kind": "special", "stat": "boss_broken_clock", "goal": 1, "text": "Derrota a Broken Clock"},
	# cartas de la modalidad ilustrada que se ganan con hitos
	"echo": {"kind": "special", "stat": "combos_closed", "goal": 15, "text": "Cierra 15 combos"},
	"catalyst": {"kind": "special", "stat": "specials_bought", "goal": 8, "text": "Compra 8 cartas en la tienda"},
	"prism": {"kind": "special", "stat": "board_score", "goal": 20000, "text": "Haz 200000 puntos en una mesa"},
	"hologram": {"kind": "special", "stat": "max_tower", "goal": 3, "text": "Llega al barrio 3"},
	"calm": {"kind": "special", "stat": "flawless_boards", "goal": 2, "text": "Limpia 2 mesas sin fallar"},
	"slot": {"kind": "special", "stat": "chips_total", "goal": 300000, "text": "Gana 3 millones de gemas en total"},
	"grudge": {"kind": "special", "stat": "runs_lost", "goal": 2, "text": "Pierde 2 runs"},
	"bolt": {"kind": "special", "stat": "board_score", "goal": 12000, "text": "Haz 120000 puntos en una mesa"},
	"megaphone": {"kind": "special", "stat": "max_combo", "goal": 6, "text": "Haz un combo INSANE (6 seguidas)"},
	"seed": {"kind": "special", "stat": "bosses_beaten", "goal": 2, "text": "Derrota a 2 jefes"},
	"lighthouse": {"kind": "joker", "stat": "events_seen", "goal": 5, "text": "Vive 5 eventos"},
	"blind": {"kind": "deck", "stat": "max_combo", "goal": 6, "text": "Haz un combo INSANE (6 seguidas)"},
	"miser": {"kind": "deck", "stat": "chips_total", "goal": 500000, "text": "Gana 5 millones de gemas en total"},
	"arcane": {"kind": "deck", "stat": "specials_bought", "goal": 15, "text": "Compra 15 cartas en la tienda"},
	# llegar más alto en la run desbloquea comodines fuertes
	"greed": {"kind": "joker", "stat": "max_tower", "goal": 2, "text": "Llega al barrio 2"},
	"piggy_bank": {"kind": "joker", "stat": "max_tower", "goal": 3, "text": "Llega al barrio 3"},
	"bargain_hunter": {"kind": "joker", "stat": "max_tower", "goal": 4, "text": "Llega al barrio 4"},
	"four_leaf_clover": {"kind": "joker", "stat": "max_tower", "goal": 5, "text": "Llega al barrio 5"},
	"second_chance": {"kind": "joker", "stat": "souls_total", "goal": 100, "text": "Consigue 1000 almas en total"},
}

## Logros (Steam y locales). `stat`/`goal` como en UNLOCKS; "special" para los
## que se comprueban a mano en Progress. Los ids son los de Steamworks.
const ACHIEVEMENTS := {
	"FIRST_WIN": {"name": "Primera victoria", "desc": "Gana una run", "stat": "runs_won", "goal": 1},
	"ASCENDED": {"name": "Ascendido", "desc": "Gana una run en Ascensión 1", "stat": "ascension_won", "goal": 1},
	"HALFWAY_UP": {"name": "A medio camino", "desc": "Gana una run en Ascensión 4", "stat": "ascension_won", "goal": 4},
	"SUMMIT": {"name": "La cumbre", "desc": "Gana una run en Ascensión 8", "stat": "ascension_won", "goal": 8},
	"GODLIKE": {"name": "GODLIKE", "desc": "Haz un combo de 8 parejas", "stat": "max_combo", "goal": 8},
	"BEYOND": {"name": "Más allá", "desc": "Haz un combo de 12 parejas", "stat": "max_combo", "goal": 12},
	"FLAWLESS": {"name": "Sin un rasguño", "desc": "Limpia una mesa sin fallar", "stat": "flawless_boards", "goal": 1},
	"PERFECT_RUN": {"name": "Memoria perfecta", "desc": "Gana una run sin fallar ni una vez", "stat": "perfect_runs", "goal": 1},
	"BOSS_SLAYER": {"name": "Cazajefes", "desc": "Derrota a 25 jefes", "stat": "bosses_beaten", "goal": 25},
	"ALL_BOSSES": {"name": "Galería de villanos", "desc": "Derrota a cada jefe al menos una vez", "stat": "special", "goal": 1},
	"COLLECTOR": {"name": "Coleccionista", "desc": "Desbloquéalo todo", "stat": "special", "goal": 1},
	"ENDLESS_6": {"name": "Sin final", "desc": "Llega al barrio 6 en el modo infinito", "stat": "endless_best_ante", "goal": 6},
	"DAILY": {"name": "Rutina", "desc": "Termina 7 runs diarias", "stat": "dailies_played", "goal": 7},
	"WANDERER": {"name": "Trotamundos", "desc": "Vive 20 eventos", "stat": "events_seen", "goal": 20},
	"TYCOON": {"name": "Magnate", "desc": "Gana 20 millones de gemas en total", "stat": "chips_total", "goal": 2000000},
	"JUGGLER": {"name": "Malabarista", "desc": "Haz un combo de 12 con las cartas del menú principal. Desbloquea la galería", "stat": "menu_combo", "goal": 12},
}

const RARITY_PRICE := {"common": 4, "uncommon": 7, "rare": 11, "legendary": 18}
const RARITY_WEIGHT := {"common": 6, "uncommon": 3, "rare": 1, "legendary": 0.4}


static func is_legendary(id: String) -> bool:
	return JOKERS.has(id) and JOKERS[id]["rarity"] == "legendary"


## Cuántos comodines de cada etiqueta hay en la lista.
static func tag_counts(jokers: Array) -> Dictionary:
	var out := {}
	for j in jokers:
		var t: String = JOKERS[j]["tag"]
		if t != "leyenda":
			out[t] = out.get(t, 0) + 1
	return out


## Etiquetas con el set completo.
static func active_sets(jokers: Array) -> Array:
	var out := []
	var counts := tag_counts(jokers)
	for t in TAGS:
		if counts.get(t, 0) >= SET_SIZE:
			out.append(t)
	return out


## Modificador de un comodín para una mesa, o null si es pasivo (efecto en la tienda/run).
static func joker_modifier(id: String, run: RefCounted) -> GameModifier:
	var m: GameModifier
	match id:
		"burning_heart":
			m = SuitTime.new(["H"], 3.0)
		"royal_court":
			m = CardTime.new(func(c: CardData): return c.is_face(), 3.0)
		"small_change":
			m = CardTime.new(func(c: CardData): return c.is_low(), 2.0)
		"gold_rush":
			m = SuitChips.new(["D"], 1, 0.0)
		"four_leaf_clover":
			m = SuitChips.new(["C"], 1, 2.0)
		"momentum":
			m = Momentum.new()
		"hourglass":
			m = StartTime.new(10.0)
		"greed":
			m = Greed.new()
		"pickpocket":
			m = ComboChips.new(1)
		"elephant_memory":
			m = ElephantMemory.new()
		"clairvoyant":
			m = Clairvoyant.new()
		"second_chance":
			m = SecondChance.new(run)
		"lucky_seven":
			m = CardTime.new(func(c: CardData): return c.value == "7", 7.0, 2)
		"night_owl":
			m = SuitChips.new(["S"], 1, 2.0)
		"twin_flames":
			m = TwinFlames.new()
		"fortune_teller":
			m = FortuneTeller.new()
		"insurance":
			m = Insurance.new()
		"snowball":
			m = Snowball.new(run)
		"midas":
			m = CardTime.new(func(c: CardData): return c.special == "gold", 3.0)
		"lighthouse":
			m = Lighthouse.new()
		"calm_mind":
			m = CalmMind.new()
		"infinity":
			m = Infinity.new()
		_:
			return null
	m.id = id
	return m


## Modificador del bonus de set de una etiqueta, o null si es pasivo.
static func set_modifier(tag: String) -> GameModifier:
	var m: GameModifier
	match tag:
		"tiempo":
			m = StartTime.new(5.0)
		"combo":
			m = ComboMult.new(1.25)
		_:
			return null
	m.id = "set_" + tag
	return m


static func buff_modifier(id: String) -> GameModifier:
	var m: GameModifier
	match id:
		"second_wind":
			m = StartTime.new(8.0)
		"combo_master":
			m = ComboChips.new(1)
		_:
			return null
	m.id = id
	return m


static func boss_modifier(id: String) -> GameModifier:
	var m: GameModifier
	match id:
		"illusionist", "collector", "watchmaker", "looking_glass", "gambler", "devourer":
			m = Challenge.new()
		"shuffler", "director":
			m = Shuffler.new()
		"broken_clock":
			m = BrokenClock.new()
		"mirror":
			m = Mirror.new()
		"poltergeist":
			m = Poltergeist.new()
		"taxman":
			m = Taxman.new()
		_:
			return null
	m.id = id
	return m


## Reglas del jefe que cambian el reparto o la presentación.
static func boss_rules(id: String) -> Dictionary:
	match id:
		"two_faced":
			return {"pair_mode": "two_faced"}
		"fog":
			return {"preview": 0.5, "miss_show": 0.3}
		"thief":
			return {"hide_suits": true}
		"drought":
			return {"time_per_pair": 0.0}
		"hound":
			return {"called": true}
	return {}


# --- Modificadores -----------------------------------------------------------

## Efecto de las cartas especiales y sus ediciones; siempre activo en el modo
## Run. `times` = 2 con el comodín legendario The Twins.
class SpecialCards extends GameModifier:
	var times := 1
	## Fallos que aún perdona la carta Escudo en esta mesa.
	var shields := 0
	## Estado de la mesa para las cartas que combinan entre sí.
	var effects_matched := 0     # cartas de efecto ya emparejadas (Coleccionista)
	var editions_matched := 0    # cartas con edición ya emparejadas (Prisma)
	var last_effect := ""        # para el Eco
	var catalyst := 0            # efectos extra pendientes (Catalizador)
	var mult := 1.0              # Megáfono
	var holo_mult := 1           # Holograma
	var seed_bonus := 0          # Semilla

	func _init(p_times := 1) -> void:
		times = p_times

	func combo_multiplier() -> float:
		return mult

	func on_match(e: GameEngine, a: int, b: int) -> void:
		if seed_bonus > 0:
			e.add_score(seed_bonus, "Semilla")
		var c := e.cards[a]
		var played: Array[CardData] = [c]
		# en Two-Faced las dos cartas son distintas: la segunda también cuenta
		if e.cards[b] != c:
			played.append(e.cards[b])
		for card in played:
			var n := times
			if card.special != "" and card.special != "catalyst" and catalyst > 0:
				catalyst -= 1
				n += 1
			for _i in n:
				_special(e, card, a, b, card.special)
			if card.special != "":
				effects_matched += 1
				if card.special != "echo":
					last_effect = card.special
			if card.edition != "":
				editions_matched += 1
			if card.edition == "holo":
				e.add_score(1000 * times * holo_mult, "Holo")

	## Parejas ya hechas en la mesa actual que cumplen pred (contando esta).
	static func _board_pairs(e: GameEngine, pred: Callable) -> int:
		var n := 0
		for i in e.cards.size():
			if e.matched[i] and pred.call(e.cards[i]):
				n += 1
		return n / 2

	func _special(e: GameEngine, c: CardData, a: int, b: int, sp: String) -> void:
		match sp:
			"bonfire":
				var suit := c.suit
				e.add_score(250 * _board_pairs(e, func(x: CardData): return x.suit == suit), "Hoguera")
			"court":
				e.add_score(600 * _board_pairs(e, func(x: CardData): return x.is_face()), "Corte")
			"pennies":
				e.add_score(400 * _board_pairs(e, func(x: CardData): return x.is_low()), "Calderilla")
			"ladder":
				e.add_score(200 * (CardData.VALUES.find(c.value) + 1), "Escalera")
			"megaphone":
				mult += 0.5
				e.note(tr("COMBOS x%s") % str(mult), "Megáfono")
			"turbo":
				if e.combo >= 4:
					e.add_score(2000, "Turbo")
			"collector":
				if effects_matched > 0:
					e.add_score(300 * effects_matched, "Coleccionista")
			"seed":
				seed_bonus += 150
				e.note(tr("+%d / PAREJA") % GameUnits.amount(seed_bonus), "Semilla")
			"golden_sand":
				if e.timed and e.time_left > 6.0:
					e.add_time(-5.0, "Arena dorada")
					e.add_score(2500, "Arena dorada")
			"precision":
				if e.board_misses == 0:
					e.add_score(2500, "Precisión")
			"echo":
				if last_effect != "" and last_effect != "echo":
					_special(e, c, a, b, last_effect)
			"catalyst":
				catalyst += 1
				e.note("+1", "Catalizador")
			"prism":
				e.add_score(500 * (editions_matched + (1 if c.edition != "" else 0)), "Prisma")
			"hologram":
				holo_mult *= 2
				e.note(tr("HOLO x%d") % holo_mult, "Holograma")
			"calm":
				if e.timed:
					e.add_score(mini(int(e.time_left) * 100, 4000), "Remanso")
			"slot":
				if e.rng.next_int(4) == 0:
					e.add_score(4000, "Tragaperras")
				else:
					e.award_chips(GameUnits.BONUS, "Tragaperras")
			"grudge":
				if e.board_misses > 0:
					e.add_score(mini(500 * e.board_misses, 4000), "Rencor")
			"gold":
				e.award_chips(3 * GameUnits.BONUS, "Gold")
			"glass":
				e.add_time(8.0, "Glass")
				if c.special == "glass" and not e.broken_cards.has(c):
					e.broken_cards.append(c)
			"clock":
				e.add_time(4.0, "Clock")
			"steel":
				e.boost_combo(1, "Steel")
			"lucky":
				if e.rng.next_int(3) == 0:
					e.award_chips(5 * GameUnits.BONUS, "Lucky")
			"frozen":
				e.freeze(5, "Frozen")
			"star":
				e.add_score(300 * e.combo, "Estrella")
			"shield":
				shields += 1
				e.protect_charge(shields, "Escudo")
			"bolt":
				e.auto_match("Rayo")
			"lantern":
				var show: Array[int] = []
				for i in e.hidden_indices():
					if e.in_line(i, a):
						show.append(i)
				e.peek(show, "Linterna")
			"chest":
				e.award_chips(GameUnits.BONUS * mini(e.board_pairs, 6), "Cofre")
			"rewind":
				var back := minf(2.0 * e.board_misses, 8.0)
				if back > 0.0:
					e.add_time(back, "Rebobinar")
			"dice":
				var hidden := e.hidden_indices()
				if hidden.size() > 1:
					var mixed := e.rng.shuffled(hidden)
					var perm: Array[int] = []
					for i in e.cards.size():
						perm.append(i)
					for k in hidden.size():
						perm[hidden[k]] = mixed[k]
					e.rearrange(perm)
					e.peek(hidden, "Dado")
			"magnet":
				var hidden := e.hidden_indices()
				for i in hidden:
					for j in hidden:
						if j > i and e.is_pair(e.cards[i], e.cards[j]):
							e.peek([i, j] as Array[int], "Imán")
							return
			"bomb":
				var hidden := e.hidden_indices()
				var show: Array[int] = []
				for i in e.neighbors(a) + e.neighbors(b):
					if hidden.has(i) and not show.has(i):
						show.append(i)
				e.peek(show, "Bomb")

	func _ghost_miss(e: GameEngine) -> bool:
		return (e.first >= 0 and e.cards[e.first].edition == "ghost") \
			or (e.second >= 0 and e.cards[e.second].edition == "ghost")

	func protect_combo(e: GameEngine) -> bool:
		return (_ghost_miss(e) or shields > 0) and e.combo >= 1

	func miss_cost_factor(e: GameEngine) -> float:
		return 0.0 if _ghost_miss(e) or shields > 0 else 1.0

	func on_miss(e: GameEngine) -> void:
		# el Escudo se gasta en el fallo, aunque la Fantasma ya lo cubriera
		if shields > 0 and not _ghost_miss(e):
			shields -= 1
			e.protect_charge(shields, "Escudo")


static func is_locked_by_default(id: String) -> bool:
	return UNLOCKS.has(id)


static func _either(e: GameEngine, a: int, b: int, pred: Callable) -> bool:
	return pred.call(e.cards[a]) or pred.call(e.cards[b])


class SuitTime extends GameModifier:
	var suits: Array
	var seconds: float

	func _init(p_suits: Array, p_seconds: float) -> void:
		suits = p_suits
		seconds = p_seconds

	func on_match(e: GameEngine, a: int, b: int) -> void:
		if Catalog._either(e, a, b, func(c: CardData): return suits.has(c.suit)):
			e.add_time(seconds, id)


class CardTime extends GameModifier:
	var pred: Callable
	var seconds: float

	var one_in := 1  # 2 = salta 1 de cada 2 veces

	func _init(p_pred: Callable, p_seconds: float, p_one_in := 1) -> void:
		pred = p_pred
		seconds = p_seconds
		one_in = p_one_in

	func on_match(e: GameEngine, a: int, b: int) -> void:
		if Catalog._either(e, a, b, pred) and (one_in <= 1 or e.rng.next_int(one_in) == 0):
			e.add_time(seconds, id)


class SuitChips extends GameModifier:
	var suits: Array
	var chips: int
	var seconds: float

	func _init(p_suits: Array, p_chips: int, p_seconds: float) -> void:
		suits = p_suits
		chips = p_chips
		seconds = p_seconds

	func on_match(e: GameEngine, a: int, b: int) -> void:
		if Catalog._either(e, a, b, func(c: CardData): return suits.has(c.suit)):
			if seconds > 0.0:
				e.add_time(seconds, id)
			e.award_chips(chips * GameUnits.BONUS, id)


class Momentum extends GameModifier:
	func on_match(e: GameEngine, _a: int, _b: int) -> void:
		if e.combo >= 3:
			e.add_time(1.0, id)


## Comodín Holo: puntos extra al cerrar un combo largo.
class HoloJoker extends GameModifier:
	func on_combo_banked(e: GameEngine, level: int) -> void:
		if level >= 3:
			e.add_score(1000, "Holo")


## Modificador de la edición de un comodín (null si no hace nada en la mesa).
static func joker_edition_modifier(edition: String) -> GameModifier:
	var m: GameModifier
	match edition:
		"holo":
			m = HoloJoker.new()
		"ghost":
			m = StartTime.new(4.0)
	if m:
		m.id = "edition_" + edition
	return m


class StartTime extends GameModifier:
	var seconds: float

	func _init(p_seconds: float) -> void:
		seconds = p_seconds

	func on_start(e: GameEngine) -> void:
		e.add_time(seconds, id)


class Greed extends GameModifier:
	func on_start(e: GameEngine) -> void:
		e.add_time(-8.0, id)

	func combo_multiplier() -> float:
		return 1.5


class ComboChips extends GameModifier:
	var chips: int

	func _init(p_chips: int) -> void:
		chips = p_chips

	func on_combo_banked(e: GameEngine, _level: int) -> void:
		e.award_chips(chips * GameUnits.BONUS, id)


class ElephantMemory extends GameModifier:
	var used := false

	func protect_combo(e: GameEngine) -> bool:
		if used or e.combo < 1:
			return false
		used = true
		return true


class Clairvoyant extends GameModifier:
	func on_match(e: GameEngine, _a: int, _b: int) -> void:
		if e.pairs % 3 != 0:
			return
		var hidden := e.hidden_indices()
		var show: Array[int] = []
		for i in e.rng.shuffled(hidden).slice(0, 2):
			show.append(i)
		e.peek(show, id)


class SecondChance extends GameModifier:
	var run_ref: WeakRef

	func _init(p_run: RefCounted) -> void:
		run_ref = weakref(p_run) if p_run else null

	func on_time_up(e: GameEngine) -> bool:
		var run = run_ref.get_ref() if run_ref else null
		if run == null or run.second_chance_used:
			return false
		run.second_chance_used = true
		e.status = GameEngine.Status.PLAYING
		e.add_time(15.0, id)
		return true


class Challenge extends GameModifier:
	func on_tick(e: GameEngine) -> void:
		if id == "watchmaker":
			e.time_scale = 2.0 if (e.ticks - 1) % 10 < 5 else 0.0

	func on_miss_hidden(e: GameEngine) -> void:
		if id == "illusionist":
			var pick := e.rng.shuffled(e.hidden_indices())
			if pick.size() >= 2:
				e.swap(pick[0], pick[1])

	func on_miss(e: GameEngine) -> void:
		if id == "devourer" and e.wallet > 0:
			var loss := mini(e.wallet, GameUnits.BONUS)
			e.wallet -= loss
			e.note("−%d" % GameUnits.amount(loss), "Devorador")

	func combo_multiplier() -> float:
		return 1.5 if id == "gambler" else 1.0

	func miss_cost_factor(_e: GameEngine) -> float:
		return 2.0 if id == "gambler" else 1.0


class Shuffler extends GameModifier:
	func on_tick(e: GameEngine) -> void:
		if e.ticks % 8 != 0:
			return
		var hidden := e.hidden_indices()
		if hidden.size() < 2:
			return
		var pick := e.rng.shuffled(hidden)
		e.swap(pick[0], pick[1])


class BrokenClock extends GameModifier:
	func on_start(e: GameEngine) -> void:
		e.time_scale = 1.5


class Mirror extends GameModifier:
	func on_miss_hidden(e: GameEngine) -> void:
		var perm: Array[int] = []
		for i in e.cards.size():
			var r := i / e.cols
			var c := i % e.cols
			var j := r * e.cols + (e.cols - 1 - c)
			perm.append(j if j < e.cards.size() else i)
		e.rearrange(perm)


class TwinFlames extends GameModifier:
	func on_combo_banked(e: GameEngine, level: int) -> void:
		if level >= 4:
			e.add_time(4.0, id)


class FortuneTeller extends GameModifier:
	func on_start(e: GameEngine) -> void:
		var show: Array[int] = []
		for i in e.rng.shuffled(e.hidden_indices()).slice(0, 4):
			show.append(i)
		e.peek(show, id)


## Calm Mind: 1 de cada 2 fallos no resta tiempo.
class CalmMind extends GameModifier:
	func miss_cost_factor(e: GameEngine) -> float:
		if e.rng.next_int(2) == 0:
			return 0.0
		return 1.0


class Insurance extends GameModifier:
	var used := false

	func miss_cost_factor(_e: GameEngine) -> float:
		if used:
			return 1.0
		used = true
		return 0.0


class Snowball extends GameModifier:
	var run_ref: WeakRef

	func _init(p_run: RefCounted) -> void:
		run_ref = weakref(p_run) if p_run else null

	func combo_multiplier() -> float:
		var run = run_ref.get_ref() if run_ref else null
		return 1.0 + 0.1 * (run.boards_won if run else 0)


class ComboMult extends GameModifier:
	var mult: float

	func _init(p_mult: float) -> void:
		mult = p_mult

	func combo_multiplier() -> float:
		return mult


class Lighthouse extends GameModifier:
	func on_miss_hidden(e: GameEngine) -> void:
		var hidden := e.hidden_indices()
		if hidden.is_empty() or e.rng.next_int(2) != 0:
			return
		var show: Array[int] = [e.rng.pick(hidden)]
		e.peek(show, id)


class Infinity extends GameModifier:
	func on_start(e: GameEngine) -> void:
		e.uncapped = true


class Poltergeist extends GameModifier:
	func on_match(e: GameEngine, _a: int, _b: int) -> void:
		var hidden := e.hidden_indices()
		if hidden.size() < 2:
			return
		var pick := e.rng.shuffled(hidden)
		e.swap(pick[0], pick[1])


class Taxman extends GameModifier:
	func miss_cost_factor(_e: GameEngine) -> float:
		return 2.0
