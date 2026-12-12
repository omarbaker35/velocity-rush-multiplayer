
CREATE TABLE IF NOT EXISTS players (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    token TEXT NOT NULL,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS games (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    status TEXT NOT NULL,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS rooms (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    host_player_id TEXT NOT NULL,
    status TEXT NOT NULL,
    max_players INTEGER NOT NULL,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS game_sessions (
    id TEXT PRIMARY KEY,
    game_id TEXT NOT NULL,
    room_id TEXT NOT NULL,
    status TEXT NOT NULL,
    created_at TEXT NOT NULL
);

-- Role 2: Persistent race results
CREATE TABLE IF NOT EXISTS race_results (
    id TEXT PRIMARY KEY,
    player_id TEXT NOT NULL,
    level TEXT NOT NULL,
    time REAL NOT NULL CHECK (time >= 0),
    rings INTEGER NOT NULL CHECK (rings >= 0),
    lives INTEGER NOT NULL CHECK (lives >= 0),
    completed INTEGER NOT NULL CHECK (completed IN (0, 1)),
    created_at TEXT NOT NULL,
    FOREIGN KEY (player_id) REFERENCES players(id)
);

CREATE INDEX IF NOT EXISTS idx_race_results_player
ON race_results(player_id);

CREATE INDEX IF NOT EXISTS idx_race_results_best_time
ON race_results(player_id, level, completed, time);
