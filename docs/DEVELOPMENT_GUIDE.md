# Development guide

Run commands from the repository root. Python 3.11+ is enough. There is nothing to `pip install` for the starter.

## Whole stack

Godot client (always on the developer machine):

```bash
# Open this folder in Godot 4.3+ and press F5.
# Or, if the executable is on your PATH:
godot --path . 
```

Python services, three terminals:

```bash
python3 -m agent.src.main
python3 -m backend.src.main
python3 -m multiplayer.src.main
```

Or one terminal:

```bash
sh scripts/start_services.sh
```

Or containers (the Godot client stays outside Docker and uses `localhost`):

```bash
docker compose up --build
```

Copy `.env.example` to `.env` only when you want to override ports or set an OpenAI key. The processes also read real environment variables.

## Tests

```bash
sh scripts/test_all.sh
GODOT_BIN=/path/to/Godot sh scripts/godot_smoke.sh
```

GitHub Actions runs the Python suites only.

## Two-player check

Godot: Debug → Customize Run Instances → 2. Host in the first window. Join in the second with an empty IP. Both press Ready. The host presses Start. Arrow keys and Space move the squares.

## Ports

| Port | Process |
|---|---|
| 7777 UDP | Godot ENet host |
| 7778 TCP | Multiplayer event server |
| 8000 | Backend |
| 8001 | Agent |

Do not point the event server at 7777. That port is already the game host.
