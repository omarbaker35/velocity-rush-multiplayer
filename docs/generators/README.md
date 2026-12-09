# Asset generator scripts (optional)
These Python 3 scripts created the original art, font, audio, TileSet, theme, scenes and wireframes in this package.
Godot does **not** need them. They are included for transparency (proof that the assets are original) and so the assets can be recreated or changed.

Requirements: Python 3.10+, Pillow, NumPy, fontTools.
Order: `pixelfont.py <project>/assets/fonts/velocity_pixel.ttf`, then `art.py <project>`, `audio.py <project>`, `tiles.py <project>`,
`theme.py <project>`, `scenes.py <project>`, `wireframes.py <project>`, `validate.py <project>`.

Note: `tiles.py` writes temporary JSON files that `scenes.py` reads. These scripts write scene files directly, so re-running them
**overwrites** manual edits made in the Godot editor. After the team starts editing the scenes in Godot, treat those scenes as the source of truth.
