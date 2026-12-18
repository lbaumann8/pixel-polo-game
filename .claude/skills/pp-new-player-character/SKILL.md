---
name: pp-new-player-character
description: Create a new original Pixel Polo player character (swimmer, keeper or collectible athlete) as pixel art in the game's style and palette. Use when asked for a new player, athlete, character design, uniform or accessory variation.
---

# New player character

1. Read `docs/ART_DIRECTION.md` (players section) and look at existing swimmers: run the passing tutorial
   via the `godot` MCP (see `docs/VISUAL_TESTING.md`) and screenshot it.
2. Pick the pipeline:
   - Small in-pool or card swimmer → copy `tools/art/make_demo_athlete.py` to `tools/art/make_<name>.py`,
     edit the pixel plans. Colours by name from the palette only (`art/palettes/pixel-polo.gpl`).
   - Large or many-direction character → SpriteKiln (`spritekiln` skill). Record the art style with the
     user first if `spritekiln style` shows none.
3. Variations (caps, trims, skin, accessories): parameters of the generator, never hand-copied files.
   Skin tones only from `PoloPlayer.SKIN` plus their `darkened(0.2)` shades.
4. Output to `game/sandbox/<name>/` with an Aseprite-style JSON; make SpriteFrames with
   `tools/godot/sheet_to_spriteframes.gd`.
5. Check: `uv run --quiet --with pillow python3 tools/art/palette_tool.py lint <png> --strict`; view at 8x;
   view in game beside existing swimmers. Fix what you see, then show the user.
6. Never move it out of `sandbox/` without approval.
