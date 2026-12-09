# Velocity Rush — Multiplayer

<p align="center">
  <img src="docs/images/velocity-rush-banner.jpg" alt="Velocity Rush Banner" width="900"/>
</p>

Sonic-style party game for four developers. Godot 4 is the client and the ENet host. Python services cover saved records, the coach, and a testable room-event server.

Repository: [omarbaker35/velocity-rush-multiplayer](https://github.com/omarbaker35/velocity-rush-multiplayer)

## Game

A host opens a lobby. Friends join on the same machine or LAN. When everyone is ready the host starts a match: each player is a square that moves with the arrow keys and jumps with Space. A text coach can answer questions about those controls. Rings, final art, and voice are not in this starter. Details: [docs/GAME_OVERVIEW.md](docs/GAME_OVERVIEW.md).

## Team

| Role | Name | Folder |
|---|---|---|
| UI / UX | **Rua’a Saleh** | `ui/` |
| Game services and GDScript | **Dalia Moqadi** | `backend/`, `scripts/player/` |
| Multiplayer | **Mu’min Awwad** | `multiplayer/` |
| AI coach | **Omar Baker** | `agent/` |

Dalia leads integration. Full checklists: [docs/TEAM_RESPONSIBILITIES.md](docs/TEAM_RESPONSIBILITIES.md).

## Architecture

```text
UI  --signals-->  NetworkManager (ENet, UDP 7777)
UI  --HTTP------>  Backend :8000  --HTTP-->  Agent :8001
Multiplayer event server :7778 TCP   (protocol tests and future lobby events)
shared/   contracts used by all four
```

The backend does not simulate the match. The agent does not read the database. The event server does not replace the working Godot host. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) and [docs/COMMUNICATION_FLOW.md](docs/COMMUNICATION_FLOW.md).

## Repository

```text
velocity-rush-multiplayer/
├── README.md
├── CONTRIBUTING.md
├── project.godot
├── .env.example
├── docker-compose.yml
├── docs/
├── ui/            Rua’a
├── backend/       Dalia
├── agent/         Omar
├── multiplayer/   Mu’min
├── shared/
├── scenes/        test level, placeholder player, original lobby scene
└── scripts/player/
```

## Install and run

Requirements: Godot 4.3+, Python 3.11+, Git. No pip packages for the starter.

```bash
git clone https://github.com/omarbaker35/velocity-rush-multiplayer.git
cd velocity-rush-multiplayer
```

Godot: open this folder and press F5. The menu works with offline mock data.

Services, from this folder:

```bash
python3 -m agent.src.main
python3 -m backend.src.main
python3 -m multiplayer.src.main
```

`sh scripts/start_services.sh` starts all three. `docker compose up --build` starts the same three in containers. The Godot window stays on the host and talks to `localhost`.

Two players: Godot → Debug → Customize Run Instances → 2. Host, then Join with an empty IP. Both Ready, host starts.

More commands: [docs/DEVELOPMENT_GUIDE.md](docs/DEVELOPMENT_GUIDE.md).

## Tests

```bash
sh scripts/test_all.sh
GODOT_BIN=/path/to/Godot sh scripts/godot_smoke.sh
```

## Workflow

`main` plus `develop`, feature branches `feature/ui-setup`, `feature/backend-setup`, `feature/agent-setup`, `feature/multiplayer-setup`. Rules: [CONTRIBUTING.md](CONTRIBUTING.md).

## Status

| Piece | State |
|---|---|
| Godot lobby, spawn, host-authoritative movement | Kept from the existing project |
| Role 1 menus, lobby, HUD, pause, coach chat, theme, audio | Wired to NetworkManager, backend and agent through `ServiceBridge` |
| Players, games, rooms, sessions, health, coach proxy | Runnable API and unit tests |
| Coach `initialize` / `process` / `get_state` / `reset` | Mock provider, optional OpenAI via env |
| TCP room events | Runnable and unit tested, not yet driven by the Godot lobby |
| Rings, final art, voice, full physics | Not started |

Nothing here has been pushed. Commit and push when you want the team to see it.
