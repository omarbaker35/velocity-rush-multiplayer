-- Ring Rush initial schema.
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ---------------------------------------------------------------- accounts
CREATE TABLE users (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  username      TEXT UNIQUE,                       -- NULL for guests
  username_key  TEXT GENERATED ALWAYS AS (lower(username)) STORED UNIQUE,
  email         TEXT,
  password_hash TEXT,                              -- scrypt; NULL for guests
  display_name  TEXT NOT NULL,
  is_guest      BOOLEAN NOT NULL DEFAULT false,
  banned        BOOLEAN NOT NULL DEFAULT false,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  last_login_at TIMESTAMPTZ,
  CONSTRAINT display_name_len CHECK (char_length(display_name) BETWEEN 3 AND 24),
  CONSTRAINT guest_or_password CHECK (is_guest OR password_hash IS NOT NULL)
);

-- Rotating refresh tokens. Only a SHA-256 hash of the token is stored. Tokens of one login share a
-- family; presenting an already-rotated token revokes the whole family (theft detection).
CREATE TABLE refresh_tokens (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  family_id   UUID NOT NULL,
  token_hash  TEXT NOT NULL UNIQUE,
  expires_at  TIMESTAMPTZ NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  revoked_at  TIMESTAMPTZ,
  replaced_by UUID
);
CREATE INDEX refresh_tokens_user ON refresh_tokens(user_id);
CREATE INDEX refresh_tokens_family ON refresh_tokens(family_id);

-- ---------------------------------------------------------------- progression
CREATE TABLE player_stats (
  user_id      UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  xp           INTEGER NOT NULL DEFAULT 0,
  rating       INTEGER NOT NULL DEFAULT 1000,
  races        INTEGER NOT NULL DEFAULT 0,          -- verified online races
  wins         INTEGER NOT NULL DEFAULT 0,
  solo_runs    INTEGER NOT NULL DEFAULT 0,
  total_rings  BIGINT  NOT NULL DEFAULT 0,
  best_score   INTEGER NOT NULL DEFAULT 0,
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE achievements (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  description TEXT NOT NULL,
  sort_order  INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE user_achievements (
  user_id        UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  achievement_id TEXT NOT NULL REFERENCES achievements(id),
  unlocked_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, achievement_id)
);

INSERT INTO achievements (id, name, description, sort_order) VALUES
  ('first_race',     'Off the Line',       'Finish your first verified online race.', 1),
  ('first_win',      'Ring Leader',        'Win an online race.', 2),
  ('ring_hoarder',   'Ring Hoarder',       'Finish a race holding 100 or more rings.', 3),
  ('untouchable',    'Untouchable',        'Win an online race against 3 or more racers.', 4),
  ('veteran',        'Veteran Courier',    'Complete 25 verified online races.', 5),
  ('speed_demon',    'Speed Demon',        'Beat the par time of any stage by 20% (S rank).', 6),
  ('time_attacker',  'Time Attacker',      'Submit a validated solo run.', 7),
  ('abyss_walker',   'Abyss Walker',       'Finish Neon Abyss Act 2.', 8),
  ('ring_millionaire','Ring Collector',    'Collect 1,000 rings across all races.', 9);

-- Solo (client-simulated) runs: plausibility-checked, score recomputed by the server, but never
-- treated as authoritative ("verified" stays false). Shown on the separate time-attack board.
CREATE TABLE runs (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  level_id      TEXT NOT NULL,
  character_id  TEXT NOT NULL,
  finished      BOOLEAN NOT NULL,
  time_ms       INTEGER NOT NULL,
  rings         INTEGER NOT NULL,
  enemies       INTEGER NOT NULL,
  score         INTEGER NOT NULL,
  verified      BOOLEAN NOT NULL DEFAULT false,
  client_version TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX runs_board ON runs(level_id, finished, time_ms);
CREATE INDEX runs_user ON runs(user_id, created_at DESC);

-- ---------------------------------------------------------------- multiplayer
CREATE TABLE game_servers (
  id          TEXT PRIMARY KEY,
  host        TEXT NOT NULL,
  port        INTEGER NOT NULL,
  state       TEXT NOT NULL,              -- idle | lobby | loading | countdown | racing | results
  room_id     UUID,
  players     INTEGER NOT NULL DEFAULT 0,
  max_players INTEGER NOT NULL DEFAULT 6,
  version     TEXT,
  protocol    INTEGER,
  last_seen   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE rooms (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code         TEXT NOT NULL,
  level_id     TEXT NOT NULL,
  max_players  INTEGER NOT NULL CHECK (max_players BETWEEN 2 AND 6),
  is_private   BOOLEAN NOT NULL DEFAULT false,
  host_user    UUID REFERENCES users(id) ON DELETE SET NULL,
  server_id    TEXT REFERENCES game_servers(id) ON DELETE SET NULL,
  status       TEXT NOT NULL DEFAULT 'open',   -- open | racing | closed
  player_count INTEGER NOT NULL DEFAULT 0,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX rooms_open_code ON rooms(code) WHERE status <> 'closed';
CREATE INDEX rooms_listing ON rooms(status, is_private, level_id);

-- Every user a ticket was issued to. Match results may only credit users listed here.
CREATE TABLE room_members (
  room_id   UUID NOT NULL REFERENCES rooms(id) ON DELETE CASCADE,
  user_id   UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  issued_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (room_id, user_id)
);

CREATE TABLE matches (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id     UUID NOT NULL REFERENCES rooms(id) ON DELETE CASCADE,
  server_id   TEXT NOT NULL,
  level_id    TEXT NOT NULL,
  started_at  BIGINT NOT NULL,         -- unix seconds reported by the game server (idempotency key)
  duration_ms INTEGER NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (room_id, started_at)
);

CREATE TABLE match_players (
  match_id      UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  user_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  character_id  TEXT NOT NULL,
  placement     INTEGER NOT NULL,
  finished      BOOLEAN NOT NULL,
  time_ms       INTEGER NOT NULL,
  rings         INTEGER NOT NULL,
  enemies       INTEGER NOT NULL,
  score         INTEGER NOT NULL,
  xp_gained     INTEGER NOT NULL,
  rating_before INTEGER NOT NULL,
  rating_after  INTEGER NOT NULL,
  PRIMARY KEY (match_id, user_id)
);
CREATE INDEX match_players_user ON match_players(user_id);

-- ---------------------------------------------------------------- abuse controls & AI
CREATE TABLE rate_limits (
  key          TEXT NOT NULL,
  window_start TIMESTAMPTZ NOT NULL,
  count        INTEGER NOT NULL,
  PRIMARY KEY (key, window_start)
);

CREATE TABLE ai_usage (
  user_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  day           DATE NOT NULL,
  requests      INTEGER NOT NULL DEFAULT 0,
  input_tokens  INTEGER NOT NULL DEFAULT 0,
  output_tokens INTEGER NOT NULL DEFAULT 0,
  cache_hits    INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, day)
);

CREATE TABLE ai_cache (
  key        TEXT PRIMARY KEY,
  reply      TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  hits       INTEGER NOT NULL DEFAULT 0
);
