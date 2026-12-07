class SessionMemory:
    def __init__(self, limit: int = 20) -> None:
        self.limit = limit
        self.turns: list[dict] = []

    def add(self, message: str, reply: str) -> None:
        self.turns.append({"message": message, "reply": reply})
        if len(self.turns) > self.limit:
            self.turns = self.turns[-self.limit :]

    def clear(self) -> None:
        self.turns.clear()

    def snapshot(self) -> list[dict]:
        return list(self.turns)
