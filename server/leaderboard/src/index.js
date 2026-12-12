// Ranking online de Super Paria (Cloudflare Worker + D1).
//
//   POST /scores            {mode, score, name, player_id, version, sig}
//   GET  /scores?mode=arcade&scope=world|country&limit=50
//   GET  /me?mode=arcade&player_id=...
//
// El país sale de la propia conexión (request.cf.country): no hay que
// preguntarlo. La firma `sig` es un HMAC con una clave que lleva el juego; no
// es seguridad fuerte, pero filtra envíos hechos a mano.

const MODES = ["arcade", "run"];
const NAME_MAX = 12;

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "access-control-allow-origin": "*",
      "access-control-allow-headers": "content-type",
      "access-control-allow-methods": "GET, POST, OPTIONS",
    },
  });
}

function cleanName(n) {
  const s = String(n ?? "").toUpperCase().replace(/[^A-Z0-9 _\-ÑÁÉÍÓÚÜ]/g, "").trim().slice(0, NAME_MAX);
  return s || "JUGADOR";
}

async function hmacHex(secret, msg) {
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(msg));
  return [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

// Mejor puntuación de cada jugador, en orden.
async function top(env, mode, country, limit) {
  const where = country ? "mode = ?1 AND country = ?2" : "mode = ?1";
  const binds = country ? [mode, country] : [mode];
  const q = `SELECT player_id, name, country, MAX(score) AS score, MIN(created_at) AS at
             FROM scores WHERE ${where}
             GROUP BY player_id ORDER BY score DESC, at ASC LIMIT ${limit}`;
  const { results } = await env.DB.prepare(q).bind(...binds).all();
  return results.map((r, i) => ({ rank: i + 1, name: r.name, country: r.country, score: r.score, player_id: r.player_id }));
}

async function rankOf(env, mode, best, country) {
  const where = country ? "mode = ?1 AND country = ?3" : "mode = ?1";
  const q = `SELECT COUNT(*) AS n FROM (SELECT player_id, MAX(score) AS s FROM scores WHERE ${where} GROUP BY player_id) WHERE s > ?2`;
  const binds = country ? [mode, best, country] : [mode, best];
  const r = await env.DB.prepare(q).bind(...binds).first();
  return (r?.n ?? 0) + 1;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const country = (request.cf && request.cf.country) || "XX";
    if (request.method === "OPTIONS") return json({});

    try {
      if (url.pathname === "/scores" && request.method === "POST") {
        const b = await request.json();
        const mode = String(b.mode);
        const score = Math.floor(Number(b.score));
        const pid = String(b.player_id || "").slice(0, 64);
        if (!MODES.includes(mode) || !Number.isFinite(score) || score <= 0 || pid.length < 8) return json({ error: "datos" }, 400);
        const cap = Number(mode === "run" ? env.MAX_RUN : env.MAX_ARCADE);
        if (score > cap) return json({ error: "tope" }, 400);
        if (env.SECRET) {
          const want = await hmacHex(env.SECRET, `${mode}|${score}|${pid}`);
          if (want !== String(b.sig || "")) return json({ error: "firma" }, 403);
        }
        // como mucho 30 envíos por jugador y hora
        const recent = await env.DB.prepare("SELECT COUNT(*) AS n FROM scores WHERE player_id = ?1 AND created_at > ?2")
          .bind(pid, Date.now() - 3600_000).first();
        if ((recent?.n ?? 0) > 30) return json({ error: "demasiados" }, 429);
        const name = cleanName(b.name);
        await env.DB.prepare("INSERT INTO scores (mode, player_id, name, score, country, version, created_at) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)")
          .bind(mode, pid, name, score, country, String(b.version || "").slice(0, 16), Date.now()).run();
        // el nombre nuevo se aplica a todas sus filas
        await env.DB.prepare("UPDATE scores SET name = ?1 WHERE player_id = ?2").bind(name, pid).run();
        const best = await env.DB.prepare("SELECT MAX(score) AS s FROM scores WHERE mode = ?1 AND player_id = ?2").bind(mode, pid).first();
        return json({ ok: true, country, best: best.s, world: await rankOf(env, mode, best.s, null), local: await rankOf(env, mode, best.s, country) });
      }

      if (url.pathname === "/scores" && request.method === "GET") {
        const mode = url.searchParams.get("mode") || "arcade";
        if (!MODES.includes(mode)) return json({ error: "modo" }, 400);
        const scope = url.searchParams.get("scope") || "world";
        const limit = Math.min(100, Math.max(1, Number(url.searchParams.get("limit") || 50)));
        const c = scope === "country" ? (url.searchParams.get("country") || country) : null;
        return json({ country, scope, mode, entries: await top(env, mode, c, limit) });
      }

      if (url.pathname === "/me" && request.method === "GET") {
        const mode = url.searchParams.get("mode") || "arcade";
        const pid = url.searchParams.get("player_id") || "";
        const best = await env.DB.prepare("SELECT MAX(score) AS s FROM scores WHERE mode = ?1 AND player_id = ?2").bind(mode, pid).first();
        if (!best || best.s == null) return json({ country, best: 0 });
        return json({ country, best: best.s, world: await rankOf(env, mode, best.s, null), local: await rankOf(env, mode, best.s, country) });
      }

      return json({ error: "no encontrado" }, 404);
    } catch (e) {
      return json({ error: "servidor", detail: String(e) }, 500);
    }
  },
};
