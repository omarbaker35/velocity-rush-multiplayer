-- A room is "adopted" once its game server first reports it in a heartbeat. An idle server that no
-- longer reports an adopted room has released it (room emptied / race over), so the room is closed
-- instead of being handed back as a fresh assignment.
ALTER TABLE rooms ADD COLUMN adopted_at TIMESTAMPTZ;
UPDATE rooms SET adopted_at = updated_at WHERE player_count > 0 OR status = 'racing';
