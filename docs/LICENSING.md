# Ring Rush — Licensing & Intellectual Property

## Decision

The brief asked for "Sonic & Shadow". No licence from the rights holder was provided, and using
existing characters, names or likenesses does not grant commercial distribution rights. Following the
brief's own fallback instruction, **everything in this game is original**:

| Requested | Shipped instead |
|---|---|
| Sonic | **Bolt** — electric-blue jackrabbit courier. Ability: *Overdrive Boost*; move: *Charge Roll* |
| Shadow | **Umbra** — charcoal/crimson rift lynx. Ability: *Rift Dash* (8-way, invulnerable, one air dash) |
| "Ring Rush: Sonic & Shadow" | **Ring Rush** |
| Chaos AI | **ORBIT AI** |
| Zones | **Solar Shores** (Acts 1–2), **Neon Abyss** (Acts 1–2) |

Golden rings, springs, loops of speed and momentum platforming are genre conventions, not
protected expression; the presentation, characters, levels, UI, code, music and sound are original.

Do not add third-party characters, logos, music or level designs without a written licence. If you
obtain one, licensed art can be dropped in through `CharacterStats.sprite_frames` (a `SpriteFrames`
resource replaces the procedural character renderer without code changes).

## Asset provenance

| Asset | Source | Licence |
|---|---|---|
| Characters, entities, backgrounds, UI art | drawn procedurally in GDScript (`_draw`, shaders) | original, project licence |
| Levels | `game/data/maps/*.txt`, authored for this project (`tools/level_composer.py`) | original |
| Music and sound effects | synthesised by `tools/gen_audio.py` (numpy oscillators/envelopes; no samples) | original |
| Fonts: Russo One, Exo 2 | Google Fonts | SIL Open Font License 1.1 — texts in `game/ui/fonts/OFL-*.txt`, shipped in every build and shown in **Settings → Credits** |
| Godot Engine 4.8 | godotengine.org | MIT; engine third-party notices (ENet, FreeType, mbedTLS, …) are shown in **Settings → Credits** via `Engine.get_license_text()` / `get_copyright_info()` |
| Backend dependencies | npm (`fastify`, `pg`, `zod`, `@anthropic-ai/sdk`) | MIT / Apache-2.0 — see `backend/package-lock.json`; not distributed to players |

## Before commercial release

* Choose and add a project licence (e.g. proprietary EULA) and fill in company name/copyright in
  `game/export_presets.cfg` and `release.yml`.
* Have trademark clearance done for the final title and character names in your target markets.
* Replace or keep the procedurally generated audio/art deliberately — they are placeholders of
  production quality for a prototype, not a substitute for an art/audio team.

## Local AI for the talking NPCs

* **NobodyWho** Godot addon 14.0.0: EUPL-1.2 (`game/addons/nobodywho/LICENSE`). Its prebuilt libraries also
  contain the optional Kokoro text-to-speech backend and `espeak-ng` (GPL-3.0-or-later), which the game does not
  use. If you redistribute builds that bundle those libraries, check the GPL obligations; the source of this
  project is public.
* **Qwen2.5-1.5B-Instruct** (GGUF, Q4_K_M): Apache-2.0. Downloaded by `scripts/setup_nobodywho.sh --model`,
  not stored in the repository.
* NPC art (Kai, Vex) is drawn in code and is original.
