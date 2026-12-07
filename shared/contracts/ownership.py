"""Who is allowed to change each shared structure.

Live multiplayer membership is not the same record as a saved room row.
"""

OWNERSHIP = {
    "Player": "backend",
    "Game": "backend",
    "GameSession": "backend",
    "RoomRecord": "backend",
    "LiveRoom": "multiplayer",
    "GameState": "multiplayer",
    "GameEvent": "multiplayer",
    "AgentRequest": "agent",
    "AgentResponse": "agent",
    "Presentation": "ui",
}
