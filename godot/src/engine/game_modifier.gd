class_name GameModifier
extends RefCounted
## Base de comodines, mejoras, jefes y cartas especiales.
## Se enganchan al motor por hooks y nunca lo modifican por dentro.

var id := ""


func on_start(_e: GameEngine) -> void:
	pass


func on_match(_e: GameEngine, _a: int, _b: int) -> void:
	pass


func on_miss(_e: GameEngine) -> void:
	pass


func on_miss_hidden(_e: GameEngine) -> void:
	pass


func on_tick(_e: GameEngine) -> void:
	pass


func on_combo_banked(_e: GameEngine, _level: int) -> void:
	pass


## Devuelve true si rescata la partida al agotarse el tiempo.
func on_time_up(_e: GameEngine) -> bool:
	return false


func combo_multiplier() -> float:
	return 1.0


## Multiplica el coste en tiempo de un fallo (0 = gratis).
func miss_cost_factor(_e: GameEngine) -> float:
	return 1.0


## Devuelve true para que un fallo no rompa el combo.
func protect_combo(_e: GameEngine) -> bool:
	return false
