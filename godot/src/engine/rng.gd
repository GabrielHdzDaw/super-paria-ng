class_name SeededRng
extends RefCounted
## RNG determinista mulberry32, idéntico al de la versión TypeScript:
## misma semilla, misma secuencia.

const MASK := 0xFFFFFFFF

var _state: int


func _init(seed_value: int = 0) -> void:
	_state = seed_value & MASK


## Float en [0, 1).
func next_float() -> float:
	_state = (_state + 0x6D2B79F5) & MASK
	var t := _imul(_state ^ (_state >> 15), _state | 1)
	t = ((t + _imul(t ^ (t >> 7), t | 61)) & MASK) ^ t
	return float((t ^ (t >> 14)) & MASK) / 4294967296.0


## Entero en [0, n).
func next_int(n: int) -> int:
	return int(floor(next_float() * n))


## Entero de 32 bits para derivar semillas.
func next_seed() -> int:
	return int(next_float() * 4294967296.0) & MASK


func pick(arr: Array) -> Variant:
	return arr[next_int(arr.size())]


## Fisher–Yates sobre una copia.
func shuffled(arr: Array) -> Array:
	var a := arr.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := next_int(i + 1)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp
	return a


## Elección ponderada: weights[i] es el peso de items[i].
func weighted(items: Array, weights: Array) -> Variant:
	var total := 0.0
	for w in weights:
		total += w
	var r := next_float() * total
	for i in items.size():
		r -= weights[i]
		if r < 0.0:
			return items[i]
	return items[items.size() - 1]


## Math.imul de JS: producto de 32 bits sin desbordar el int de 64 bits.
static func _imul(a: int, b: int) -> int:
	a &= MASK
	b &= MASK
	var lo := (a & 0xFFFF) * b
	var hi := ((a >> 16) * b) & 0xFFFF
	return (lo + (hi << 16)) & MASK
