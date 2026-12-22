# Talking NPCs (NobodyWho local LLM)

Kai (Solar Shores) and Vex (Neon Abyss) are NPCs that stand a few cells after the start of **every level**.
Walk up to one and press **E** (gamepad **Y**) to talk. Answers are generated **on the player's computer** by
a small language model running through [NobodyWho](https://github.com/nobodywho-ooo/nobodywho)
(Godot addon 14.0.0, llama.cpp inside): no server, no account, no API key, no network.

This is separate from **ORBIT**, the AI assistant on the main menu, which talks to the backend.

## How it fits together

| Piece | File | Role |
|---|---|---|
| NPC in the world | `game/gameplay/entities/npc_guide.gd` | Original pixel-style character, "E TALK" prompt, opens the dialogue |
| Dialogue window | `game/ui/components/npc_dialogue.gd` | Streamed reply, input box, badge (`LOCAL AI · NobodyWho` or `SCRIPTED`) |
| Brain | `game/ai/npc_brain.gd` | Finds the model, shares one model between NPCs, one chat (system prompt + memory) per NPC, scripted fallback |
| NobodyWho calls | `game/ai/nobodywho_bridge.gd` | The only file that mentions `NobodyWhoModel` / `NobodyWhoChat` |
| Placement | `LevelBuilder._add_npc` | On flat ground ~9 cells after the start; never on the dedicated server |
| Input gate | `InputFrame.blocked` | Typing in the box must not move the racer |

Design points:

* **Safe without the addon.** Nothing but the bridge references NobodyWho classes, and the bridge is only
  `load()`ed after `ClassDB.class_exists("NobodyWhoChat")` and a model file were found. Without them the NPC
  still answers from the scripted ORBIT knowledge base, and the badge says so. The headless server, CI and a
  fresh clone keep working.
* **Multiplayer safe.** The NPC is local scenery (`Level.decor`), not an `Entity`: it has no collision, is not
  in the synced entity lists and never touches the deterministic simulation. Each player window talks to its
  own NPC while the race goes on (the world is not paused, so chatting costs time).
* **Persona + game knowledge.** The system prompt (`NpcBrain.persona_for`) lists the controls, both racers'
  abilities, the levels and LAN multiplayer, asks for 1-3 short sentences, and replies in the player's language.
* **Streaming.** `NobodyWhoTokenStream.next_token()` feeds the dialogue token by token; closing the window calls
  `stop_generation()`.

## Install (developers and players)

The addon's native libraries are 110-150 MB each (over GitHub's 100 MB file limit), so they are not in git:

```bash
scripts/setup_nobodywho.sh --model     # addon libraries (checksum-verified) + Qwen2.5-1.5B-Instruct Q4_K_M (~1.1 GB)
godot --path game
```

The game looks for a `.gguf` in: `--npc-model=<path>`, `$VELOCITY_RUSH_NPC_MODEL`, `models/` next to the
executable (or next to `Velocity Rush.app`), `user://models/`, and `<repo>/models/`.

Model: [Qwen2.5-1.5B-Instruct](https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF) (Apache-2.0).
Any chat GGUF works; smaller (0.5B) is faster, larger answers better.

Exports: Godot copies the extension libraries for each platform automatically. The model is **not** bundled
(llama.cpp needs a real file path, and 1.1 GB would bloat the downloads); ship it next to the executable.

## Demo / recording

`--npc-demo` makes the NPC open the dialogue by itself and type four questions (hello, Charge Roll, Bolt vs
Umbra, LAN) so the feature can be recorded without a person:

```bash
godot --path game -- --npc-demo --npc-model=models/qwen2.5-1.5b-instruct-q4_k_m.gguf
```

Combine with `--demo-bot` for a bot-driven race. See `RECORDING.md`.

## Tests

`godot --headless --path game -- --run-tests --suite=test_npc` (7 tests). The last one asks the real model a
question and is skipped when the addon or model is missing; pass `--npc-model=<file>` to run it.
