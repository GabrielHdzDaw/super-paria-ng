# SuperParia (Godot)

Migración de Super Paria NG (Angular) a Godot 4.7, en pixel art.

## Abrir el proyecto

1. Instala [Godot 4.7](https://godotengine.org/download) (versión estándar, no .NET).
2. En el gestor de proyectos, **Importar** y elige `godot/project.godot`.
3. F5 para jugar. Desde el menú, *GALERIA (DEV)* enseña todas las cartas.

## Estructura

| Carpeta | Contenido |
| --- | --- |
| `assets/art/placeholder/` | Arte provisional generado por `tools/gen_placeholders.py` |
| `assets/audio/` | Música (ogg), efectos y voces de combo del juego original |
| `assets/fonts/` | Jersey 10 y Silkscreen (licencia OFL, incluida) |
| `src/autoload/` | `Palette` (colores), `Audio` (música y efectos), `Scenes` (transiciones) |
| `src/cards/` | `CardView`: carta compuesta por código |
| `src/ui/` | Tema global y shader de fondo |
| `scenes/` | Menú principal y escenas de desarrollo |
| `docs/` | [Guía visual](docs/GUIA_VISUAL.md) |

## Regenerar los placeholders

```bash
python3 godot/tools/gen_placeholders.py   # requiere Pillow
```

## Plan

1. Guía visual, esqueleto y placeholders (hecho).
2. Motor de reglas en GDScript (Arcade, Run, Zen) con tests.
3. Escenas jugables: tablero, HUD, hall, tienda, resumen.
4. Menús estilizados, *juice* y fondo animado propio.
