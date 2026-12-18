---
name: pp-visual-effect
description: Generate a Pixel Polo visual effect (shader, particles, trail, flash, dissolve, glow, screen effect) that stays pixel-crisp and runs on web/mobile. Use for VFX, juice, polish or shader requests.
---

# Visual effect

- Reuse first: `game/sandbox/shaders/` (outline, highlight, hit flash, ghost trail, dissolve, rarity glow,
  water, animated bg, env light, CRT) and `game/sandbox/fx/` (splash particles, motion trail).
- New shader rules: `shader_type canvas_item`, GL Compatibility only, ≤ 9 texture taps, quantise animation
  (step time or snap UVs to `TEXTURE_PIXEL_SIZE`), palette colours as uniforms with the UI constant in a comment.
- Particles: `CPUParticles2D`, no texture (square pixels), 1–3 px scale, palette colour ramp.
- Reduce Motion: provide a still version; gate motion on `Game.reduce_motion()` (as `src/ui/juice.gd` does).
- Verify: `tests/gut/integration/test_sandbox_assets.gd` compiles every shader; add the effect to
  `sandbox/showcase.gd`, screenshot via `game_launch`, record 3 s with `tools/record.sh`, check fps with
  `game {command: "game.stats"}` and in the browser perf test.
- Third-party shaders (godotshaders.com): only CC0/MIT, recorded in THIRD_PARTY_LICENSES.md.
