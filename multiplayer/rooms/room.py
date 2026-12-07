from shared.contracts.validation import MAX_PLAYERS


class Room:
    def __init__(self, room_id: str, name: str, host_id: str) -> None:
        self.room_id = room_id
        self.name = name
        self.host_id = host_id
        self.phase = "lobby"
        self.seed: int | None = None
        self.last_action: dict | None = None
        self.max_players = MAX_PLAYERS
        self.members: dict[str, dict] = {}

    def snapshot(self) -> dict:
        players = []
        for player_id, member in self.members.items():
            players.append(
                {
                    "player_id": player_id,
                    "name": member["name"],
                    "ready": member["ready"],
                    "host": player_id == self.host_id,
                    "connected": member["connected"],
                }
            )
        return {
            "room_id": self.room_id,
            "name": self.name,
            "phase": self.phase,
            "players": players,
            "seed": self.seed,
            "last_action": self.last_action,
        }
