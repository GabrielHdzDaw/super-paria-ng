# Ranking online de Super Paria

Un Worker de Cloudflare con una base de datos D1. Guarda las puntuaciones de
Arcade y Run y devuelve el ranking mundial, el de tu país (lo saca de la
conexión, sin preguntar) y tu puesto. El plan gratuito de Cloudflare basta.

## Publicarlo (una vez)

Necesitas Node.js instalado y una cuenta de Cloudflare.

```bash
cd server/leaderboard
npm install
npx wrangler login                                  # abre el navegador para entrar
npx wrangler d1 create super-paria-ranking          # copia el "database_id" que sale
#   pégalo en wrangler.toml, en database_id
npx wrangler d1 execute super-paria-ranking --remote --file=schema.sql
npx wrangler secret put SECRET                      # pega la clave de SECRET en src/autoload/leaderboard.gd
npx wrangler deploy                                 # te da una dirección https://super-paria-ranking.<tu-usuario>.workers.dev
```

Pega esa dirección en `API_URL` de `godot/src/autoload/leaderboard.gd` y
vuelve a exportar el juego. Hasta entonces la pestaña de récords locales
funciona y las puntuaciones se guardan para enviarlas en cuanto haya servidor.

## Probarlo en local

```bash
echo "SECRET=<la misma clave>" > .dev.vars
npx wrangler d1 execute super-paria-ranking --local --file=schema.sql
npx wrangler dev --local --port 8787
# y abre el juego con SUPERPARIA_API=http://127.0.0.1:8787
```

## API

- `POST /scores` `{mode, score, name, player_id, version, sig}` guarda una partida.
- `GET /scores?mode=arcade|run&scope=world|country&limit=50` mejores de cada jugador.
- `GET /me?mode=…&player_id=…` tu mejor puntuación y tu puesto mundial y en tu país.
