extends CanvasLayer
## Tutorial del modo Run. Se activa al empezar una run (la primera vez se
## pregunta; desde Opciones se puede repetir) y acompaña toda la run: cada
## pantalla llama a step() en el momento justo y aquí se enseña una ventana
## con la explicación, con el resto de la pantalla atenuado y la parte de la
## que se habla recortada y marcada. Mientras está abierta el juego se pausa.

signal closed

## Pasos en el orden en que suelen salir. [título, texto]. Las palabras de
## comodín se cambian por boost en la modalidad ilustrada (CardStyle.words).
const STEPS := {
	"intro": ["BIENVENIDO A LA RUN", "UNA RUN ES UN VIAJE POR 5 BARRIOS DE PARIA. EN CADA BARRIO JUEGAS VARIAS MESAS Y, AL FINAL DEL CAMINO, TE ESPERA SU JEFE. SI PIERDES UNA MESA, LA RUN SE ACABA."],
	"clock": ["EL RELOJ", "ES TU VIDA. CORRE TODA LA RUN: EL TIEMPO QUE TE SOBRA DE UNA MESA PASA A LA SIGUIENTE. SI LLEGA A CERO, PIERDES."],
	"goal": ["PUNTOS MINIMOS", "CADA MESA PIDE UN MINIMO DE PUNTOS. SI LIMPIAS LA MESA SIN LLEGAR, TAMBIEN PIERDES. LOS PUNTOS SALEN DE LOS COMBOS Y DE LAS CARTAS DE EFECTO."],
	"jokers": ["TUS COMODINES", "AQUI SALEN LOS COMODINES QUE CONSIGAS. TIENEN EFECTOS FIJOS TODA LA RUN: MAS TIEMPO, MAS FICHAS, COMBOS MAS GORDOS..."],
	"board": ["LA MESA", "LEVANTA DOS CARTAS. SI SON IGUALES (MISMO VALOR Y PALO) ES PAREJA. AL EMPEZAR LAS VERAS UN MOMENTO: MEMORIZA TODO LO QUE PUEDAS."],
	"match": ["¡PAREJA!", "CADA PAREJA SUMA TIEMPO AL RELOJ. SI ENCADENAS PAREJAS SIN FALLAR HACES UN COMBO, Y LOS COMBOS SON LOS QUE DAN PUNTOS."],
	"miss": ["FALLO", "LAS CARTAS SE TAPAN, PIERDES TIEMPO Y SE CIERRA EL COMBO. FIJATE BIEN EN DONDE ESTABAN: ESE ES TODO EL JUEGO."],
	"combo": ["COMBO COBRADO", "AL CERRAR UN COMBO SUMAS SUS PUNTOS: GREAT, COOL, CRAZY... HASTA GODLIKE (x8), QUE SE COBRA SOLO Y EMPIEZA OTRO. LOS COMBOS LARGOS TAMBIEN DAN FICHAS."],
	"special": ["CARTA DE EFECTO", "ESTA CARTA TENIA UN EFECTO Y SE HA ACTIVADO AL EMPAREJARLA. LAS COMPRARAS EN LA TIENDA: SON LA BASE DE TU MAZO."],
	"won": ["MESA SUPERADA", "HAS LIMPIADO LA MESA CON LOS PUNTOS NECESARIOS. AHORA VERAS CUANTAS FICHAS GANAS."],
	"board_clear": ["EL RECUENTO", "GANAS FICHAS POR SUPERAR LA MESA, POR EL TIEMPO QUE TE SOBRA Y POR LOS COMBOS LARGOS. ADEMAS, CADA 10 FICHAS QUE GUARDES TE DAN 1 DE INTERES (CON UN TOPE)."],
	"map": ["EL MAPA", "CADA PUNTO ES UN SITIO DEL BARRIO. ELIGE CAMINO. MESA: FICHAS. ?: UN EVENTO, UNA MESA DIFICIL O UN PREMIO. TIENDA: GASTA LAS FICHAS. AL FINAL ESPERA EL JEFE DEL BARRIO. PASA EL RATON POR UN SITIO PARA VER QUE ES."],
	"rule": ["LA REGLA DEL BARRIO", "CADA BARRIO TIENE UNA REGLA QUE SE NOTA EN TODAS SUS MESAS: EN EL PUERTO, LA MAREA CAMBIA CARTAS DE SITIO; EN LOS RASCACIELOS, FALLAR CUESTA MAS... PASA EL RATON POR ELLA PARA LEERLA."],
	"shop": ["LA TIENDA", "AQUI SE CONSTRUYE LA RUN. A LA IZQUIERDA, COMODINES; A LA DERECHA, CARTAS PARA TU MAZO. PASA EL RATON POR ENCIMA PARA LEER QUE HACE CADA UNA."],
	"shop_cards": ["CONSTRUYE TU MAZO", "LAS CARTAS DE EFECTO ENTRAN EN TU MAZO Y SALEN EN LAS MESAS. MUCHAS COMBINAN ENTRE SI (POR PALO, POR COMBO, POR EDICIONES...). LAS EDICIONES (HOLO, FANTASMA, MARCADA) MEJORAN UNA CARTA QUE YA TIENES."],
	"shop_tools": ["MAS OPCIONES", "+10 S COMPRA TIEMPO. REROLL CAMBIA LO QUE SE VENDE. EN LA PESTAÑA MAZO PUEDES QUEMAR CARTAS QUE NO QUIERAS. LOS COMODINES SE PUEDEN VENDER PARA HACER HUECO."],
	"picker": ["ELIGE UN COMODIN", "GRATIS: ELIGE UNO DE LOS TRES. SI TIENES TODOS LOS HUECOS LLENOS, VENDE UNO PRIMERO O SALTA Y TE LLEVAS UNA FICHA."],
	"event": ["UN EVENTO", "ALGO PASA EN EL CAMINO. ELIGE UNA DE LAS DOS OPCIONES: CASI SIEMPRE ES ARRIESGAR ALGO PARA GANAR OTRA COSA."],
	"rival": ["UN RIVAL", "EN ESTA MESA JUEGA CONTIGO. CADA POCOS SEGUNDOS LEVANTA DOS CARTAS: SI ACIERTA SE LLEVA LA PAREJA Y ESOS PUNTOS YA NO SON TUYOS; SI FALLA, TE ENSEÑA DONDE ESTAN. POR ESO EL MINIMO DE PUNTOS ES MAS BAJO. PASA EL RATON POR SU CARA EN LA MESA PARA CONOCERLE."],
	"bet": ["LA APUESTA", "ANTES DE CADA MESA PUEDES APOSTAR 2 FICHAS A QUE CUMPLES UN RETO. SI LO CONSIGUES, LAS RECUPERAS CON PREMIO; SI NO, LAS PIERDES. ES OPCIONAL."],
	"elite": ["MESA DIFICIL", "LLEVA UNO DE LOS EFECTOS DE LOS JEFES, PERO PAGA MUCHAS MAS FICHAS."],
	"boss": ["EL JEFE", "CADA JEFE CAMBIA LAS REGLAS (LEELAS AQUI) Y ALGUNOS TIENEN VARIAS FASES: AL LIMPIAR UNA MESA SALE OTRA. SI LO VENCES, PASAS AL SIGUIENTE BARRIO."],
	"buff": ["ELIGE UNA MEJORA", "TRAS CADA JEFE ELIGES UNA MEJORA PARA EL RESTO DE LA RUN. NO OCUPA HUECO DE COMODIN."],
	"done": ["¡LISTO!", "YA LO SABES TODO. EL RESTO ES MEMORIA Y BUENAS COMBINACIONES. PUEDES REPETIR EL TUTORIAL DESDE OPCIONES."],
}

