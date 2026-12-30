class_name Battle
extends RefCounted
## Un combate. Sin nodos: la pantalla llama a advance(delta), flip(i) y
## hide_miss(), y se entera de todo por `event`, así que se prueba sin esperas.
##
## Eventos: deal, flip, match, miss, miss_hidden, hit, blocked, burn, burn_tick,
## heal, guard, delay, peek, thorns, reflect, foe_act, foe_hit, foe_guard,
## foe_heal, guard_break, swap, won, lost.

signal event(type: String, data: Dictionary)

const PAIRS := 8
const MISS_PUSH := 1.0
const BURN_RATE := 2.0  # puntos de fuego que se consumen por segundo
const COMBO_CAP := 8
const FASTEST := 4.5

enum Status { DEALING, PLAYING, WON, LOST }

var run: CombatRun
var foe: Dictionary
var rng: SeededRng
var status := Status.DEALING

var hp := 0
var max_hp := 0
var guard := 0
var foe_hp := 0
var foe_max := 0
var foe_guard := 0
var burn := 0
var _burn_time := 0.0

var turn := 0
var every := 9.0
## Segundos que faltan para que actúe el enemigo.
var wait := 9.0

var cards: Array[CardData] = []
var face_up: Array[bool] = []
var matched: Array[bool] = []
var first := -1
var second := -1
var locked := true
var combo := 0
var best_combo := 0
var pairs := 0
var misses := 0
var boards := 0
var _pile: Array = []


func _init(p_run: CombatRun) -> void:
	run = p_run
	foe = run.foe()
	rng = SeededRng.new(hash([run.seed_value, "fight", run.step]))
	hp = run.hp
	max_hp = run.max_hp
	foe_max = foe["hp"]
	foe_hp = foe_max
	every = foe["every"]
	wait = every
	deal()


## Reparte ocho parejas. El mazo se recorre entero antes de repetir cartas.
func deal() -> void:
	status = Status.DEALING
	locked = true
	first = -1
	second = -1
	boards += 1
	var hand := []
	while hand.size() < PAIRS:
		if _pile.is_empty():
			_pile = rng.shuffled(run.deck)
		hand.append(_pile.pop_back())
	cards.assign(rng.shuffled(hand + hand))
	face_up.resize(cards.size())
	face_up.fill(false)
	matched.resize(cards.size())
	matched.fill(false)
	event.emit("deal", {})


## Las cartas ya están en la mesa: empieza a correr el tiempo del enemigo.
func start() -> void:
	if status == Status.DEALING:
		status = Status.PLAYING
		locked = false


func intent() -> Array:
	return foe["acts"][turn % foe["acts"].size()]


func hidden() -> Array[int]:
	var out: Array[int] = []
	for i in cards.size():
		if not matched[i] and not face_up[i]:
			out.append(i)
	return out


func same(a: int, b: int) -> bool:
	return cards[a].key() == cards[b].key()


func flip(i: int) -> bool:
	if status != Status.PLAYING or locked or i < 0 or i >= cards.size() or matched[i] or face_up[i]:
		return false
	face_up[i] = true
	event.emit("flip", {"index": i})
	if first < 0:
		first = i
		return true
	second = i
	if same(first, second):
		_match()
	else:
		locked = true
		misses += 1
		event.emit("miss", {"a": first, "b": second, "broken": combo})
		combo = 0
		wait = maxf(0.0, wait - MISS_PUSH)
	return true


func hide_miss() -> void:
	if second < 0:
		return
	var d := {"a": first, "b": second}
	face_up[first] = false
	face_up[second] = false
	first = -1
	second = -1
	locked = status != Status.PLAYING
	event.emit("miss_hidden", d)


