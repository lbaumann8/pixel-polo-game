# Sandbox (dev only, never exported)

Demonstrations of the toolchain, kept out of production: every export preset excludes `sandbox/*`
(guarded by `tests/gut/unit/test_dev_tooling_isolation.gd`). Nothing in `src/` may reference this folder.

| Path | What |
| --- | --- |
| `showcase.tscn` | Everything below on one screen, plus the shader library. Run: `godot --path game res://sandbox/showcase.tscn` |
| `athlete/` | Original demo athlete: sheet + JSON from `tools/art/make_demo_athlete.py`, SpriteFrames from `tools/godot/sheet_to_spriteframes.gd` |
| `card/` | Collectible player card component (`player_card.gd`), rendered to a texture and shown with `rarity_glow` |
| `fx/` | Splash particle burst (`splash_burst.tscn`) and the motion-trail component (`motion_trail.gd`) |
| `audio/` | Generated demo SFX |
| `spritekiln/` | SpriteKiln exports land here until a design is approved |

To promote something into the game: move it under `assets/` or `src/`, review it like any other change.