var active := false
var _seen := {}
var _queue: Array = []
var _layer: Control
var _was_paused := false
## Mientras el tutorial tiene el juego en pausa (entre un paso y el siguiente
## de la misma cola sigue en pausa).
var _holding := false


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS


## Empieza el tutorial (al empezar una run con él).
func begin() -> void:
	active = true
	_seen.clear()
	_queue.clear()


## Run sin tutorial: lo apaga sin darlo por hecho.
func stop() -> void:
	active = false
	_queue.clear()


func seen(key: String) -> bool:
	return _seen.has(key)


## ¿Hay que preguntar si quiere tutorial? Solo la primera vez que se juega
## una run (nunca preguntado, nunca hecho y ninguna run jugada).
func should_ask() -> bool:
	var st: Dictionary = Progress.stats
	return st.get("tutorial_asked", 0) == 0 and st.get("tutorial_done", 0) == 0 \
		and st.get("runs_won", 0) + st.get("runs_lost", 0) == 0


## ¿La próxima run empieza con tutorial? (pedido desde Opciones)
func pending() -> bool:
	return Progress.stats.get("tutorial_pending", 0) == 1


## Pide desde Opciones que la próxima run empiece con el tutorial.
func request() -> void:
	Progress.stats["tutorial_pending"] = 1
	Progress.add("tutorial_pending", 0)  # guarda