func _match() -> void:
	var a := first
	var b := second
	first = -1
	second = -1
	matched[a] = true
	matched[b] = true
	pairs += 1
	combo = mini(combo + 1, COMBO_CAP)
	best_combo = maxi(best_combo, combo)
	var c := cards[a]
	var e := CombatRun.effect(c, combo, run.deck_id)
	event.emit("match", {"a": a, "b": b, "card": c, "combo": combo, "effect": e})
	match e["kind"]:
		"hit":
			_strike(e["n"])
			if foe.has("thorns") and status == Status.PLAYING:
				_hurt(foe["thorns"], "thorns")
		"heal":
			var got := mini(e["n"], max_hp - hp)
			hp += got
			event.emit("heal", {"n": got})
			if run.deck_id == "blood":
				_strike(e["n"])
		"guard":
			var more := mini(e["n"], CombatRun.GUARD_CAP - guard)
			guard += more
			event.emit("guard", {"n": more})
		"burn":
			burn += e["n"]
			event.emit("burn", {"n": e["n"]})
	if status != Status.PLAYING:
		return
	if e["delay"] > 0.0:
		wait += e["delay"]
		event.emit("delay", {"n": e["delay"]})
	if matched.all(func(m): return m):
		deal()
	elif e["peek"]:
		_peek()


func _peek() -> void:
	var h := hidden()
	var i: int = rng.pick(h)
	for j in h:
		if j != i and same(i, j):
			event.emit("peek", {"indices": [i, j]})
			return


## Daño al enemigo: primero cae su escudo.
func _strike(n: int, type := "hit") -> void:
	var stopped := mini(foe_guard, n)
	foe_guard -= stopped
	_wound(n - stopped, type, stopped)


func _wound(n: int, type: String, stopped := 0) -> void:
	foe_hp = maxi(0, foe_hp - n)
	event.emit(type, {"n": n, "stopped": stopped})
	if foe_hp == 0:
		_end(Status.WON)


## Daño al jugador: primero cae el escudo. Devuelve lo que ha entrado.
func _hurt(n: int, type := "foe_hit") -> int:
	var stopped := mini(guard, n)
	guard -= stopped
	hp = maxi(0, hp - (n - stopped))
	event.emit(type, {"n": n - stopped, "stopped": stopped})
	if hp == 0:
		_end(Status.LOST)
	elif stopped > 1 and run.deck_id == "wall":
		_strike(stopped / 2, "reflect")
	return n - stopped


func _end(s: Status) -> void:
	if status in [Status.WON, Status.LOST]:
		return
	status = s
	locked = true
	event.emit("won" if s == Status.WON else "lost", {})


## Pasa el tiempo. Solo corre con las cartas en la mesa.
func advance(delta: float) -> void:
	if status != Status.PLAYING:
		return
	if burn > 0:
		_burn_time += delta * BURN_RATE
		while _burn_time >= 1.0 and burn > 0 and status == Status.PLAYING:
			_burn_time -= 1.0
			burn -= 1
			_wound(1, "burn_tick")
	else:
		_burn_time = 0.0
	if status != Status.PLAYING:
		return
	wait -= delta
	if wait <= 0.0:
		_act()


func _act() -> void:
	var act := intent()
	turn += 1
	if foe.has("faster"):
		every = maxf(FASTEST, every - foe["faster"])
	wait = every
	event.emit("foe_act", {"act": act})
	match act[0]:
		"hit":
			for k in (act[2] if act.size() > 2 else 1):
				if status == Status.PLAYING:
					_hurt(act[1])
		"bite":
			var got := _hurt(act[1])
			if status == Status.PLAYING and got > 0:
				foe_hp = mini(foe_max, foe_hp + got)
				event.emit("foe_heal", {"n": got})
		"guard":
			foe_guard += act[1]
			event.emit("foe_guard", {"n": act[1]})
		"break":
			event.emit("guard_break", {"n": guard})
			guard = 0
		"swap":
			_swap(act[1])


func _swap(times: int) -> void:
	var h := rng.shuffled(hidden())
	for k in mini(times, h.size() / 2):
		var a: int = h[k * 2]
		var b: int = h[k * 2 + 1]
		var tmp := cards[a]
		cards[a] = cards[b]
		cards[b] = tmp
		event.emit("swap", {"a": a, "b": b})
