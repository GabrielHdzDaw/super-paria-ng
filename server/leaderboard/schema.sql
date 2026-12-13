-- Ranking de Super Paria. Una fila por partida enviada; el ranking usa la
-- mejor de cada jugador.
CREATE TABLE IF NOT EXISTS scores (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  mode TEXT NOT NULL,            -- 'arcade' | 'run'
  player_id TEXT NOT NULL,       -- id aleatorio que genera el juego
  name TEXT NOT NULL,
  score INTEGER NOT NULL,
  country TEXT NOT NULL DEFAULT 'XX',
  version TEXT,
  created_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_scores_mode_score ON scores(mode, score DESC);
CREATE INDEX IF NOT EXISTS idx_scores_mode_country ON scores(mode, country, score DESC);
CREATE INDEX IF NOT EXISTS idx_scores_player ON scores(player_id, mode);
