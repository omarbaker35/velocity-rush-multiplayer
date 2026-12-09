# Validation Report

**Environment:** Linux workspace with Python 3, Pillow, NumPy and fontTools. **No Godot binary was available**, so none of the scenes or scripts has been opened or run in Godot. Everything marked 🧪 in REQUIREMENTS_CHECKLIST.md must still be tested in the editor (TESTING.md).

## Automated static checks (`docs/generators/validate.py`)
Result: **0 errors, 16 warnings**. The warnings are false positives: the checker read enum/const names such as `Mode` and `SFX` as class names.

Checked: 30 GDScript files, 15 scenes, the Theme and the TileSet.

| Check | Result |
|---|---|
| Every `res://` path in .tscn / .tres / .gd points to an existing file | ✅ 0 missing |
| Every ExtResource / SubResource id is defined; every node parent exists | ✅ |
| Every `%UniqueName` and `$Path` used in `@onready` exists in the scene the script is attached to, with a compatible node type | ✅ |
| Each script's `extends` base matches the node type it is attached to | ✅ |
| AnimationPlayer track paths point to existing nodes | ✅ |
| GDScript: tab-only indentation, balanced ()/[]/{} | ✅ |
| TileSet: every tile has all 4 custom data values; peering bits only on terrain tiles; all tiles inside the atlas | ✅ |
| TileMapLayer data: header + 12-byte cell records decode correctly and only use tiles that exist in the TileSet | ✅ |
| Level drawn from the decoded tile data (outside Godot) | ✅ `docs/design/demo_level_tilemap_preview.png` |
| Audio files are valid 16-bit WAV (22.05 kHz mono) | ✅ |
| Pixel font builds as a valid TrueType file and renders correctly | ✅ `docs/design/typography.png` |

Statistics: `{'tiles': 62, 'terrain_tiles': 32, 'polygons': 53, 'one_way': 4, 'hazard_polys': 4, 'peering_bits': 64, 'Ground_cells': 1395, 'Decoration_cells': 53, 'Hazards_cells': 32}`

## Not verified (needs the Godot editor)
* That GDScript compiles. No GDScript parser was available, and the code was only reviewed by hand for Godot 4 syntax and typing.
* Runtime behaviour: layouts, tweens, AnimationPlayer playback, audio playback, physics/collision results, terrain painting in the editor.
* That the hand-written `.tscn`/`.tres` text loads without warnings in your exact Godot version (written for format=3, Godot 4.3+).
* Real multiplayer and AI behaviour (belongs to Role 3 / Role 4; the UI was only exercised with mock data).