## La pregunta de la primera run: SÍ / NO. Llama a `answer(bool)`.
func ask(answer: Callable) -> void:
	Progress.stats["tutorial_asked"] = 1
	Progress.add("tutorial_asked", 0)  # guarda
	if _layer:
		return
	_layer = _Overlay.new()
	add_child(_layer)
	var panel := UI.panel()
	_layer.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(300, 0)
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var t := UI.title(tr("¿ES TU PRIMERA RUN?"), 20, Palette.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var body := UI.text(tr("TE PODEMOS ACOMPAÑAR DURANTE LA PRIMERA RUN Y EXPLICARTE CADA COSA CUANDO SALGA: EL RELOJ, LOS PUNTOS MINIMOS, EL MAPA, LA TIENDA, LOS JEFES... ¿QUIERES HACER EL TUTORIAL?"), Palette.CREAM)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.custom_minimum_size = Vector2(300, 0)
	v.add_child(body)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var done := func(yes: bool):
		if _layer:
			_layer.queue_free()
			_layer = null
		answer.call(yes)
	var no := UI.button("NO, YA SE JUGAR", done.bind(false))
	row.add_child(no)
	var yes := UI.button("SI, TUTORIAL", done.bind(true))
	yes.custom_minimum_size = Vector2(110, 0)
	yes.add_to_group("gamepad_first")
	row.add_child(yes)
	yes.call_deferred("grab_focus")
	var note := UI.text("LO PUEDES REPETIR CUANDO QUIERAS DESDE OPCIONES", Palette.STONE)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)
	await get_tree().process_frame
	if is_instance_valid(panel):
		var sz := panel.get_combined_minimum_size()
		panel.position = (Vector2(320, 180) - sz / 2).round()
		UI.pop_in(panel)


## Termina el tutorial: si se completó o se saltó, ya no vuelve a salir solo.
func finish() -> void:
	active = false
	_queue.clear()
	Progress.stats["tutorial_done"] = 1
	Progress.stats["tutorial_pending"] = 0
	Progress.add("tutorial_done", 0)  # guarda


## Enseña un paso si el tutorial está activo y no se ha visto ya. `target` es
## la parte de la pantalla de la que se habla (se recorta y se marca).
func step(key: String, target: Control = null) -> void:
	if not active or _seen.has(key) or not STEPS.has(key):
		return
	_seen[key] = true
	_queue.append([key, target])
	if _layer == null:
		_show_next()


## Como step(), pero espera un momento a que la pantalla nueva termine de
## entrar (las animaciones se congelan mientras el tutorial pausa el juego).
func step_later(key: String, target: Control = null, delay := 0.55) -> void:
	if not active or _seen.has(key):
		return
	var had_target := target != null
	await get_tree().create_timer(delay, false).timeout
	if had_target and not is_instance_valid(target):
		return
	step(key, target)


func is_open() -> bool:
	return _layer != null


