class_name TableFit
## Reparto de la pantalla en consola portátil (4:3): la mesa ocupa casi todo el
## alto y el resto de la interfaz se aprieta en los bordes. Las escenas siguen
## maquetadas a 640x360; lo que sobra arriba y abajo es `rise` en cada lado.

const SIDE := 136.0
## Arcade y Zen solo llevan unas cifras a los lados: más ancho para la mesa.
const SIDE_THIN := 100.0
const HUD := 44.0
const MARGIN := 6.0
## Marco de la mesa y lo que se ensancha su borde cercano al inclinarla.
const RAIL := Vector2(20, 20)
const LEAN := 1.075


## Píxeles que hay por encima (y por debajo) del 640x360. 0 fuera de consola.
static func rise(node: Node) -> float:
	if not Session.handheld:
		return 0.0
	return clampf(roundf((node.get_viewport().get_visible_rect().size.y - 360.0) / 2.0), 0.0, 60.0)


static func scale(table: Vector2, width: float, rise_px: float) -> float:
	var full := table + RAIL
	return minf(width / (full.x * LEAN), (360.0 + 2.0 * rise_px - HUD - MARGIN) / full.y)


## Altura del centro de la mesa, en coordenadas de la escena. Inclinada, la
## parte de abajo se ve más larga que la de arriba: por eso sube un poco.
static func middle(rise_px: float) -> float:
	return roundf(180.0 + (HUD - MARGIN) / 2.0) - (14.0 if rise_px > 0.0 else 0.0)
