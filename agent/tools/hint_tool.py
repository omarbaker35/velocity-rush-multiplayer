"""Keyword hints taken from the documented starter rules. No live database access."""

RULES = (
    (("jump", "space", "قفز"), "Jump with Space. The host simulates the jump."),
    (("move", "arrow", "left", "right", "حرك"), "Move with the left and right arrow keys. Your peer sends the input; the host moves the body."),
    (("host", "port", "7777", "استضيف"), "Host opens UDP port 7777 and is the authority. A lobby holds up to 4 players."),
    (("join", "ip", "انضم"), "Join with the host IP. Leave the address empty to use 127.0.0.1."),
    (("ready", "start", "جاهز"), "Each player toggles Ready. The host can start when at least two players are ready."),
    (("ring", "حلق"), "Rings are part of the planned game and are not in this starter build."),
    (("leave", "disconnect", "اطلع"), "Leave closes your connection. If the host leaves, the session ends."),
)

DEFAULT = "I can help with host, join, ready, move, jump, or leave. Ring collection is not in this build yet."


def lookup_hint(message: str) -> tuple[str, str]:
    lower = message.lower()
    for keys, text in RULES:
        if any(key in lower for key in keys):
            return keys[0], text
    return "general", DEFAULT
