# Steam: puesta en marcha

El juego funciona sin Steam. Todo lo de esta guía activa las funciones de Steam cuando tengas app id.

## 1. GodotSteam

1. En Godot, abre **AssetLib** y busca **GodotSteam GDExtension** (versión para Godot 4.x). Instálalo.
2. Copia `steam_api64.dll` (Windows) o `libsteam_api.so` (Linux) junto al ejecutable exportado si el addon no lo hace solo.
3. `Platform` detecta el singleton `Steam` al arrancar. Sin él, todo va en modo local.

## 2. App id

- Cambia `STEAM_APP_ID` en `src/autoload/platform.gd` (ahora es 480, la app de pruebas de Valve).
- Cambia `Session.STEAM_URL` (botón de lista de deseados de la demo).
- La demo tiene su propio app id en Steamworks; exporta el preset "Windows Demo" con ese id.

## 3. Logros

En Steamworks > Stats & Achievements, crea los logros con estos nombres de API (los mismos que `Catalog.ACHIEVEMENTS`):

FIRST_WIN, ASCENDED, HALFWAY_UP, SUMMIT, GODLIKE, BEYOND, FLAWLESS, PERFECT_RUN, BOSS_SLAYER, ALL_BOSSES, COLLECTOR, ENDLESS_6, DAILY, WANDERER, TYCOON

Iconos: 256x256, versión en color y en gris.

## 4. Rankings

Se crean solos con `findOrCreateLeaderboard` (orden descendente, valor numérico):

- `daily_AAAA-MM-DD`: una por día.
- `endless`: mejor puntuación en modo infinito.
- `ascension_0` … `ascension_8`.

Antes de enviar, `Platform.submit_run` repite la run con `Replay.verify`. Si la puntuación no cuadra, no se envía. Steam no valida en servidor: para rankings a prueba de trampas hará falta el servidor del VS online (fase 5), que podrá repetir el replay guardado en el historial.

## 5. Steam Cloud (Auto-Cloud)

En Steamworks > Steam Cloud, activa Auto-Cloud con:

| Raíz | Subdirectorio | Patrón |
|---|---|---|
| WinAppDataRoaming | SuperParia | `*.cfg` |
| LinuxXdgDataHome | SuperParia | `*.cfg` |

Archivos: `progress.cfg`, `settings.cfg`, `leaderboards.cfg` (la demo usa `progress_demo.cfg`).

## 6. Steam Deck

- El mando mueve el puntero (autoload `Gamepad`). Marca en Steamworks que el juego usa "mando con puntero".
- La resolución 640x360 escala a 1280x800 con bandas finas; los textos se leen bien a esa escala.
- Pendiente: probar en hardware real.
