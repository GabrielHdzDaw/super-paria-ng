extends SceneTree
## Modo Combate: reglas, guardado y una run entera por las pantallas.
## godot --headless --fixed-fps 60 --path . -s res://tests/combat.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FALLA: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _pair(b: Battle) -> Array:
	for i in b.hidden():
		for j in b.hidden():
			if i != j and b.same(i, j):
				return [i, j]
	return []


func _force(b: Battle, keys: Array) -> void:
	b.cards.assign((keys + keys).map(func(k): return CombatRun.card(k)))


func _rules() -> void:
	var r := CombatRun.new(1, "blade")
	var b := Battle.new(r)
	check(not b.flip(0), "no se juega antes de empezar")
	var before := b.wait
	b.advance(3.0)
	check(b.wait == before, "el enemigo espera al reparto")
	b.start()
	_force(b, ["10S", "10H", "10C", "10D", "JS", "QC", "KS", "AS"])
	b.hp = 20
	b.flip(0); b.flip(8)
	check(b.foe_hp == 20, "10♠ hace 10")
	b.flip(1); b.flip(9)
	check(b.hp == 27, "10♥ x1,25 cura 7")
	b.flip(2); b.flip(10)
	check(b.guard == 11, "10♣ x1,5 da 11 de escudo")
	b.wait = 0.01
	b.advance(0.02)
	check(b.hp == 27 and b.guard == 6, "el escudo para el ataque de 5")
	b.flip(4); b.flip(5)
	check(b.locked and b.combo == 0 and is_equal_approx(b.wait, 9.0), "fallar corta la racha y adelanta al enemigo 1 s")
	b.hide_miss()
	b.flip(3); b.flip(11)
	check(b.burn == 12, "10♦ prende 12")
	b.wait = 100.0
	b.advance(3.0)
	check(b.burn == 6 and b.foe_hp == 14, "el fuego quema 2 por segundo")
	b.flip(4); b.flip(12)
	check(is_equal_approx(b.wait, 100.0), "la J retrasa 3 s")
	b.flip(6); b.flip(14)
	check(b.status == Battle.Status.WON, "sin vida, el enemigo cae")
	r.finish_fight(true, b.hp)
	check(r.phase == CombatRun.Phase.REWARD and r.offer.size() == 3, "premio de tres cartas")
	var path := "user://test_combate.bin"
	check(r.save(path), "guarda")
	var copy := CombatRun.restore(path)
	check(copy.offer == r.offer and copy.hp == r.hp and copy.phase == r.phase and copy.deck.size() == 8, "carga lo mismo")
	r.style = "square"
	r.save(path)
	check(CombatRun.restore(path).style == "square", "guarda la modalidad")
	r.style = "classic"
	r.take(1)
	copy.take(1)
	check(r.deck.size() == 9 and r.phase == CombatRun.Phase.FIGHT, "la carta entra en el mazo")
	r.finish_fight(true, 30); copy.finish_fight(true, 30)
	check(r.offer == copy.offer, "cargar no cambia los premios")
	r.take(0)
	check(r.phase == CombatRun.Phase.SHOP, "tienda antes del jefe")
	r.gems = 200
	var n := r.deck.size()
	check(r.buy(0) and not r.buy(0) and r.deck.size() == n + 1, "cada carta se compra una vez")
	check(r.remove(0) and r.deck.size() == n, "quitar una carta")
	r.hp = 10
	check(r.buy_heal() and r.hp == 25 and not r.buy_heal(), "curarse una vez")
	var wall := Battle.new(CombatRun.new(2, "wall"))
	wall.start()
	wall.guard = 5
	wall._hurt(5)
	check(wall.foe_hp == wall.foe_max - 2, "la Muralla devuelve la mitad")
	var lost := Battle.new(CombatRun.new(3, "pyre"))
	lost.start()
	lost.hp = 1
	lost.wait = 0.0
	lost.advance(0.01)
	check(lost.status == Battle.Status.LOST and not lost.flip(0), "sin vida se pierde")


## Juega una run por las pantallas de verdad, fallando de vez en cuando.
func _play(deck: String) -> void:
	var session = root.get_node("Session")
	session.settings.vibration = false
	session.set_chosen_style("square" if deck in ["pyre", "blood"] else "classic")
	session.start_combat(deck, 11)
	check(session.combat.style == session.chosen_style(), "la run guarda la modalidad")
	session.combat.max_hp = 900
	session.combat.hp = 900
	var rounds := 0
	var acts := {}
	while session.combat.alive():
		await create_timer(0.1).timeout
		var scene = current_scene
		if scene == null or root.get_node("Scenes").is_busy() or scene.scene_file_path.contains("menu"):
			continue
		if scene.scene_file_path.ends_with("fight.tscn"):
			check(scene.views[0].square == (session.combat.style == "square"), "la mesa usa la modalidad de la run")
			check((scene.views[0].strength > 0) == scene.views[0].square, "solo la ilustrada lleva número")
			var b: Battle = scene.battle
			# cada enemigo empieza por una acción distinta: si el bot va rápido, no
			# daba tiempo a verlas todas
			b.turn = {"poltergeist": 2, "drought": 1}.get(session.combat.foe_id(), 0)
			while b.status < Battle.Status.WON:
				await create_timer(0.35).timeout
				if b.status != Battle.Status.PLAYING or b.locked:
					continue
				acts[b.intent()[0]] = true
				for i in scene.views.size():
					if not b.matched[i] and not b.face_up[i]:
						check(scene.views[i].value == b.cards[i].value and scene.views[i].suit == b.cards[i].suit, "la carta dibujada es la del motor")
				var p := _pair(b)
				if (b.pairs + b.misses) % 3 == 0:
					var h := b.hidden()
					p = [h[0], h[h.size() - 1]]
				if p.is_empty() or p[0] == p[1]:
					p = _pair(b)
				for i in p:
					scene.views[i].pressed.emit()
					await create_timer(0.1).timeout
			rounds = maxi(rounds, b.boards)
			while current_scene == scene:
				await process_frame
		else:
			await create_timer(0.3).timeout
			var run: CombatRun = session.combat
			if run.phase == CombatRun.Phase.REWARD:
				scene._take(0)
			elif run.phase == CombatRun.Phase.SHOP:
				if run.remove(0):
					scene._changed()
				run.leave_shop()
				scene._go_on()
			while current_scene == scene:
				await process_frame
	check(session.combat.phase == CombatRun.Phase.WON and session.combat.beaten == 9, deck + ": gana la run")
	check(rounds >= 2, deck + ": se reparten varias mesas")
	check(acts.size() == 5, deck + ": salen todas las acciones enemigas " + str(acts.keys()))
	check(not session.has_combat() and not FileAccess.file_exists(session.COMBAT_PATH), "la run terminada se borra")
	print(deck, " vida ", session.combat.hp, " mazo ", session.combat.deck.size(), " mesas ", rounds)


func _run() -> void:
	_rules()
	var only := OS.get_environment("DECK")
	await _play(only if only != "" else "blade")
	await create_timer(2.5).timeout
	print("Combate: %d fallos" % fails)
	quit(1 if fails else 0)