func _show_next() -> void:
	if _queue.is_empty():
		return
	var item: Array = _queue.pop_front()
	var key: String = item[0]
	var target: Control = item[1] if is_instance_valid(item[1]) else null
	if not _holding:
		_was_paused = get_tree().paused
		_holding = true
	get_tree().paused = true
	var layer := _Overlay.new()
	_layer = layer
	add_child(layer)
	# un fotograma para que lo marcado tenga ya su tamaño y su sitio
	await get_tree().process_frame
	if _layer != layer:
		return
	layer.hole = _target_rect(target) if is_instance_valid(target) else Rect2()
	var hole := layer.hole
	# ancho de la ventana: si lo marcado ocupa todo el alto, más estrecha a un lado
	var width := 300.0
	if hole.size != Vector2.ZERO and hole.position.y < 120 and hole.end.y > 240:
		var side := maxf(hole.position.x, 640 - hole.end.x) - 24
		if side >= 170:
			width = minf(300, side)

	var panel := UI.panel()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(width, 0)
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	v.add_child(UI.text("TUTORIAL", Palette.CYAN))
	var data: Array = STEPS[key]
	v.add_child(UI.title(CardStyle.words(tr(data[0])), 20, Palette.GOLD))
	var body := UI.text(CardStyle.words(tr(data[1])), Palette.CREAM)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.custom_minimum_size = Vector2(width, 0)
	v.add_child(body)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	if key != "done":
		row.add_child(UI.button("SALTAR" if width < 240 else "SALTAR TUTORIAL", _skip))
	var ok := UI.button("ENTENDIDO" if key != "done" else "A JUGAR", _close)
	ok.custom_minimum_size = Vector2(80, 0)
	ok.add_to_group("gamepad_first")
	row.add_child(ok)
	ok.call_deferred("grab_focus")
	panel.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(panel):
		return
	panel.position = _place(panel.get_combined_minimum_size(), hole).round()
	panel.modulate.a = 1.0
	UI.pop_in(panel)
	Audio.play_sfx("click", -4.0, 1.4)
	if key == "done":
		finish()


## Sitio para la ventana que no tape lo marcado: debajo, encima, a un lado o
## al otro; si nada cabe del todo, donde menos tape.
func _place(sz: Vector2, hole: Rect2) -> Vector2:
	var m := 10.0
	var bottom := Vector2(320 - sz.x / 2, 360 - sz.y - m)
	if hole.size == Vector2.ZERO:
		return bottom
	var cx := clampf(hole.get_center().x - sz.x / 2, m, 640 - sz.x - m)
	var cy := clampf(hole.get_center().y - sz.y / 2, m, 360 - sz.y - m)
	var options := [
		bottom,
		Vector2(cx, hole.end.y + 6), Vector2(cx, hole.position.y - sz.y - 6),
		Vector2(hole.end.x + 6, cy), Vector2(hole.position.x - sz.x - 6, cy),
		Vector2(320 - sz.x / 2, m),
	]
	var best: Vector2 = bottom
	var best_cost := INF
	for o: Vector2 in options:
		var p := o
		var r := Rect2(p, sz)
		var fit := Rect2(Vector2(m, m), Vector2(640 - 2 * m, 360 - 2 * m))
		if not fit.encloses(r):
			# se mete en pantalla y se paga lo que tape
			p = p.clamp(fit.position, fit.end - sz)
			r = Rect2(p, sz)
		var cost := r.intersection(hole).get_area() if r.intersects(hole) else 0.0
		if cost < best_cost - 0.5:
			best_cost = cost
			best = p
	return best


func _target_rect(t: Control) -> Rect2:
	var xf := t.get_global_transform_with_canvas()
	return Rect2(xf.origin, t.size * xf.get_scale()).grow(4)


func _close() -> void:
	if _layer:
		_layer.queue_free()
		_layer = null
	if not _queue.is_empty():
		_show_next()
		return
	get_tree().paused = _was_paused
	_holding = false
	closed.emit()


func _skip() -> void:
	finish()
	_queue.clear()
	_close()
	Toast.say(tr("TUTORIAL SALTADO. LO PUEDES REPETIR DESDE OPCIONES"))


## Fondo atenuado con un hueco sobre lo que se explica y un marco que late.
class _Overlay extends Control:
	var hole := Rect2()
	var _t := 0.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var dim := Color(Palette.INK, 0.72)
		var full := Rect2(Vector2(-200, -200), Vector2(1040, 760))
		if hole.size == Vector2.ZERO:
			draw_rect(full, dim)
			return
		var h := hole
		draw_rect(Rect2(full.position, Vector2(full.size.x, h.position.y - full.position.y)), dim)
		draw_rect(Rect2(Vector2(full.position.x, h.end.y), Vector2(full.size.x, full.end.y - h.end.y)), dim)
		draw_rect(Rect2(Vector2(full.position.x, h.position.y), Vector2(h.position.x - full.position.x, h.size.y)), dim)
		draw_rect(Rect2(Vector2(h.end.x, h.position.y), Vector2(full.end.x - h.end.x, h.size.y)), dim)
		var a := 0.6 + 0.4 * sin(_t * 5.0)
		draw_rect(h, Color(Palette.GOLD, a), false, 2.0)
