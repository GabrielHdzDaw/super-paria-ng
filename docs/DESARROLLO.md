# Desarrollo de SuperParia

[Inicio](../README.md) · [Arte](GUIA_VISUAL.md) · [Steam](STEAM.md) · [Servidor](../server/leaderboard/README.md)

## Historial y carpetas

`master` contiene el proyecto de Godot en la raíz y el servidor en `server/leaderboard/`. La web original en Angular ya no está en `master`. Sigue en el historial y se recupera desde el commit `bb8fc3f`, por ejemplo con `git switch -c angular bb8fc3f`. La carpeta local anidada `godot/`, si existe, es una copia antigua ignorada.

Para traer las novedades, ejecuta desde la raíz lo siguiente.

```powershell
git status -sb
git pull --ff-only origin master
```

Deja fuera de Git las claves de firma, las compilaciones, la caché y los ZIP.

## Estructura

| Carpeta | Contenido |
| --- | --- |
| `assets/art/placeholder/` | Arte provisional generado por `tools/gen_placeholders.py` |
| `assets/audio/` | Música (ogg), efectos y voces de combo del juego original |
| `assets/fonts/` | Jersey 10, Jersey 15 y Silkscreen (licencia OFL, incluida) |
| `src/autoload/` | `Palette` (colores), `Audio` (música y efectos), `Scenes` (transiciones), `Session` (modo, run en curso, ajustes y récords), `Parallax` (ratón), `Progress` (logros y desbloqueos) |
| `src/engine/` | Reglas puras, sin nodos: `GameEngine`, `RoguelikeRun`, `Catalog` (comodines, mejoras, jefes, cartas especiales), `SeededRng` |
| `src/cards/` | `CardView`: carta compuesta por código |
| `src/ui/` | Tema, `BattleBackground` (fondo psicodélico propio), `JokerView`, `ClockIcon`, utilidades de *juice* (`UI`) |
| `scenes/game/` | Partida (partida y HUD) |
| `scenes/run/` | Hall (tienda, mazo, comodines) y elección de comodín o mejora |
| `scenes/summary/`, `scenes/options/` | Resumen final y opciones |
| `tests/` | Tests del motor y recorrido de capturas |
| `docs/` | [Guía visual](GUIA_VISUAL.md) |

| `scenes/versus/` | Sala y resultado del duelo por red. `Net` gestiona ENet. |
| `scenes/run/versus_table.tscn` | Presentación y apuesta en la campaña |
| `src/cards/table_3d.gd` y `sphere_table.gd` | Presentación de la mesa y de la esfera final |
| `scenes/meta/`, `avatar/`, `records/` dentro de `scenes/` | Mejoras permanentes, personaje y récords |

## Datos locales

En Windows, `user://` corresponde a `%APPDATA%\SuperParia`. Para probar sin tocar tu perfil, inicia una sesión de PowerShell y asigna `$env:APPDATA = "$PWD\.godot\pruebas"` antes de abrir el juego en esa sesión.

| Archivo | Contenido |
|---|---|
| `settings.cfg` | Preferencias, idioma y avatar |
| `progress.cfg` o `progress_demo.cfg` | Logros, desbloqueos e historial de hasta 20 runs |
| `run.bin` o `run_demo.bin` y su `.bak` | Partida reanudable y respaldo |
| `leaderboards.cfg` | Clasificaciones locales de Platform |
| `scores.cfg` | Récords de Arcade y Run, identificador y cola de envío de Leaderboard |

## Pruebas desde PowerShell

En este equipo el ejecutable está junto a la carpeta del proyecto. Ajusta la primera línea si lo tienes en otra ruta. La importación prepara las clases, los recursos y las traducciones en una copia recién clonada.

```powershell
$godot = '..\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --import
python tools/check_i18n.py
foreach ($test in 'run_tests','run_resume','check_locales','table_3d','combo_impact','fever_hud','table_drop','keep_playing') {
    & $godot --headless --path . -s "res://tests/$test.gd"
    if ($LASTEXITCODE -ne 0) { throw "Falló $test" }
}
```

La revisión con Godot 4.7.2 dio 1.734 comprobaciones del motor, reanudación correcta, 1.214 entradas por idioma y los cinco tipos de mesa de la prueba 3D. Repite la importación después de editar `i18n/strings.csv`. Comprueba en pantalla los símbolos que requieren una fuente de respaldo.

### Puntuación y animación

`GameUnits.amount()` multiplica por diez las gemas de puntuación y las almas que ve el jugador. Guarda y transmite los valores base para poder comparar partidas de distintas versiones. Los porcentajes, las cantidades de cartas y los niveles de combo se mantienen. El reloj usa `GameUnits.seconds()` y el tiempo restante del temporizador para mostrar centésimas entre los pasos del motor sin modificar la repetición.

`GameUnits.BONUS` (5.000 gemas en pantalla) es la unidad de los premios. Cartas, comodines, apuestas, eventos, interés y bolsa inicial son múltiplos suyos. Si la cambias, actualiza también los textos de `i18n/strings.csv`. La estadística `chips_total` suma la puntuación y los premios de cada mesa ganada, y sus objetivos en `Catalog` están en unidades base.

