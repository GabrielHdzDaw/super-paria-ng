# Récords de Arcade y Run

[Inicio](../../README.md) · [Cliente de Godot](../../src/autoload/leaderboard.gd) · [Worker](src/index.js) · [Esquema D1](schema.sql)

`Session` envía las runs y las partidas de Arcade de **4 × 4**. Los demás tamaños de Arcade conservan su propio récord local. Este servicio es independiente de Steam y de la sala Versus.

El cliente guarda diez puntuaciones por modo y una cola en `user://scores.cfg`. Con `API_URL` vacía y sin variable de entorno, trabaja en local. Al configurar el servidor vuelve a intentar los envíos pendientes. Para las pruebas usa un perfil aislado como se explica en [Desarrollo](../../docs/DESARROLLO.md).

## Prueba local

Desde la raíz, con Node.js y npm instalados, ejecuta en PowerShell lo siguiente.

```powershell
cd server/leaderboard
npm ci
npx wrangler d1 execute super-paria-ranking --local --file=schema.sql
npx wrangler dev --local --port 8787
```

Para probar la firma, define `SECRET` en `.dev.vars` con el valor que utilice el cliente de prueba. Este archivo está excluido de Git. En otra consola, desde la raíz del proyecto, comprueba la consulta y arranca el juego.

```powershell
$env:SUPERPARIA_API = 'http://127.0.0.1:8787'
Invoke-RestMethod "$env:SUPERPARIA_API/scores?mode=arcade&scope=world"
& ..\Godot_v4.7.2-stable_win64_console.exe --path .
```

La variable de entorno tiene prioridad sobre `API_URL`. Una base vacía debe devolver `entries` sin resultados. Termina una partida de Arcade 4 × 4 con puntuación positiva y repite la consulta.

## Despliegue en Cloudflare

Desde `server/leaderboard/`, tras instalar las dependencias, inicia sesión y crea la base si todavía no existe.

```sh
npx wrangler login
npx wrangler d1 create super-paria-ranking
```

Sustituye el marcador `database_id` de `wrangler.toml` por el identificador de la base elegida. Confirma el destino antes de aplicar el esquema remoto.

```sh
npx wrangler d1 execute super-paria-ranking --remote --file=schema.sql
npx wrangler secret put SECRET
npx wrangler deploy
```

Configura la URL publicada en `src/autoload/leaderboard.gd` desde la raíz y vuelve a exportar. El Worker comprueba la firma cuando se configura `SECRET`. La clave también está en el cliente y el Worker no reproduce las partidas.

## API

| Petición | Resultado |
|---|---|
| `POST /scores` con JSON `{mode, score, name, player_id, version, sig}` | Registra la partida y devuelve `ok`, `country`, `best`, `world` y `local`. El nombre se actualiza en las filas del jugador. |
| `GET /scores?mode=arcade&scope=world&limit=50` | Mejores resultados por jugador. Acepta `run`, ámbito `country` y filtro opcional `country=ES`. Límite de 1 a 100. |
| `GET /me?mode=run&player_id=…` | Mejor puntuación y puestos mundial y nacional. Sin registros devuelve `best: 0` y el país. |

El país procede de la conexión o toma el valor `XX`. Los topes configurados son 2.000.000 en Arcade y 20.000.000 en Run. El Worker devuelve 400 por datos inválidos o exceso de puntuación, 403 por firma incorrecta y 429 por frecuencia excesiva. El cliente retira de la cola las respuestas HTTP inferiores a 500, incluidos esos rechazos. Los fallos de transporte y los errores 5xx mantienen el envío pendiente.
