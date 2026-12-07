# Contributing

## Branches

- `main` is the playable line.
- `develop` is the integration line. Create it from `main` when the team starts weekly merges.
- Feature branches:
  - `feature/ui-setup`
  - `feature/backend-setup`
  - `feature/agent-setup`
  - `feature/multiplayer-setup`
  - later work: `feature/<module>-<short-name>`, for example `feature/ui-hud`

Stay inside your module folder unless the task is a shared contract.

## Commits

Use a prefix and say why:

```text
ui: show ready state on the lobby roster
backend: reject empty player names
agent: fall back when the provider times out
multiplayer: keep a seat after a client drops
shared: add seed to game state
```

## Pull requests

- One module per pull request when you can.
- Describe how you tested it.
- UI changes need a Godot run. Backend, agent, and multiplayer changes need `sh scripts/test_all.sh`.
- Dalia reviews integration. The module owner reviews their own area. A second teammate reviews before merge.
- Do not merge a multiplayer change that was only tried with one instance.

## Shared contracts

Files under `shared/` and `docs/API_CONTRACTS.md` change only through a pull request that names the contract version impact. Update `shared/constants/events.py` and `shared/constants/events.gd` together. Do not silently add a field that another module must guess.

## Secrets

Never commit `.env`, API keys, or `backend/data/*.db`. `.env.example` has empty secrets on purpose.