`GameEngine.live_score()` incluye el combo abierto. `combo_score()` devuelve la puntuación ya consolidada para el resultado de la mesa. El motor calcula el incremento de Fiebre después de los modificadores. `RoguelikeRun` y `RunSave` conservan la activación y el fallo consumido.

`game_screen.gd` agrupa los premios de cada jugada y los lanza con `reward_flight.gd` sin parar el reloj ni bloquear las cartas, así que pueden volar varios a la vez. La señal `rewards_done` permite que las pruebas, el cambio de oleada y el cierre de la mesa esperen al cobro. Para revisar el efecto con GPU, ejecuta `& $godot --path . -s res://tests/fever_hud.gd` y consulta las capturas `fever*.png` dentro de `.godot/`.

### Entrada de la mesa

`_drop_table()` de `game_screen.gd` deja caer la mesa, hace temblar la pantalla con `ComboImpact.slam()` y la inclina antes de repartir. Entre oleadas la mesa no se mueve. La inclinación es `SEAT` en `table_3d.gd`. Los controles de las cartas siguen en una cuadrícula plana: `project()` y `unproject()` convierten entre la mesa y la pantalla, y `CardView.to_flat` corrige el ratón. Sin 2.5D la mesa cae igual, pero no se inclina.

### Pruebas con imagen

```powershell
$env:SHOTS_DIR = "$PWD\.godot\shots"
& $godot --path . res://tests/screenshot_tour.tscn
& $godot --path . --fixed-fps 60 res://tests/boss_tour.tscn
$env:SP_MOBILE = '1'
& $godot --path . --resolution 2400x1080 res://tests/perf_bench.tscn
Remove-Item Env:SP_MOBILE
```

Revisa también `menu_tour`, `title_tour`, `versus_tour` y `tutorial_tour` en `tests/`. Para validar la red hacen falta dos instancias. La simulación móvil permite evaluar el diseño, pero el rendimiento final se mide en el dispositivo.

## Exportación

Los perfiles de `export_presets.cfg` son Windows, Windows Demo, Linux, Android e iOS. Instala las plantillas correspondientes a tu versión de Godot y revisa el destino y la firma de cada perfil. Para comprobar los límites de la demo en el editor, inicia Godot con `$env:SUPERPARIA_DEMO = '1'` y elimina la variable después de la prueba. El perfil Windows Demo incluye la característica `demo`.

### muOS y otras consolas con PortMaster

El perfil `muOS` exporta Linux arm64 con la característica `handheld`: pantalla 4:3,
puntero propio para el mando y efectos ligeros. `SP_HANDHELD=1` lo simula en PC, y
`tests/handheld.gd` lo comprueba. En ese perfil la mesa ocupa casi todo el
alto y los marcadores se aprietan a los lados: las medidas están en
`src/ui/table_fit.gd` y `tests/handheld_tour.gd` saca capturas de cada mesa. Para montar el port, junta `tools/muos/SuperParia.sh`
y `tools/muos/superparia/` con `superparia.arm64` y `superparia.pck`. La carátula sale de
`tools/muos/art/cover.tscn`. Usa Westonpack,
porque Godot 4 necesita un escritorio que muOS no tiene.

## Rendimiento en móvil

- Por defecto el móvil usa el escalado **RENDIMIENTO (PIXEL)**: dibuja a la resolución del juego
  (800x360 en un 20:9) y lo estira, en vez de a la nativa (2400x1080, 9 veces más píxeles).
  Se puede volver a ALTA RESOLUCION en Opciones > Pantalla.
- El bloom de móvil (`crt_mobile.gdshader`) lee la pantalla ya desenfocada por la GPU (mipmaps)
  con 5 muestras, en vez de las 34 del de PC.
- Los fondos (`BattleBackground`, `MistBackground`) se dibujan en un SubViewport a la resolución
  del juego (`LowRes`): se ven igual y no dependen de la resolución de la pantalla.
- Opciones > Pantalla > MOSTRAR FPS enseña los FPS reales en el dispositivo.

## Gemas y tiempo en Run

El saldo persistente es RoguelikeRun.score. El campo target_base guarda la meta superada más el premio fijo de victoria. El guardado anterior se migra tomando la puntuación como base y sumando las fichas antiguas una sola vez. Las claves internas de bonificaciones y estadísticas conservan sus nombres históricos.

En mesa, wallet contiene el saldo de entrada ajustado por penalizaciones. El marcador suma ese saldo, live_score() y chips_earned. La señal credited reparte el incremento visible con cociente y resto. El reloj permanece detenido hasta arrived. Al cerrar la mesa, finish_board() contabiliza los extras una sola vez mediante el desglose.

Los precios en segundos se comprueban con can_pay() sobre available_time(). El gasto consume primero el tiempo comprado. Solo buy_time() convierte gemas en segundos. La prueba fever_hud.gd comprueba cada abono y pulsa el botón de compra en la tienda.
