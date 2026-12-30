class_name GameUnits
extends RefCounted
## Las partidas, repeticiones y clasificaciones intercambian unidades base.
## Solo las cantidades que ve el jugador pasan por esta conversión.

const SCALE := 10
## Tamaño de un premio en gemas (5000 en pantalla). Los premios, las apuestas y el
## interés son múltiplos suyos, para que pesen al lado de una pareja o del precio del tiempo.
const BONUS := 500


static func amount(base: int) -> int:
	return base * SCALE


static func stat(key: String, base: int) -> int:
	return amount(base) if key in ["board_score", "chips_total", "souls_total"] else base


static func seconds(value: float) -> String:
	var text := "%.2f" % value
	return text if TranslationServer.get_locale().begins_with("en") else text.replace(".", ",")
