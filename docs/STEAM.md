# Integración de Steam

[Inicio](../README.md) · [Pruebas y exportación](DESARROLLO.md)

El proyecto funciona en local. La configuración actual usa el identificador de pruebas 480 y una URL genérica de la tienda. La integración depende de [Platform](../src/autoload/platform.gd). El [servidor de récords](../server/leaderboard/README.md) y las partidas ENet funcionan por separado.

## Preparar una compilación

1. Integra una versión de GodotSteam compatible con el proyecto y comprueba que la exportación incluye sus bibliotecas nativas.
2. Configura `Platform.STEAM_APP_ID` y la página del juego en `Session.STEAM_URL`. La característica `demo` limita el contenido. El código usa una sola constante de Steam, así que revisa el identificador de cada compilación antes de distribuirla.
3. Comprueba `Platform.backend()`. Devuelve `steam` si la inicialización funciona y `local` en caso contrario. Prueba ambos arranques.

## Logros

Al iniciar con Steam se vuelven a registrar los logros locales. Usa los siguientes identificadores de `Catalog.ACHIEVEMENTS` en Steamworks.

FIRST_WIN, ASCENDED, HALFWAY_UP, SUMMIT, GODLIKE, BEYOND, FLAWLESS, PERFECT_RUN, BOSS_SLAYER, ALL_BOSSES, COLLECTOR, ENDLESS_6, DAILY, WANDERER, TYCOON

## Clasificaciones de Run

`Platform.board_for()` selecciona la tabla diaria (`daily_AAAA-MM-DD`), la infinita (`endless`) o la de ascensión (`ascension_0` a `ascension_8`). Excluye las runs cortas de la demo. Antes de registrar el resultado, `submit_run()` comprueba la repetición en el cliente mediante `Replay.verify()`.

El registro local conserva diez entradas por tabla. Con Steam activo se solicita además la subida. Si el complemento admite `findOrCreateLeaderboard`, Platform pide una tabla numérica descendente. Si solo admite `findLeaderboard`, prepara las tablas de antemano.

## Guardado en la nube

La configuración de Auto-Cloud se realiza en Steamworks. Revisa la carpeta de usuario `SuperParia` en cada plataforma y prueba con dos perfiles de prueba antes de publicar.

| Datos | Archivos que conviene evaluar |
|---|---|
| Progreso | `progress.cfg` y, por separado, `progress_demo.cfg` |
| Partida en curso | `run.bin` o `run_demo.bin`, con su respaldo `.bak` |
| Preferencias y tablas locales | `settings.cfg`, `leaderboards.cfg` |
| Identidad y cola HTTP | `scores.cfg`. Comprueba posibles envíos duplicados antes de sincronizarlo. |

Un patrón limitado a `*.cfg` deja fuera la partida en curso. Comprueba la reanudación tras cambiar de equipo y la separación de la demo.

## Mando y Steam Deck

`Gamepad` convierte la cruceta y los sticks en un puntero. A acepta y B o Start cancelan. Comprueba el menú, el mapa y la esfera en hardware real a 1280 × 800. La resolución base es 640 × 360.
