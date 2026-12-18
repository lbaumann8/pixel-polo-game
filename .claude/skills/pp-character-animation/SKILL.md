---
name: pp-character-animation
description: Generate or improve Pixel Polo character animations (idle tread, swim, pass, shoot, block, dive, celebrate) as frame-by-frame pixel sprite sheets for Godot. Use for any request about animating a player or keeper.
---

# Character animation

- Frame budget: 4–8 frames per clip, durations per frame (stepped timing, not uniform). One-shots
  (shoot, hit, dive) named so `sheet_to_spriteframes.gd` makes them non-looping (`shoot*`, `hit*`, `die*`, `once_*`).
- Water polo reads through the waterline: bob 1 px for treading, lift 1–2 px for an eggbeater shot,
  ripples/foam shift each frame. Anticipation frame before every throw; hold the follow-through.
- Keep the head shape and cap pixel-identical across frames except deliberate squash.
- Pipeline: edit the frame functions in the character's `tools/art/make_*.py` → render → check the frame-edge
  clipping report → `tools/godot/sheet_to_spriteframes.gd` → load in `res://sandbox/showcase.tscn` or a test scene.
- Inspect: render an 8x contact sheet and a GIF (the demo script writes `preview_*` when given a scratch dir),
  and a Movie Maker clip (`tools/record.sh res://sandbox/<scene>.tscn 3 <name>`).
- SpriteKiln characters: use the `spritekiln-animation` skill.
