# TileSet & TileMapLayer Guide – Velocity Rush
**Role 1 – Rua'a Saleh**

| File | What it is |
|---|---|
| `assets/tiles/velocity_tiles.png` | Original 256×288 pixel-art atlas (8×9 tiles of **32×32 px**) |
| `assets/tiles/velocity_tileset.tres` | Reusable external **TileSet** resource (one `TileSetAtlasSource`) |
| `scenes/levels/DemoLevel.tscn` | Demo level with **3 TileMapLayer nodes**: `Ground`, `Decoration`, `Hazards` |
| `scripts/levels/demo_level.gd` | Test tools and a layout fallback painter that uses `set_cells_terrain_connect()` |
| `scripts/levels/tile_query.gd` | Helper that reads the custom data (for Role 2’s player controller) |
| `scripts/levels/test_ball.gd` | Physics ball for collision testing |
| `docs/design/demo_level_tilemap_preview.png` | Picture of the painted level (made from the same tile data, outside Godot) |

## Shared tile size
**32×32 px.** The team should use this size for every TileMapLayer. If Role 2 already chose another size, see “Changing the tile size” below.

## Atlas map (column:row)
| Row | Tiles |
|---|---|
| 0–1 | **Grass Ground terrain** – 16 tiles, one for every combination of connected sides |
| 2–3 | **Stone Ground terrain** – 16 tiles, same layout |
| 4 | platform left / mid / right (one-way), metal block, **boost pad**, single grass block, single one-way platform, checkpoint post (deco) |
| 5 | **slopes**: 45° up-right, 45° up-left, 22.5° up-right low/high, 22.5° up-left high/low, dirt fill, grass ledge |
| 6 | **hazards**: spikes up, spikes down, lava surface, lava fill |
| 7 | decorations: red flower, yellow flower, bush, rock, tall grass, arrow sign, totem, crystal |
| 8 | palm top, palm trunk |

The terrain tile index is `top + 2·right + 4·bottom + 8·left`, where 1 = connected and 0 = open edge. The tile sits at column `index % 8` and row `index / 8` (+2 rows for Stone).

## Physics layers
| TileSet physics layer | Collision layer bit | Contents |
|---|---|---|
| 0 – **World** | layer 1 (value 1) | Solid ground, slopes (triangle/trapezoid polygons), metal, boost pad, **one-way** platforms (`one_way = true`), the base of the spikes |
| 1 – **Hazards** | layer 3 (value 4) | Hazard polygons on spikes (slightly bigger than the solid part) and lava (lava is *not* solid) |

* The player’s CharacterBody2D should have **mask = 1** (World).
* To detect hazards, use an **Area2D with mask = 4**, then read the tile with `TileQuery.get_tile_info_for_body_rid()`. `test_ball.gd` shows how.

## Terrain Sets (autotiling)
* Terrain set 0, mode **Match Sides**
  * Terrain 0 **Grass Ground** (green)
  * Terrain 1 **Stone Ground** (grey-blue)
* Every terrain tile has `terrain_set`, `terrain` and **terrain peering bits** (`top_side`, `right_side`, `bottom_side`, `left_side`). There are 64 peering bits in total, and all 16 side combinations exist for each terrain.
* In the editor, select a TileMapLayer, open **TileMap › Terrains**, choose *Grass Ground* and paint. Godot picks the right edge or corner tile automatically.

## Custom Data Layers
| # | Name | Type | Examples |
|---|---|---|---|
| 0 | `is_hazard` | bool | `true` for spikes and lava |
| 1 | `surface_type` | String | `grass`, `stone`, `wood`, `metal`, `boost`, `dirt`, `spikes`, `lava`, `checkpoint`, `none` |
| 2 | `speed_multiplier` | float | 1.0 normal, **1.6 boost pad**, 1.1 metal, 0.5 lava |
| 3 | `damage` | int | 1 for spikes, 3 for lava, 0 for everything else |

Every tile has all four values set.

```gdscript
# Example for Role 2 (player controller):
var info := TileQuery.get_tile_info($"../Ground", global_position + Vector2(0, 20))
if not info.is_empty():
	speed *= info[TileQuery.SPEED_MULTIPLIER]
```

## Demo level (`DemoLevel.tscn`)
* 160×24 tiles (5120×768 px). It has flat runs, gentle and steep slopes, two lava pits, a stone ruin section with a ceiling of hanging spikes, floating one-way platforms, metal blocks, boost pads, palms, flowers and signs.
* **Ground** has 1395 cells, **Decoration** has 53 cells (collision turned off) and **Hazards** has 32 cells.
* The background uses three `Parallax2D` layers (sky 0.05, mountains 0.2, hills 0.45).
* The tiles are saved inside the scene (`tile_map_data`). If the saved data were ever empty (for example on a different Godot version), `demo_level.gd` repaints the level from `scripts/levels/demo_level_layout.gd`. In that case the ground is painted with **`set_cells_terrain_connect()`**, so the result also shows that the terrain peering bits work.

Layout legend (`demo_level_layout.gd`): `G` grass terrain, `S` stone terrain, `/ \` 45° slopes, `a b` gentle up-right, `c d` gentle up-left, `[ = ]` platform, `-` single platform, `M` metal, `>` boost, `B` block, `^ v` spikes, `~ L` lava, `f y u o t s T C` decorations, `P I` palm top/trunk, `k` checkpoint.

## Collision testing instructions (in the Godot editor)
1. Open `scenes/levels/DemoLevel.tscn` and press **F6** (Run Current Scene).
2. **Left-click** anywhere to drop a cyan physics ball.
   * It should **land** on the grass, stone, metal and slopes, and **roll down the slopes**.
   * Drop it **on top of** a wooden platform: it lands. The platforms are one-way, so a body moving **upwards** passes through them. The ball can only fall, so check this part with the player’s jump (press C to see the thin one-way polygons).
   * Drop it on **spikes**: it lands on the spike base, turns **red**, and the Output panel prints `[TileTest] Hazard touched: {... "is_hazard": true, "damage": 1 ...}`.
   * Drop it into a **lava pit**: it sinks (lava is not solid), turns red and prints `damage: 3`.
   * Drop it onto a **boost pad** (blue tile with arrows): it turns gold and gets pushed to the right.
3. Press **C** to show or hide every tile collision polygon (`collision_visibility_mode`).
4. Move the mouse over tiles. The top-left label shows the layer, cell, atlas coordinates and **all custom data** of that tile.
5. Arrow keys, the mouse wheel and right-drag move/zoom the camera. **R** removes the balls.
6. Terrain check: select `Ground` → TileMap panel → **Terrains** tab → paint *Grass Ground*. The edges should update automatically.

## Changing the tile size (only if the team uses a different one)
Open `velocity_tileset.tres` and change **Tile Size**. Then select the atlas source and change **Texture Region Size**. The art is drawn at 32 px, so for 16 px tiles the atlas would have to be scaled down, and the collision polygons would need editing. **Agree on 32 px if you can.**
